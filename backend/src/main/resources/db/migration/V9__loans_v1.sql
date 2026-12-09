-- V9: loans (release 0.5.0). The baseline table was tied to a plan; a loan now belongs to a group.
--  * outstanding is not stored: it is principal minus the repayments. Interest is kept for reference only.
ALTER TABLE loans ADD COLUMN group_id   uuid REFERENCES groups (id);
ALTER TABLE loans ADD COLUMN user_id    uuid REFERENCES users (id);
ALTER TABLE loans ADD COLUMN emi_amount numeric(15,2);
ALTER TABLE loans ADD COLUMN note       text;
ALTER TABLE loans ADD COLUMN created_at timestamptz NOT NULL DEFAULT now();
ALTER TABLE loans ADD COLUMN deleted_at timestamptz;
CREATE INDEX idx_loans_group ON loans (group_id) WHERE deleted_at IS NULL;

CREATE TABLE loan_payment (
    id         uuid PRIMARY KEY,
    loan_id    uuid          NOT NULL REFERENCES loans (id) ON DELETE CASCADE,
    amount     numeric(15,2) NOT NULL CHECK (amount > 0),
    paid_on    date          NOT NULL,
    note       text,
    created_at timestamptz   NOT NULL DEFAULT now()
);
CREATE INDEX idx_loan_payment_loan ON loan_payment (loan_id);
