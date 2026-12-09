-- V12: group splits and settle up (release 0.5.0). Online only: they need shared groups.
CREATE TABLE expense_split (
    id          uuid PRIMARY KEY,
    group_id    uuid          NOT NULL REFERENCES groups (id),
    created_by  uuid          NOT NULL REFERENCES users (id),
    paid_by     uuid          NOT NULL REFERENCES users (id),
    description varchar(200)  NOT NULL,
    amount      numeric(15,2) NOT NULL CHECK (amount > 0),
    split_date  date          NOT NULL,
    mode        varchar(10)   NOT NULL CHECK (mode IN ('EQUAL', 'EXACT', 'PERCENT')),
    created_at  timestamptz   NOT NULL DEFAULT now(),
    deleted_at  timestamptz
);
CREATE INDEX idx_expense_split_group ON expense_split (group_id) WHERE deleted_at IS NULL;

CREATE TABLE expense_split_share (
    split_id uuid          NOT NULL REFERENCES expense_split (id) ON DELETE CASCADE,
    user_id  uuid          NOT NULL REFERENCES users (id),
    amount   numeric(15,2) NOT NULL CHECK (amount >= 0),
    PRIMARY KEY (split_id, user_id)
);

-- Money one member handed to another to even things out.
CREATE TABLE settlement (
    id         uuid PRIMARY KEY,
    group_id   uuid          NOT NULL REFERENCES groups (id),
    created_by uuid          NOT NULL REFERENCES users (id),
    from_user  uuid          NOT NULL REFERENCES users (id),
    to_user    uuid          NOT NULL REFERENCES users (id),
    amount     numeric(15,2) NOT NULL CHECK (amount > 0),
    paid_on    date          NOT NULL,
    created_at timestamptz   NOT NULL DEFAULT now(),
    deleted_at timestamptz,
    CHECK (from_user <> to_user)
);
CREATE INDEX idx_settlement_group ON settlement (group_id) WHERE deleted_at IS NULL;
