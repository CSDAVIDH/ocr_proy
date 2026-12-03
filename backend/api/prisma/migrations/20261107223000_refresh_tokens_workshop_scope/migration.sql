-- AlterTable
ALTER TABLE "refresh_tokens" ADD COLUMN     "workshopId" UUID;

-- CreateIndex
CREATE INDEX "refresh_tokens_workshopId_userId_expiresAt_idx" ON "refresh_tokens"("workshopId", "userId", "expiresAt");

-- AddForeignKey
ALTER TABLE "refresh_tokens" ADD CONSTRAINT "refresh_tokens_workshopId_userId_fkey" FOREIGN KEY ("workshopId", "userId") REFERENCES "workshop_members"("workshopId", "userId") ON DELETE CASCADE ON UPDATE CASCADE;

