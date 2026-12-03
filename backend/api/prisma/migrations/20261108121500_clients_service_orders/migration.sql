-- Preserve existing customer and order data while aligning field names.
ALTER TABLE "clients"
ADD COLUMN "address" VARCHAR(500),
ADD COLUMN "deletedAt" TIMESTAMPTZ(3),
ADD COLUMN "document" VARCHAR(80);

ALTER TABLE "service_orders"
RENAME COLUMN "description" TO "notes";
ALTER TABLE "service_orders"
RENAME COLUMN "orderedAt" TO "orderDate";
ALTER TABLE "service_orders"
ADD COLUMN "updatedById" UUID;

ALTER TABLE "order_items"
RENAME COLUMN "description" TO "model";
ALTER TABLE "order_items"
RENAME COLUMN "lineTotal" TO "subtotal";

DROP INDEX "service_orders_workshopId_clientId_orderedAt_idx";
DROP INDEX "service_orders_workshopId_createdById_orderedAt_idx";
DROP INDEX "service_orders_workshopId_orderedAt_idx";
DROP INDEX "service_orders_workshopId_paymentStatus_orderedAt_idx";

CREATE INDEX "clients_workshopId_deletedAt_idx"
ON "clients"("workshopId", "deletedAt");
CREATE UNIQUE INDEX "clients_workshopId_document_key"
ON "clients"("workshopId", "document");

CREATE INDEX "service_orders_workshopId_clientId_orderDate_idx"
ON "service_orders"("workshopId", "clientId", "orderDate");
CREATE INDEX "service_orders_workshopId_createdById_orderDate_idx"
ON "service_orders"("workshopId", "createdById", "orderDate");
CREATE INDEX "service_orders_workshopId_updatedById_orderDate_idx"
ON "service_orders"("workshopId", "updatedById", "orderDate");
CREATE INDEX "service_orders_workshopId_orderDate_idx"
ON "service_orders"("workshopId", "orderDate");
CREATE INDEX "service_orders_workshopId_paymentStatus_orderDate_idx"
ON "service_orders"("workshopId", "paymentStatus", "orderDate");

ALTER TABLE "service_orders"
ADD CONSTRAINT "service_orders_workshopId_updatedById_fkey"
FOREIGN KEY ("workshopId", "updatedById")
REFERENCES "workshop_members"("workshopId", "userId")
ON DELETE RESTRICT ON UPDATE CASCADE;
