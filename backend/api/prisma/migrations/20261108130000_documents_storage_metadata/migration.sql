ALTER TABLE "order_documents"
RENAME COLUMN "storagePath" TO "storageKey";

ALTER TABLE "order_documents"
RENAME COLUMN "originalName" TO "originalFilename";

ALTER TABLE "order_documents"
RENAME COLUMN "sizeBytes" TO "fileSize";

ALTER TABLE "order_documents"
ADD COLUMN "checksum" VARCHAR(64),
ADD COLUMN "updatedAt" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
ADD COLUMN "deletedAt" TIMESTAMPTZ(3);

ALTER TABLE "order_documents"
ALTER COLUMN "updatedAt" DROP DEFAULT;

CREATE INDEX "order_documents_workshopId_serviceOrderId_deletedAt_idx"
ON "order_documents"("workshopId", "serviceOrderId", "deletedAt");
