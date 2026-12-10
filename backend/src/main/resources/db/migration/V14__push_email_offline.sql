-- V14: push and email notifications, and safe retry of entries added offline (release 0.6.0).
--  * The users row is anonymised rather than deleted, so account deletion removes these rows itself.
CREATE TABLE device_token (
    token      varchar(4096) PRIMARY KEY,
    user_id    uuid        NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    platform   varchar(10) NOT NULL CHECK (platform IN ('ANDROID', 'IOS')),
    updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX idx_device_token_user ON device_token (user_id);

-- enabled_since: nothing that happened before the person turned notifications on is sent.
CREATE TABLE notification_preference (
    user_id       uuid PRIMARY KEY REFERENCES users (id) ON DELETE CASCADE,
    push_enabled  boolean     NOT NULL DEFAULT true,
    email_enabled boolean     NOT NULL DEFAULT false,
    enabled_since timestamptz NOT NULL DEFAULT now()
);

-- One row per (person, event, channel): an alert is sent once.
CREATE TABLE notification_dispatch (
    user_id    uuid         NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    event_key  varchar(200) NOT NULL,
    channel    varchar(8)   NOT NULL CHECK (channel IN ('PUSH', 'EMAIL')),
    created_at timestamptz  NOT NULL DEFAULT now(),
    PRIMARY KEY (user_id, event_key, channel)
);

-- Idempotency-Key of a created transaction: sending the same offline entry twice creates it once.
CREATE TABLE client_request (
    user_id        uuid        NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    client_key     uuid        NOT NULL,
    transaction_id uuid REFERENCES transactions (id) ON DELETE CASCADE,
    created_at     timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (user_id, client_key)
);
