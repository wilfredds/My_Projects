-- A phone's own id for each save, so that pressing Save again after the signal
-- dropped finds what was already saved instead of making a second one.
--
-- Three new columns, all optional. Rows that exist stay as they are (NULL), and
-- a unique index allows any number of NULLs. Nothing is changed or removed.

-- AlterTable
ALTER TABLE "Job" ADD COLUMN "requestId" TEXT;

-- AlterTable
ALTER TABLE "Payment" ADD COLUMN "requestId" TEXT;

-- AlterTable
ALTER TABLE "ShopExpense" ADD COLUMN "requestId" TEXT;

-- CreateIndex
CREATE UNIQUE INDEX "Job_requestId_key" ON "Job"("requestId");

-- CreateIndex
CREATE UNIQUE INDEX "Payment_requestId_key" ON "Payment"("requestId");

-- CreateIndex
CREATE UNIQUE INDEX "ShopExpense_requestId_key" ON "ShopExpense"("requestId");
