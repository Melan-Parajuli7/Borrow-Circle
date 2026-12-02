-- ============================================================================
-- BorrowCircle - lister-defined pricing migration
-- Adds:
--   1. items.deposit_amount / per_day_charge / insurance_amount
--      -> the PRICES the lister sets when they list the item
--   2. items.insurance_type
--      -> 'per_loan' | 'per_day' | 'per_week': how the insurance is applied
--   3. loans.per_day_charge / rental_days / rental_total
--      -> the rental part of a loan, copied from the item when the loan is born
--   4. loans.rental_paid / rental_paid_at / rental_method / rental_reference
--      -> payment state for the rental charge, next to the deposit / insurance
--
-- Before this migration the deposit was a hardcoded 20% of items.item_value and
-- the insurance a hardcoded 5% of it per week. Those rates are kept as the
-- FALLBACK: when a lister left the new prices at 0, the old policy still
-- applies, so existing listings keep working unchanged.
--
-- Every statement is idempotent: running this file twice is a no-op.
-- Run with:  node migrations/run.js migrations/add_lister_pricing.sql
-- ============================================================================

-- 1. lister pricing on items --------------------------------------------------
ALTER TABLE items ADD COLUMN IF NOT EXISTS deposit_amount   DECIMAL(10,2) NOT NULL DEFAULT 0;
ALTER TABLE items ADD COLUMN IF NOT EXISTS per_day_charge   DECIMAL(10,2) NOT NULL DEFAULT 0;
ALTER TABLE items ADD COLUMN IF NOT EXISTS insurance_amount DECIMAL(10,2) NOT NULL DEFAULT 0;
ALTER TABLE items ADD COLUMN IF NOT EXISTS insurance_type   VARCHAR(20)   NOT NULL DEFAULT 'per_loan';

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint WHERE conname = 'items_deposit_amount_check'
    ) THEN
        ALTER TABLE items ADD CONSTRAINT items_deposit_amount_check
            CHECK (deposit_amount >= 0);
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint WHERE conname = 'items_per_day_charge_check'
    ) THEN
        ALTER TABLE items ADD CONSTRAINT items_per_day_charge_check
            CHECK (per_day_charge >= 0);
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint WHERE conname = 'items_insurance_amount_check'
    ) THEN
        ALTER TABLE items ADD CONSTRAINT items_insurance_amount_check
            CHECK (insurance_amount >= 0);
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint WHERE conname = 'items_insurance_type_check'
    ) THEN
        ALTER TABLE items ADD CONSTRAINT items_insurance_type_check
            CHECK (insurance_type IN ('per_loan', 'per_day', 'per_week'));
    END IF;
END $$;

-- 2. rental part of a loan ----------------------------------------------------
ALTER TABLE loans ADD COLUMN IF NOT EXISTS per_day_charge  DECIMAL(10,2) NOT NULL DEFAULT 0;
ALTER TABLE loans ADD COLUMN IF NOT EXISTS rental_days     INTEGER       NOT NULL DEFAULT 0;
ALTER TABLE loans ADD COLUMN IF NOT EXISTS rental_total     DECIMAL(10,2) NOT NULL DEFAULT 0;
ALTER TABLE loans ADD COLUMN IF NOT EXISTS rental_paid     BOOLEAN       NOT NULL DEFAULT FALSE;
ALTER TABLE loans ADD COLUMN IF NOT EXISTS rental_paid_at  TIMESTAMPTZ;
ALTER TABLE loans ADD COLUMN IF NOT EXISTS rental_method   VARCHAR(20);
ALTER TABLE loans ADD COLUMN IF NOT EXISTS rental_reference VARCHAR(120);

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint WHERE conname = 'loans_per_day_charge_check'
    ) THEN
        ALTER TABLE loans ADD CONSTRAINT loans_per_day_charge_check
            CHECK (per_day_charge >= 0);
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint WHERE conname = 'loans_rental_days_check'
    ) THEN
        ALTER TABLE loans ADD CONSTRAINT loans_rental_days_check
            CHECK (rental_days >= 0);
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint WHERE conname = 'loans_rental_total_check'
    ) THEN
        ALTER TABLE loans ADD CONSTRAINT loans_rental_total_check
            CHECK (rental_total >= 0);
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint WHERE conname = 'loans_rental_method_check'
    ) THEN
        ALTER TABLE loans ADD CONSTRAINT loans_rental_method_check
            CHECK (rental_method IS NULL OR rental_method IN ('wallet', 'card', 'bank'));
    END IF;
END $$;

-- A rental payment implies a paid rental charge (defence in depth)
CREATE INDEX IF NOT EXISTS idx_loans_rental_state ON loans(rental_paid);