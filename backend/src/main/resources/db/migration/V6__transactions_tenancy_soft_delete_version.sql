-- V6: Transactions v1 (module 5).
--  * group_id: every transaction belongs to one group (tenant). Existing rows are backfilled from their plan's group;
--    a row without a plan falls back to its user's personal group, then to any group the user belongs to. A row that
--    still has no group makes the migration fail loudly (nothing is deleted or guessed): the application never wrote
--    transactions before this module, so there should be none.
--  * deleted_at / deleted_by: soft delete marker (restoring is out of scope of the MVP). Every query that lists or sums
--    transactions must exclude rows with deleted_at set.
--  * version: optimistic concurrency counter of the API (sync_version stays reserved for the offline sync module).
--  * created_at / updated_at: audit timestamps.
--  * amount must be positive (NOT VALID: checked for new and changed rows only).

ALTER TABLE transactions ADD COLUMN group_id   uuid REFERENCES groups (id);
ALTER TABLE transactions ADD COLUMN deleted_at timestamptz;
ALTER TABLE transactions ADD COLUMN deleted_by uuid REFERENCES users (id);
ALTER TABLE transactions ADD COLUMN version    bigint      NOT NULL DEFAULT 0;
ALTER TABLE transactions ADD COLUMN created_at timestamptz NOT NULL DEFAULT now();
ALTER TABLE transactions ADD COLUMN updated_at timestamptz NOT NULL DEFAULT now();

UPDATE transactions t SET group_id = p.group_id
FROM plans p
WHERE t.group_id IS NULL AND t.plan_id = p.id AND p.group_id IS NOT NULL;

UPDATE transactions t SET group_id = (
    SELECT min(g.id::text)::uuid FROM groups g
    WHERE g.owner_id = t.user_id AND g.type = 'PERSONAL' AND g.deleted_at IS NULL)
WHERE t.group_id IS NULL AND t.user_id IS NOT NULL;

UPDATE transactions t SET group_id = (
    SELECT min(m.group_id::text)::uuid FROM group_members m WHERE m.user_id = t.user_id)
WHERE t.group_id IS NULL AND t.user_id IS NOT NULL;

DO $$
DECLARE orphans bigint;
BEGIN
    SELECT count(*) INTO orphans FROM transactions WHERE group_id IS NULL;
    IF orphans > 0 THEN
        RAISE EXCEPTION 'V6: % transaction row(s) have no plan, user or group to derive group_id from; assign them manually and re-run', orphans;
    END IF;
END $$;

ALTER TABLE transactions ALTER COLUMN group_id SET NOT NULL;
ALTER TABLE transactions ADD CONSTRAINT ck_transactions_amount_positive CHECK (amount > 0) NOT VALID;

-- Activity list: newest first, stable by id; live rows only.
CREATE INDEX idx_transactions_group_date_id ON transactions (group_id, txn_date DESC, id DESC) WHERE deleted_at IS NULL;
-- Filters by creator and category inside a group (live rows only).
CREATE INDEX idx_transactions_group_user ON transactions (group_id, user_id) WHERE deleted_at IS NULL;
CREATE INDEX idx_transactions_group_category ON transactions (group_id, category_id) WHERE deleted_at IS NULL;
