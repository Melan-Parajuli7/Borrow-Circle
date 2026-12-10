-- ============================================================================
-- BorrowCircle - deposit + early insurance migration
-- Adds:
--   1. items.item_value            -> what the item is worth (deposit is 20% of it)
--   2. loans.deposit_amount        -> the deposit the borrower must pay
--   3. loans.insurance_amount      -> the insurance premium for this loan
--   4. loans.deposit_paid / insurance_paid / deposit_refunded  -> payment state
--   5. loans.*_at / *_reference    -> audit trail for the (mock) payments
-- Every statement is idempotent: running this file twice is a no-op.
-- Run with:  node migrations/run.js migrations/add_loan_deposit_insurance.sql
-- ============================================================================

-- 1. items.item_value -------------------------------------------------------
ALTER TABLE items ADD COLUMN IF NOT EXISTS item_value DECIMAL(10,2) NOT NULL DEFAULT 0;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint WHERE conname = 'items_item_value_check'
    ) THEN
        ALTER TABLE items ADD CONSTRAINT items_item_value_check
            CHECK (item_value >= 0);
    END IF;
END $$;

-- 2. loans money + payment state ---------------------------------------------
ALTER TABLE loans ADD COLUMN IF NOT EXISTS deposit_amount    DECIMAL(10,2) NOT NULL DEFAULT 0;
ALTER TABLE loans ADD COLUMN IF NOT EXISTS insurance_amount  DECIMAL(10,2) NOT NULL DEFAULT 0;
ALTER TABLE loans ADD COLUMN IF NOT EXISTS deposit_paid      BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE loans ADD COLUMN IF NOT EXISTS insurance_paid    BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE loans ADD COLUMN IF NOT EXISTS deposit_refunded  BOOLEAN NOT NULL DEFAULT FALSE;

ALTER TABLE loans ADD COLUMN IF NOT EXISTS deposit_paid_at      TIMESTAMPTZ;
ALTER TABLE loans ADD COLUMN IF NOT EXISTS insurance_paid_at    TIMESTAMPTZ;
ALTER TABLE loans ADD COLUMN IF NOT EXISTS deposit_refunded_at  TIMESTAMPTZ;

ALTER TABLE loans ADD COLUMN IF NOT EXISTS deposit_method       VARCHAR(20);
ALTER TABLE loans ADD COLUMN IF NOT EXISTS insurance_method     VARCHAR(20);
ALTER TABLE loans ADD COLUMN IF NOT EXISTS deposit_reference    VARCHAR(120);
ALTER TABLE loans ADD COLUMN IF NOT EXISTS insurance_reference  VARCHAR(120);
ALTER TABLE loans ADD COLUMN IF NOT EXISTS refund_reference     VARCHAR(120);

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint WHERE conname = 'loans_deposit_amount_check'
    ) THEN
        ALTER TABLE loans ADD CONSTRAINT loans_deposit_amount_check
            CHECK (deposit_amount >= 0);
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint WHERE conname = 'loans_insurance_amount_check'
    ) THEN
        ALTER TABLE loans ADD CONSTRAINT loans_insurance_amount_check
            CHECK (insurance_amount >= 0);
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint WHERE conname = 'loans_deposit_method_check'
    ) THEN
        ALTER TABLE loans ADD CONSTRAINT loans_deposit_method_check
            CHECK (deposit_method IS NULL OR deposit_method IN ('wallet', 'card', 'bank'));
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint WHERE conname = 'loans_insurance_method_check'
    ) THEN
        ALTER TABLE loans ADD CONSTRAINT loans_insurance_method_check
            CHECK (insurance_method IS NULL OR insurance_method IN ('wallet', 'card', 'bank'));
    END IF;
END $$;

-- A refund implies a paid deposit (defence in depth next to the service rules)
CREATE INDEX IF NOT EXISTS idx_loans_deposit_state
    ON loans(deposit_paid, deposit_refunded);
CREATE INDEX IF NOT EXISTS idx_loans_insurance_state
    ON loans(insurance_paid);