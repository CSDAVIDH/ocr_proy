import { Module } from "@nestjs/common";
import { ConfigModule } from "@nestjs/config";
import { resolve } from "node:path";
import { AppController } from "./app.controller";
import { DatabaseModule } from "./database/database.module";
import { AuthModule } from "./auth/auth.module";
import { ClientsModule } from "./clients/clients.module";
import { ServiceOrdersModule } from "./service-orders/service-orders.module";
import { DocumentsModule } from "./documents/documents.module";

@Module({
  imports: [
    ConfigModule.forRoot({
      isGlobal: true,
      envFilePath: resolve(__dirname, "..", ".env"),
    }),
    DatabaseModule,
    AuthModule,
    ClientsModule,
    ServiceOrdersModule,
    DocumentsModule,
  ],
  controllers: [AppController],
})
export class AppModule {}
