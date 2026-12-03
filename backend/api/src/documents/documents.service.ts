import {
  BadRequestException,
  Injectable,
  Logger,
  NotFoundException,
} from "@nestjs/common";
import { ConfigService } from "@nestjs/config";
import { createHash, randomUUID } from "node:crypto";
import { DocumentType } from "@prisma/client";
import { DatabaseService } from "../database/database.service";
import { SupabaseStorageService } from "./supabase-storage.service";

const MAX_UPLOAD_BYTES = 10 * 1024 * 1024;
const DEFAULT_SIGNED_URL_TTL_SECONDS = 300;
const MAX_SIGNED_URL_TTL_SECONDS = 3600;

const ALLOWED_FILE_TYPES: Record<string, { mimeType: string }> = {
  jpg: { mimeType: "image/jpeg" },
  jpeg: { mimeType: "image/jpeg" },
  png: { mimeType: "image/png" },
  webp: { mimeType: "image/webp" },
  pdf: { mimeType: "application/pdf" },
};

export interface UploadedDocument {
  originalname: string;
  mimetype: string;
  size: number;
  buffer: Buffer;
}

@Injectable()
export class DocumentsService {
  private readonly logger = new Logger(DocumentsService.name);
  private readonly maxFileSizeBytes: number;
  private readonly signedUrlTtlSeconds: number;

  constructor(
    private readonly database: DatabaseService,
    private readonly storage: SupabaseStorageService,
    config: ConfigService,
  ) {
    this.maxFileSizeBytes = this.readIntegerConfig(
      config,
      "DOCUMENT_MAX_FILE_SIZE_BYTES",
      MAX_UPLOAD_BYTES,
      MAX_UPLOAD_BYTES,
    );
    this.signedUrlTtlSeconds = this.readIntegerConfig(
      config,
      "DOCUMENT_SIGNED_URL_TTL_SECONDS",
      DEFAULT_SIGNED_URL_TTL_SECONDS,
      MAX_SIGNED_URL_TTL_SECONDS,
      60,
    );
  }

  async upload(
    workshopId: string,
    orderId: string,
    file: UploadedDocument | undefined,
  ) {
    const order = await this.database.serviceOrder.findFirst({
      where: { id: orderId, workshopId, deletedAt: null },
      select: { id: true },
    });
    if (!order) throw new NotFoundException("Orden no encontrada.");

    const validatedFile = this.validateFile(file);
    const documentId = randomUUID();
    const storageKey = `workshops/${workshopId}/orders/${orderId}/${documentId}.${validatedFile.extension}`;
    const checksum = createHash("sha256")
      .update(validatedFile.buffer)
      .digest("hex");

    await this.storage.upload(
      storageKey,
      validatedFile.buffer,
      validatedFile.mimeType,
    );

    let document;
    try {
      document = await this.database.orderDocument.create({
        data: {
          id: documentId,
          workshopId,
          serviceOrderId: orderId,
          documentType:
            validatedFile.mimeType === "application/pdf"
              ? DocumentType.PDF
              : DocumentType.IMAGE,
          storageKey,
          originalFilename: validatedFile.originalFilename,
          mimeType: validatedFile.mimeType,
          fileSize: BigInt(validatedFile.buffer.byteLength),
          checksum,
        },
      });
    } catch (error) {
      try {
        await this.storage.delete(storageKey);
      } catch {
        this.logger.error(
          "Failed to clean up an uploaded object after metadata persistence failed.",
        );
      }
      throw error;
    }

    return this.toMetadata(document);
  }

  async list(workshopId: string, orderId: string) {
    const order = await this.database.serviceOrder.findFirst({
      where: { id: orderId, workshopId, deletedAt: null },
      select: { id: true },
    });
    if (!order) throw new NotFoundException("Orden no encontrada.");

    const documents = await this.database.orderDocument.findMany({
      where: { workshopId, serviceOrderId: orderId, deletedAt: null },
      orderBy: { createdAt: "desc" },
    });
    return documents.map((document) => this.toMetadata(document));
  }

  async download(workshopId: string, documentId: string) {
    const document = await this.database.orderDocument.findFirst({
      where: { id: documentId, workshopId, deletedAt: null },
      include: { serviceOrder: { select: { deletedAt: true } } },
    });
    if (!document || document.serviceOrder.deletedAt) {
      throw new NotFoundException("Documento no encontrado.");
    }

    const url = await this.storage.createSignedUrl(
      document.storageKey,
      this.signedUrlTtlSeconds,
    );
    return {
      url,
      expiresIn: this.signedUrlTtlSeconds,
      expiresAt: new Date(
        Date.now() + this.signedUrlTtlSeconds * 1000,
      ).toISOString(),
    };
  }

  async remove(workshopId: string, documentId: string) {
    const document = await this.database.orderDocument.findFirst({
      where: { id: documentId, workshopId, deletedAt: null },
      select: { id: true, storageKey: true },
    });
    if (!document) throw new NotFoundException("Documento no encontrado.");

    await this.storage.delete(document.storageKey);

    const deletedAt = new Date();
    const result = await this.database.orderDocument.updateMany({
      where: { id: documentId, workshopId, deletedAt: null },
      data: { deletedAt },
    });
    if (result.count !== 1) {
      throw new NotFoundException("Documento no encontrado.");
    }
    return { id: documentId, deletedAt };
  }

  private validateFile(file: UploadedDocument | undefined) {
    if (!file || !Buffer.isBuffer(file.buffer)) {
      throw new BadRequestException("Debes adjuntar un archivo.");
    }
    if (file.buffer.byteLength === 0) {
      throw new BadRequestException("El archivo está vacío.");
    }
    if (file.buffer.byteLength > this.maxFileSizeBytes) {
      throw new BadRequestException(
        `El tamaño máximo permitido es ${this.maxFileSizeBytes} bytes.`,
      );
    }

    const originalFilename = file.originalname.split(/[\\/]/).pop()?.trim();
    if (!originalFilename || originalFilename.length > 255) {
      throw new BadRequestException("El nombre del archivo no es válido.");
    }

    const extension = originalFilename.split(".").pop()?.toLowerCase();
    const allowedType = extension ? ALLOWED_FILE_TYPES[extension] : undefined;
    if (!allowedType || file.mimetype.toLowerCase() !== allowedType.mimeType) {
      throw new BadRequestException(
        "Formato no permitido. Usa JPG, JPEG, PNG, WEBP o PDF.",
      );
    }
    if (!this.matchesFileSignature(file.buffer, allowedType.mimeType)) {
      throw new BadRequestException(
        "El contenido del archivo no coincide con su formato declarado.",
      );
    }

    return {
      buffer: file.buffer,
      extension,
      mimeType: allowedType.mimeType,
      originalFilename,
    };
  }

  private matchesFileSignature(buffer: Buffer, mimeType: string) {
    if (mimeType === "image/jpeg") {
      return (
        buffer.length >= 3 &&
        buffer[0] === 0xff &&
        buffer[1] === 0xd8 &&
        buffer[2] === 0xff
      );
    }
    if (mimeType === "image/png") {
      return buffer
        .subarray(0, 8)
        .equals(Buffer.from("89504e470d0a1a0a", "hex"));
    }
    if (mimeType === "image/webp") {
      return (
        buffer.length >= 12 &&
        buffer.toString("ascii", 0, 4) === "RIFF" &&
        buffer.toString("ascii", 8, 12) === "WEBP"
      );
    }
    return buffer.length >= 5 && buffer.toString("ascii", 0, 5) === "%PDF-";
  }

  private toMetadata(document: {
    id: string;
    serviceOrderId: string;
    documentType: DocumentType;
    originalFilename: string;
    mimeType: string;
    fileSize: bigint;
    checksum: string | null;
    createdAt: Date;
    updatedAt: Date;
    deletedAt?: Date | null;
  }) {
    return {
      id: document.id,
      serviceOrderId: document.serviceOrderId,
      documentType: document.documentType,
      originalFilename: document.originalFilename,
      mimeType: document.mimeType,
      fileSize: document.fileSize.toString(),
      checksum: document.checksum,
      createdAt: document.createdAt,
      updatedAt: document.updatedAt,
    };
  }

  private readIntegerConfig(
    config: ConfigService,
    key: string,
    defaultValue: number,
    max: number,
    min = 1,
  ) {
    const rawValue = config.get<string | number>(key);
    if (rawValue === undefined || rawValue === "") return defaultValue;
    const value = Number(rawValue);
    if (!Number.isInteger(value) || value < min || value > max) {
      throw new Error(`${key} must be an integer between ${min} and ${max}.`);
    }
    return value;
  }
}
