import {
  Controller,
  Get,
  Logger,
  ServiceUnavailableException,
} from "@nestjs/common";
import { DatabaseService } from "./database/database.service";

@Controller()
export class AppController {
  private readonly logger = new Logger(AppController.name);

  constructor(private readonly database: DatabaseService) {}

  @Get(["health", "v1/health"])
  async getHealth(): Promise<{ status: string; database: string }> {
    try {
      await this.database.$queryRaw`SELECT 1`;
      return { status: "ok", database: "available" };
    } catch {
      this.logger.error("La comprobación de salud no pudo consultar PostgreSQL.");
      throw new ServiceUnavailableException({
        status: "error",
        database: "unavailable",
      });
    }
  }
}
