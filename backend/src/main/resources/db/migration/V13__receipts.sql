-- V13: a photo of the receipt on a transaction (release 0.5.0). Kept in the database, at most 2 MB each, so backups
-- and account deletion cover it. Can move to object storage later without changing the API.
CREATE TABLE receipt (
    transaction_id uuid PRIMARY KEY REFERENCES transactions (id) ON DELETE CASCADE,
    content_type   varchar(20) NOT NULL CHECK (content_type IN ('image/jpeg', 'image/png')),
    data           bytea       NOT NULL CHECK (octet_length(data) <= 2097152),
    created_by     uuid        NOT NULL REFERENCES users (id),
    created_at     timestamptz NOT NULL DEFAULT now()
);

-- A deleted entry takes its photo with it.
CREATE FUNCTION drop_receipt_of_deleted_transaction() RETURNS trigger AS $$
BEGIN
    DELETE FROM receipt WHERE transaction_id = NEW.id;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_transaction_deleted_receipt
    AFTER UPDATE OF deleted_at ON transactions
    FOR EACH ROW WHEN (NEW.deleted_at IS NOT NULL)
    EXECUTE FUNCTION drop_receipt_of_deleted_transaction();
