-- V8: recurring income and expenses (release 0.4.0).
--  * recurring_rule: a repeating entry. last_created is the day of the newest entry made for it, so running the job
--    again (or from two servers) never adds the same day twice.
--  * transactions.recurring_rule_id: which rule created an entry. The unique index is the last line of defence against
--    a duplicate (rule, day), whatever else goes wrong.
CREATE TABLE recurring_rule (
    id           uuid PRIMARY KEY,
    group_id     uuid          NOT NULL REFERENCES groups (id),
    user_id      uuid          NOT NULL REFERENCES users (id),
    category_id  uuid          NOT NULL REFERENCES categories (id),
    type         txn_type      NOT NULL,
    amount       numeric(14,2) NOT NULL CHECK (amount > 0),
    description  text,
    frequency    varchar(10)   NOT NULL CHECK (frequency IN ('DAILY', 'WEEKLY', 'MONTHLY', 'YEARLY')),
    start_date   date          NOT NULL,
    end_date     date,
    last_created date,
    version      bigint        NOT NULL DEFAULT 0,
    created_at   timestamptz   NOT NULL DEFAULT now(),
    updated_at   timestamptz   NOT NULL DEFAULT now(),
    deleted_at   timestamptz,
    CHECK (end_date IS NULL OR end_date >= start_date)
);
CREATE INDEX idx_recurring_rule_group ON recurring_rule (group_id) WHERE deleted_at IS NULL;

ALTER TABLE transactions ADD COLUMN recurring_rule_id uuid REFERENCES recurring_rule (id);
CREATE UNIQUE INDEX uq_transactions_rule_day ON transactions (recurring_rule_id, txn_date)
    WHERE recurring_rule_id IS NOT NULL;
