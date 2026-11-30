-- 17-lite: security audit trail (login success/failure, logout, password reset, group join/leave/role change/delete).
-- Deliberately separate from the generic audit_log table of V1 (that one needs a NOT NULL entity_id and old/new JSON,
-- which does not fit "login failed for an unknown account"). No secrets and no PII beyond the user id and the client IP:
-- never an e-mail, phone, password, token or free text.
CREATE TABLE security_audit_event (
    id          uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    event_type  varchar(50)  NOT NULL,
    outcome     varchar(10)  NOT NULL,
    user_id     uuid,
    group_id    uuid,
    target_user_id uuid,
    ip_address  varchar(45),
    created_at  timestamptz  NOT NULL DEFAULT now(),
    CONSTRAINT security_audit_event_outcome_chk CHECK (outcome IN ('SUCCESS', 'FAILURE'))
);
-- No FK on user_id/group_id/target_user_id on purpose: the trail must survive deletes and must never block them.
CREATE INDEX idx_security_audit_event_created_at ON security_audit_event (created_at);
CREATE INDEX idx_security_audit_event_user ON security_audit_event (user_id, created_at);
