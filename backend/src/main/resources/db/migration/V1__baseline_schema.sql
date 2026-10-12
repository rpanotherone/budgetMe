-- V1 baseline: schema for the 12 JPA entities as of module 0.3.
-- Enums are native PostgreSQL enum types because the entities map them with
-- @JdbcType(PostgreSQLEnumJdbcType) and columnDefinition = "<type_name>".

CREATE TYPE user_status AS ENUM ('ACTIVE', 'INACTIVE', 'BANNED');
CREATE TYPE group_type AS ENUM ('PERSONAL', 'FAMILY', 'BUSINESS');
CREATE TYPE plan_type AS ENUM ('FREE', 'PREMIUM');
CREATE TYPE member_role AS ENUM ('ADMIN', 'EDITOR', 'VIEWER');
CREATE TYPE period_type AS ENUM ('MONTHLY', 'YEARLY', 'CUSTOM');
CREATE TYPE txn_type AS ENUM ('INCOME', 'EXPENSE');
CREATE TYPE investment_type AS ENUM ('STOCK', 'MF', 'FD', 'REAL_ESTATE', 'GOLD', 'OTHER');
CREATE TYPE loan_direction AS ENUM ('LENT', 'BORROWED');
CREATE TYPE loan_status AS ENUM ('ACTIVE', 'SETTLED', 'OVERDUE');
CREATE TYPE notification_type AS ENUM ('ALERT', 'REMINDER', 'INSIGHT', 'SYSTEM');
CREATE TYPE notification_channel AS ENUM ('EMAIL', 'SMS', 'PUSH', 'WHATSAPP');
CREATE TYPE notification_status AS ENUM ('PENDING', 'SENT', 'FAILED', 'READ');
CREATE TYPE sync_operation AS ENUM ('INSERT', 'UPDATE', 'DELETE');

CREATE TABLE users (
    id                 uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    email              varchar(255) NOT NULL,
    phone              varchar(20),
    password_hash      text         NOT NULL,
    full_name          varchar(100),
    avatar_url         text,
    status             user_status  DEFAULT 'ACTIVE',
    email_verified     boolean      NOT NULL DEFAULT false,
    preferred_currency varchar(3),
    locale             varchar(10),
    CONSTRAINT uq_users_email UNIQUE (email)
);
CREATE UNIQUE INDEX uq_users_phone ON users (phone) WHERE phone IS NOT NULL;

CREATE TABLE groups (
    id            uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    name          varchar(100) NOT NULL,
    type          group_type   NOT NULL,
    invite_code   varchar(20)  NOT NULL,
    owner_id      uuid REFERENCES users (id),
    settings_json jsonb,
    plan_type     plan_type    DEFAULT 'FREE',
    CONSTRAINT uq_groups_invite_code UNIQUE (invite_code)
);
CREATE INDEX idx_groups_owner_id ON groups (owner_id);

CREATE TABLE group_members (
    id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    group_id   uuid REFERENCES groups (id),
    user_id    uuid REFERENCES users (id),
    role       member_role NOT NULL,
    joined_at  timestamptz DEFAULT now(),
    invited_by uuid REFERENCES users (id),
    CONSTRAINT uq_group_members_group_user UNIQUE (group_id, user_id)
);
CREATE INDEX idx_group_members_user_id ON group_members (user_id);

CREATE TABLE categories (
    id        uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    group_id  uuid REFERENCES groups (id),
    parent_id uuid REFERENCES categories (id),
    name      varchar(100) NOT NULL,
    icon      varchar(50),
    color     varchar(7),
    is_system boolean      NOT NULL DEFAULT false
);
CREATE INDEX idx_categories_group_id ON categories (group_id);
CREATE INDEX idx_categories_parent_id ON categories (parent_id);

CREATE TABLE plans (
    id               uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    group_id         uuid REFERENCES groups (id),
    name             varchar(100) NOT NULL,
    plan_category_id uuid REFERENCES categories (id),
    currency         varchar(3)   NOT NULL,
    period_type      period_type  NOT NULL,
    start_date       date         NOT NULL,
    end_date         date,
    dashboard_config jsonb
);
CREATE INDEX idx_plans_group_id ON plans (group_id);
CREATE INDEX idx_plans_plan_category_id ON plans (plan_category_id);

CREATE TABLE budget_allocations (
    id                  uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    plan_id             uuid REFERENCES plans (id),
    category_id         uuid REFERENCES categories (id),
    period_start        date          NOT NULL,
    period_end          date          NOT NULL,
    allocated_amount    numeric(15,2) NOT NULL,
    alert_threshold_pct integer
);
CREATE INDEX idx_budget_allocations_plan_id ON budget_allocations (plan_id);
CREATE INDEX idx_budget_allocations_category_id ON budget_allocations (category_id);

CREATE TABLE transactions (
    id              uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    plan_id         uuid REFERENCES plans (id),
    category_id     uuid REFERENCES categories (id),
    user_id         uuid REFERENCES users (id),
    amount          numeric(15,2) NOT NULL,
    type            txn_type      NOT NULL,
    txn_date        date          NOT NULL,
    description     text,
    receipt_url     text,
    is_recurring    boolean       NOT NULL DEFAULT false,
    recurrence_rule text,
    sync_device_id  varchar(64),
    sync_version    bigint
);
CREATE INDEX idx_transactions_plan_id ON transactions (plan_id);
CREATE INDEX idx_transactions_category_id ON transactions (category_id);
CREATE INDEX idx_transactions_user_id ON transactions (user_id);
CREATE INDEX idx_transactions_plan_txn_date ON transactions (plan_id, txn_date);

CREATE TABLE investments (
    id             uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    plan_id        uuid REFERENCES plans (id),
    name           varchar(200)    NOT NULL,
    type           investment_type NOT NULL,
    purchase_price numeric(15,4),
    quantity       numeric(15,4),
    purchase_date  date,
    current_value  numeric(15,2),
    ticker_symbol  varchar(20)
);
CREATE INDEX idx_investments_plan_id ON investments (plan_id);

CREATE TABLE loans (
    id                uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    plan_id           uuid REFERENCES plans (id),
    direction         loan_direction NOT NULL,
    counterparty_name varchar(100),
    principal_amount  numeric(15,2)  NOT NULL,
    interest_rate_pct numeric(5,2),
    start_date        date           NOT NULL,
    due_date          date,
    status            loan_status    DEFAULT 'ACTIVE'
);
CREATE INDEX idx_loans_plan_id ON loans (plan_id);

CREATE TABLE notifications (
    id            uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id       uuid REFERENCES users (id),
    type          notification_type    NOT NULL,
    channel       notification_channel NOT NULL,
    title         varchar(200),
    body          text,
    status        notification_status  DEFAULT 'PENDING',
    sent_at       timestamptz,
    metadata_json jsonb
);
CREATE INDEX idx_notifications_user_id ON notifications (user_id);

CREATE TABLE sync_log (
    id                uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id           uuid REFERENCES users (id),
    device_id         varchar(64)    NOT NULL,
    table_name        varchar(50)    NOT NULL,
    record_id         uuid           NOT NULL,
    operation         sync_operation NOT NULL,
    client_version    bigint,
    server_version    bigint,
    conflict_resolved boolean        NOT NULL DEFAULT false,
    synced_at         timestamptz    DEFAULT now()
);
CREATE INDEX idx_sync_log_user_id ON sync_log (user_id);
CREATE INDEX idx_sync_log_record ON sync_log (table_name, record_id);

CREATE TABLE audit_log (
    id             uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    actor_id       uuid REFERENCES users (id),
    action         varchar(100) NOT NULL,
    entity_type    varchar(50)  NOT NULL,
    entity_id      uuid         NOT NULL,
    old_value_json jsonb,
    new_value_json jsonb,
    ip_address     inet,
    created_at     timestamptz  DEFAULT now()
);
CREATE INDEX idx_audit_log_actor_id ON audit_log (actor_id);
CREATE INDEX idx_audit_log_entity ON audit_log (entity_type, entity_id);
