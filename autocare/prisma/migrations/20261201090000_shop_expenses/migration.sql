-- Gastos: money that left the shop — parts bought, supplies, wages, bills.
--
-- One new table and one new enum. Nothing existing is changed or removed, and
-- there is nothing to backfill: a shop starts recording expenses from the day
-- it gets this. The daily closing takes cash expenses off the drawer, and the
-- reports take all of them off income to show what was left.

-- CreateEnum
CREATE TYPE "ExpenseCategory" AS ENUM ('PARTS', 'SUPPLIES', 'SALARY', 'UTILITIES', 'RENT', 'OTHER');

-- CreateTable
CREATE TABLE "ShopExpense" (
    "id" TEXT NOT NULL,
    "spentOn" DATE NOT NULL,
    "amount" DECIMAL(12,2) NOT NULL,
    "category" "ExpenseCategory" NOT NULL,
    "method" "PaymentMethod" NOT NULL DEFAULT 'CASH',
    "note" TEXT,
    "recordedById" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "deletedAt" TIMESTAMP(3),
    "deletedById" TEXT,

    CONSTRAINT "ShopExpense_pkey" PRIMARY KEY ("id"),
    -- An expense is always money out; a correction is a removal, not a
    -- negative row.
    CONSTRAINT "ShopExpense_amount_positive" CHECK ("amount" > 0)
);

-- CreateIndex
CREATE INDEX "ShopExpense_spentOn_idx" ON "ShopExpense"("spentOn");

-- CreateIndex
CREATE INDEX "ShopExpense_deletedAt_spentOn_idx" ON "ShopExpense"("deletedAt", "spentOn");

-- CreateIndex
CREATE INDEX "ShopExpense_recordedById_idx" ON "ShopExpense"("recordedById");

-- AddForeignKey
ALTER TABLE "ShopExpense" ADD CONSTRAINT "ShopExpense_recordedById_fkey" FOREIGN KEY ("recordedById") REFERENCES "User"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "ShopExpense" ADD CONSTRAINT "ShopExpense_deletedById_fkey" FOREIGN KEY ("deletedById") REFERENCES "User"("id") ON DELETE SET NULL ON UPDATE CASCADE;
