import {
  Controller,
  Delete,
  Get,
  Param,
  ParseUUIDPipe,
  Post,
  Req,
  UploadedFile,
  UseGuards,
  UseInterceptors,
} from "@nestjs/common";
import { FileInterceptor } from "@nestjs/platform-express";
import { Request } from "express";
import { AuthenticatedRequestUser } from "../auth/auth.types";
import { JwtAuthGuard } from "../auth/jwt-auth.guard";
import { DocumentsService, UploadedDocument } from "./documents.service";

type AuthenticatedRequest = Request & { user: AuthenticatedRequestUser };

@UseGuards(JwtAuthGuard)
@Controller("v1/service-orders/:orderId/documents")
export class ServiceOrderDocumentsController {
  constructor(private readonly documents: DocumentsService) {}

  @Post()
  @UseInterceptors(
    FileInterceptor("file", {
      limits: { fileSize: 10 * 1024 * 1024, files: 1 },
    }),
  )
  upload(
    @Req() request: AuthenticatedRequest,
    @Param("orderId", ParseUUIDPipe) orderId: string,
    @UploadedFile() file: UploadedDocument | undefined,
  ) {
    return this.documents.upload(request.user.workshopId, orderId, file);
  }

  @Get()
  list(
    @Req() request: AuthenticatedRequest,
    @Param("orderId", ParseUUIDPipe) orderId: string,
  ) {
    return this.documents.list(request.user.workshopId, orderId);
  }
}

@UseGuards(JwtAuthGuard)
@Controller("v1/documents")
export class DocumentsController {
  constructor(private readonly documents: DocumentsService) {}

  @Get(":id/download")
  download(
    @Req() request: AuthenticatedRequest,
    @Param("id", ParseUUIDPipe) documentId: string,
  ) {
    return this.documents.download(request.user.workshopId, documentId);
  }

  @Delete(":id")
  remove(
    @Req() request: AuthenticatedRequest,
    @Param("id", ParseUUIDPipe) documentId: string,
  ) {
    return this.documents.remove(request.user.workshopId, documentId);
  }
}
