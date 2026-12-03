import {
  BadRequestException,
  ConflictException,
  Injectable,
  NotFoundException,
} from "@nestjs/common";
import { Prisma } from "@prisma/client";
import { DatabaseService } from "../database/database.service";
import { CreateClientDto } from "./dto/create-client.dto";
import { ListClientsQueryDto } from "./dto/list-clients-query.dto";
import { UpdateClientDto } from "./dto/update-client.dto";

@Injectable()
export class ClientsService {
  constructor(private readonly database: DatabaseService) {}

  async create(workshopId: string, dto: CreateClientDto) {
    try {
      return await this.database.client.create({
        data: { ...dto, workshopId },
      });
    } catch (error) {
      this.throwForDuplicateDocument(error);
      throw error;
    }
  }

  async list(workshopId: string, query: ListClientsQueryDto) {
    const where: Prisma.ClientWhereInput = {
      workshopId,
      ...(query.status === "active"
        ? { deletedAt: null }
        : query.status === "inactive"
          ? { deletedAt: { not: null } }
          : {}),
      ...(query.q
        ? {
            OR: [
              { name: { contains: query.q, mode: "insensitive" } },
              { phone: { contains: query.q, mode: "insensitive" } },
              { document: { contains: query.q, mode: "insensitive" } },
            ],
          }
        : {}),
    };
    const [items, total] = await this.database.$transaction([
      this.database.client.findMany({
        where,
        orderBy: [{ name: "asc" }, { id: "asc" }],
        skip: (query.page - 1) * query.pageSize,
        take: query.pageSize,
      }),
      this.database.client.count({ where }),
    ]);

    return {
      items,
      page: query.page,
      pageSize: query.pageSize,
      total,
      totalPages: Math.ceil(total / query.pageSize),
    };
  }

  async get(workshopId: string, clientId: string) {
    const client = await this.database.client.findFirst({
      where: { id: clientId, workshopId, deletedAt: null },
    });
    if (!client) throw new NotFoundException("Cliente no encontrado.");
    return client;
  }

  async update(workshopId: string, clientId: string, dto: UpdateClientDto) {
    if (Object.keys(dto).length === 0) {
      throw new BadRequestException("Debes proporcionar al menos un campo.");
    }
    try {
      const result = await this.database.client.updateMany({
        where: { id: clientId, workshopId, deletedAt: null },
        data: dto,
      });
      if (result.count !== 1) {
        throw new NotFoundException("Cliente no encontrado.");
      }
      return this.get(workshopId, clientId);
    } catch (error) {
      this.throwForDuplicateDocument(error);
      throw error;
    }
  }

  async remove(workshopId: string, clientId: string) {
    const deletedAt = new Date();
    const result = await this.database.client.updateMany({
      where: { id: clientId, workshopId, deletedAt: null },
      data: { deletedAt },
    });
    if (result.count !== 1) {
      throw new NotFoundException("Cliente no encontrado.");
    }
    return { id: clientId, deletedAt };
  }

  private throwForDuplicateDocument(error: unknown): void {
    if (
      error instanceof Prisma.PrismaClientKnownRequestError &&
      error.code === "P2002"
    ) {
      throw new ConflictException(
        "Ya existe un cliente con ese documento en este taller.",
      );
    }
  }
}
