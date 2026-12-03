-- CreateEnum
CREATE TYPE "DocumentType" AS ENUM ('IMAGE', 'PDF');

-- Add the column as nullable so existing rows can be classified from their MIME type.
ALTER TABLE "order_documents" ADD COLUMN "documentType" "DocumentType";

UPDATE "order_documents"
SET "documentType" = CASE
    WHEN lower("mimeType") LIKE 'image/%' THEN 'IMAGE'::"DocumentType"
    WHEN lower("mimeType") = 'application/pdf' THEN 'PDF'::"DocumentType"
    ELSE NULL
END;

DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM "order_documents"
        WHERE "documentType" IS NULL
    ) THEN
        RAISE EXCEPTION 'Cannot infer documentType for one or more order_documents rows; classify them as IMAGE or PDF before retrying.';
    END IF;
END
$$;

ALTER TABLE "order_documents" ALTER COLUMN "documentType" SET NOT NULL;
