/*
  Warnings:

  - Made the column `actorId` on table `audit_logs` required. This step will fail if there are existing NULL values in that column.
  - Added the required column `createdById` to the `service_orders` table without a default value. This is not possible if the table is not empty.

*/
-- AlterTable
ALTER TABLE "audit_logs" ALTER COLUMN "actorId" SET NOT NULL;

-- AlterTable
ALTER TABLE "service_orders" RENAME COLUMN "totalAmount" TO "subtotal";
ALTER TABLE "service_orders" ADD COLUMN "createdById" UUID NOT NULL;

-- Enforce the same lowercase email normalization used by the application.
ALTER TABLE "users"
ADD CONSTRAINT "users_email_lowercase_check" CHECK ("email" = lower("email"));

-- CreateIndex
CREATE INDEX "audit_logs_workshopId_actorId_createdAt_idx" ON "audit_logs"("workshopId", "actorId", "createdAt");

-- CreateIndex
CREATE INDEX "service_orders_workshopId_createdById_orderedAt_idx" ON "service_orders"("workshopId", "createdById", "orderedAt");

-- AddForeignKey
ALTER TABLE "service_orders" ADD CONSTRAINT "service_orders_workshopId_createdById_fkey" FOREIGN KEY ("workshopId", "createdById") REFERENCES "workshop_members"("workshopId", "userId") ON DELETE RESTRICT ON UPDATE CASCADE;
