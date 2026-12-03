import {
  ConflictException,
  Injectable,
  UnauthorizedException,
} from "@nestjs/common";
import { JwtService } from "@nestjs/jwt";
import { Prisma, WorkshopMember } from "@prisma/client";
import * as argon2 from "argon2";
import { createHash, randomBytes, randomUUID } from "node:crypto";
import { DatabaseService } from "../database/database.service";
import { AccessTokenPayload } from "./auth.types";
import { LoginDto } from "./dto/login.dto";
import { RegisterDto } from "./dto/register.dto";

const ACCESS_TOKEN_TTL_SECONDS = 15 * 60;
const REFRESH_TOKEN_TTL_MS = 30 * 24 * 60 * 60 * 1000;
const ARGON2_OPTIONS: argon2.Options & { type: number } = {
  type: argon2.argon2id,
  memoryCost: 19_456,
  timeCost: 2,
  parallelism: 1,
};

type SessionWorkshop = {
  id: string;
  name: string;
  role: string;
};

@Injectable()
export class AuthService {
  constructor(
    private readonly prisma: DatabaseService,
    private readonly jwtService: JwtService,
  ) {}

  async register(dto: RegisterDto) {
    const email = dto.email.trim().toLowerCase();
    const existingUser = await this.prisma.user.findUnique({
      where: { email },
      select: { id: true },
    });

    if (existingUser) {
      throw new ConflictException("El correo ya está registrado.");
    }

    const userId = randomUUID();
    const workshopId = randomUUID();
    const passwordHash = await argon2.hash(dto.password, ARGON2_OPTIONS);
    const refreshToken = this.createRefreshToken();
    const payload: AccessTokenPayload = {
      sub: userId,
      workshopId,
      role: "OWNER",
    };
    const accessToken = await this.jwtService.signAsync(payload);

    try {
      const result = await this.prisma.$transaction(async (tx) => {
        const user = await tx.user.create({
          data: {
            id: userId,
            email,
            name: dto.name.trim(),
            passwordHash,
          },
          select: { id: true, name: true, email: true },
        });
        const workshop = await tx.workshop.create({
          data: { id: workshopId, name: dto.workshopName.trim() },
          select: { id: true, name: true },
        });
        const membership = await tx.workshopMember.create({
          data: { userId, workshopId, role: "OWNER" },
          select: { role: true },
        });

        await tx.refreshToken.create({
          data: {
            userId,
            workshopId,
            tokenHash: this.hashRefreshToken(refreshToken),
            expiresAt: new Date(Date.now() + REFRESH_TOKEN_TTL_MS),
          },
        });

        return { user, workshop, role: membership.role };
      });

      return this.sessionResponse(
        accessToken,
        refreshToken,
        result.user,
        result.workshop,
        result.role,
        [{ ...result.workshop, role: result.role }],
      );
    } catch (error) {
      if (
        error instanceof Prisma.PrismaClientKnownRequestError &&
        error.code === "P2002"
      ) {
        throw new ConflictException("El correo ya está registrado.");
      }
      throw error;
    }
  }

  async login(dto: LoginDto) {
    const user = await this.prisma.user.findUnique({
      where: { email: dto.email.trim().toLowerCase() },
      include: {
        memberships: {
          where: { isActive: true },
          include: { workshop: true },
          orderBy: { createdAt: "asc" },
        },
      },
    });

    if (!user) {
      throw new UnauthorizedException("Correo o contraseña incorrectos.");
    }

    let passwordIsValid = false;
    try {
      passwordIsValid = await argon2.verify(user.passwordHash, dto.password);
    } catch {
      passwordIsValid = false;
    }

    const membership = dto.workshopId
      ? user.memberships.find((item) => item.workshopId === dto.workshopId)
      : user.memberships[0];
    if (!passwordIsValid || !membership) {
      throw new UnauthorizedException("Correo o contraseña incorrectos.");
    }

    const session = await this.issueSession(user.id, membership);
    return this.sessionResponse(
      session.accessToken,
      session.refreshToken,
      { id: user.id, name: user.name, email: user.email },
      membership.workshop,
      membership.role,
      user.memberships.map((item) => ({
        id: item.workshop.id,
        name: item.workshop.name,
        role: item.role,
      })),
    );
  }

  async refresh(rawRefreshToken: string) {
    const tokenHash = this.hashRefreshToken(rawRefreshToken);
    const existing = await this.prisma.refreshToken.findUnique({
      where: { tokenHash },
      include: { membership: { include: { workshop: true, user: true } } },
    });
    const now = new Date();

    if (
      !existing ||
      existing.revokedAt ||
      existing.expiresAt <= now ||
      !existing.membership ||
      !existing.membership.isActive
    ) {
      throw new UnauthorizedException("Refresh token inválido o expirado.");
    }

    const memberships = await this.prisma.workshopMember.findMany({
      where: { userId: existing.userId, isActive: true },
      include: { workshop: true },
      orderBy: { createdAt: "asc" },
    });
    const session = await this.issueSession(
      existing.userId,
      existing.membership,
      existing.id,
    );

    return this.sessionResponse(
      session.accessToken,
      session.refreshToken,
      {
        id: existing.membership.userId,
        name: existing.membership.user.name,
        email: existing.membership.user.email,
      },
      existing.membership.workshop,
      existing.membership.role,
      memberships.map((membership) => ({
        id: membership.workshop.id,
        name: membership.workshop.name,
        role: membership.role,
      })),
    );
  }

  async logout(rawRefreshToken: string): Promise<void> {
    await this.prisma.refreshToken.updateMany({
      where: {
        tokenHash: this.hashRefreshToken(rawRefreshToken),
        revokedAt: null,
      },
      data: { revokedAt: new Date() },
    });
  }

  private async issueSession(
    userId: string,
    membership: Pick<WorkshopMember, "workshopId" | "role">,
    replaceTokenId?: string,
  ) {
    const refreshToken = this.createRefreshToken();
    const accessToken = await this.jwtService.signAsync({
      sub: userId,
      workshopId: membership.workshopId,
      role: membership.role,
    } satisfies AccessTokenPayload);

    await this.prisma.$transaction(async (tx) => {
      const currentMembership = await tx.workshopMember.findUnique({
        where: {
          workshopId_userId: {
            workshopId: membership.workshopId,
            userId,
          },
        },
      });
      if (
        !currentMembership?.isActive ||
        currentMembership.role !== membership.role
      ) {
        throw new UnauthorizedException("Membresía de taller no autorizada.");
      }

      if (replaceTokenId) {
        const updated = await tx.refreshToken.updateMany({
          where: {
            id: replaceTokenId,
            revokedAt: null,
            expiresAt: { gt: new Date() },
          },
          data: { revokedAt: new Date() },
        });
        if (updated.count !== 1) {
          throw new UnauthorizedException("Refresh token inválido o expirado.");
        }
      }

      await tx.refreshToken.create({
        data: {
          userId,
          workshopId: membership.workshopId,
          tokenHash: this.hashRefreshToken(refreshToken),
          expiresAt: new Date(Date.now() + REFRESH_TOKEN_TTL_MS),
        },
      });
    });

    return { accessToken, refreshToken };
  }

  private createRefreshToken(): string {
    return randomBytes(32).toString("base64url");
  }

  private hashRefreshToken(token: string): string {
    return createHash("sha256").update(token).digest("hex");
  }

  private sessionResponse(
    accessToken: string,
    refreshToken: string,
    user: { id: string; name: string; email: string },
    workshop: { id: string; name: string },
    role: string,
    workshops: SessionWorkshop[],
  ) {
    return {
      accessToken,
      refreshToken,
      tokenType: "Bearer",
      expiresIn: ACCESS_TOKEN_TTL_SECONDS,
      user: {
        id: user.id,
        name: user.name,
        email: user.email,
        workshop: { id: workshop.id, name: workshop.name, role },
        workshops,
      },
    };
  }
}
