import {
  Injectable,
  Logger,
  OnModuleDestroy,
  OnModuleInit,
} from "@nestjs/common";
import { PrismaClient } from "@prisma/client";

@Injectable()
export class DatabaseService
  extends PrismaClient
  implements OnModuleInit, OnModuleDestroy
{
  private readonly logger = new Logger(DatabaseService.name);

  async onModuleInit(): Promise<void> {
    try {
      await this.$connect();
      this.logger.log("Conexión con PostgreSQL establecida.");
    } catch {
      this.logger.error(
        "No se pudo conectar con PostgreSQL. Revisa la configuración y disponibilidad de la base de datos.",
      );
      throw new Error("DATABASE_CONNECTION_FAILED");
    }
  }

  async onModuleDestroy(): Promise<void> {
    try {
      await this.$disconnect();
      this.logger.log("Conexión con PostgreSQL cerrada.");
    } catch {
      this.logger.error(
        "No se pudo cerrar correctamente la conexión con PostgreSQL.",
      );
    }
  }
}
