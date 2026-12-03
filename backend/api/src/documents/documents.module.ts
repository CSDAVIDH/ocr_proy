import { Module } from "@nestjs/common";
import { AuthModule } from "../auth/auth.module";
import {
  DocumentsController,
  ServiceOrderDocumentsController,
} from "./documents.controller";
import { DocumentsService } from "./documents.service";
import { SupabaseStorageService } from "./supabase-storage.service";

@Module({
  imports: [AuthModule],
  controllers: [ServiceOrderDocumentsController, DocumentsController],
  providers: [DocumentsService, SupabaseStorageService],
  exports: [DocumentsService, SupabaseStorageService],
})
export class DocumentsModule {}
