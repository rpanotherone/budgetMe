-- V11: rules (release 0.5.0).
--  * KEYWORD: a note containing the word suggests the category.
--  * LARGE: an expense at or above the amount raises an alert in the app.
CREATE TABLE spending_rule (
    id          uuid PRIMARY KEY,
    group_id    uuid        NOT NULL REFERENCES groups (id),
    user_id     uuid        NOT NULL REFERENCES users (id),
    kind        varchar(10) NOT NULL CHECK (kind IN ('KEYWORD', 'LARGE')),
    keyword     varchar(100),
    category_id uuid REFERENCES categories (id),
    amount      numeric(15,2),
    created_at  timestamptz NOT NULL DEFAULT now(),
    CHECK ((kind = 'KEYWORD' AND keyword IS NOT NULL AND category_id IS NOT NULL)
        OR (kind = 'LARGE' AND amount IS NOT NULL AND amount > 0))
);
CREATE INDEX idx_spending_rule_group ON spending_rule (group_id);
