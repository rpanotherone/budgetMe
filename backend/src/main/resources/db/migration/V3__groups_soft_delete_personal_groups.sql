-- V3: Groups v1.
--  * soft delete (deleted_at) and invite code rotation timestamp on groups
--  * exactly one active PERSONAL group per owner (partial unique index)
--  * DB-level safety net: an active group always keeps at least one ADMIN member (deferred constraint trigger).
--    The service enforces the same rule first (row lock on the group + count), the trigger only catches bugs/races.
--  * backfill: every existing user gets a PERSONAL group named 'Personal' with an ADMIN membership.

ALTER TABLE groups ADD COLUMN deleted_at timestamptz;
ALTER TABLE groups ADD COLUMN invite_code_rotated_at timestamptz;

CREATE INDEX idx_groups_active ON groups (id) WHERE deleted_at IS NULL;
CREATE UNIQUE INDEX uq_groups_one_active_personal_per_owner ON groups (owner_id)
    WHERE type = 'PERSONAL' AND deleted_at IS NULL;

CREATE FUNCTION trg_group_keeps_admin() RETURNS trigger AS $$
DECLARE
    gid uuid;
BEGIN
    IF TG_OP = 'DELETE' THEN
        gid := OLD.group_id;
    ELSE
        gid := NEW.group_id;
    END IF;
    IF EXISTS (SELECT 1 FROM groups g WHERE g.id = gid AND g.deleted_at IS NULL)
       AND NOT EXISTS (SELECT 1 FROM group_members m WHERE m.group_id = gid AND m.role = 'ADMIN') THEN
        RAISE EXCEPTION 'group % must keep at least one ADMIN member', gid USING ERRCODE = '23514';
    END IF;
    RETURN NULL;
END;
$$ LANGUAGE plpgsql;

CREATE CONSTRAINT TRIGGER trg_group_members_keep_admin
    AFTER INSERT OR UPDATE OR DELETE ON group_members
    DEFERRABLE INITIALLY DEFERRED
    FOR EACH ROW EXECUTE FUNCTION trg_group_keeps_admin();

-- Backfill. The invite code of a PERSONAL group is never shown or accepted by the API; it only has to be unique.
WITH new_groups AS (
    INSERT INTO groups (id, name, type, invite_code, owner_id, plan_type)
    SELECT gen_random_uuid(), 'Personal', 'PERSONAL',
           'P' || upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 16)), u.id, 'FREE'
    FROM users u
    WHERE NOT EXISTS (SELECT 1 FROM groups g
                      WHERE g.owner_id = u.id AND g.type = 'PERSONAL' AND g.deleted_at IS NULL)
    RETURNING id, owner_id
)
INSERT INTO group_members (id, group_id, user_id, role, joined_at)
SELECT gen_random_uuid(), ng.id, ng.owner_id, 'ADMIN', now() FROM new_groups ng;
