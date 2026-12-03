import {
  CanActivate,
  ExecutionContext,
  Injectable,
  UnauthorizedException,
} from "@nestjs/common";
import { JwtService } from "@nestjs/jwt";
import { Request } from "express";
import { DatabaseService } from "../database/database.service";
import { AccessTokenPayload, AuthenticatedRequestUser } from "./auth.types";

type AuthenticatedHttpRequest = Request & { user: AuthenticatedRequestUser };

@Injectable()
export class JwtAuthGuard implements CanActivate {
  constructor(
    private readonly jwtService: JwtService,
    private readonly prisma: DatabaseService,
  ) {}

  async canActivate(context: ExecutionContext): Promise<boolean> {
    const request = context
      .switchToHttp()
      .getRequest<AuthenticatedHttpRequest>();

    const authorization = request.headers.authorization;
    if (typeof authorization !== "string") {
      throw new UnauthorizedException("Autenticación requerida.");
    }

    const token = authorization.trim();
    const match = token.match(/^Bearer\s+(.+)$/i);
    const rawToken = match?.[1]?.trim();

    if (!rawToken) {
      throw new UnauthorizedException("Autenticación requerida.");
    }

    let payload: AccessTokenPayload;
    try {
      payload = await this.jwtService.verifyAsync<AccessTokenPayload>(rawToken);
    } catch {
      throw new UnauthorizedException("Token inválido o sesión no autorizada.");
    }

    if (
      !payload.sub ||
      !payload.workshopId ||
      !["OWNER", "MANAGER"].includes(payload.role)
    ) {
      throw new UnauthorizedException("Token inválido o sesión no autorizada.");
    }

    const membership = await this.prisma.workshopMember.findUnique({
      where: {
        workshopId_userId: {
          workshopId: payload.workshopId,
          userId: payload.sub,
        },
      },
      select: { role: true, isActive: true },
    });

    if (!membership?.isActive || membership.role !== payload.role) {
      throw new UnauthorizedException("Token inválido o sesión no autorizada.");
    }

    request.user = {
      ...payload,
      userId: payload.sub,
    };

    return true;
  }
}
