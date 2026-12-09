-- V10: investments (release 0.5.0). A holding now belongs to a group; values are typed in by the person (no price feed).
ALTER TABLE investments ADD COLUMN group_id   uuid REFERENCES groups (id);
ALTER TABLE investments ADD COLUMN user_id    uuid REFERENCES users (id);
ALTER TABLE investments ADD COLUMN invested   numeric(15,2);
ALTER TABLE investments ADD COLUMN value_date date;
ALTER TABLE investments ADD COLUMN note       text;
ALTER TABLE investments ADD COLUMN created_at timestamptz NOT NULL DEFAULT now();
ALTER TABLE investments ADD COLUMN deleted_at timestamptz;
CREATE INDEX idx_investments_group ON investments (group_id) WHERE deleted_at IS NULL;
