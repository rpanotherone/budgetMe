# Groups API (module 1, backend)

Branch `feature/groups-v1`. Base path `/api/v1` (configurable). Every endpoint needs `Authorization: Bearer <access token>`; an unauthenticated call is 401. All bodies are JSON in the usual envelope:

    { "success": true|false, "message": "...", "data": ... }      // data is null on failures and on void successes

IDs are UUIDs. A malformed UUID in the path is `400 Invalid request parameter`.

## Concepts

- **Group types:** `PERSONAL` (created automatically, one per user), `FAMILY`, `BUSINESS` (created with `POST /groups`).
- **Roles:** `ADMIN` > `EDITOR` > `VIEWER`. The creator of a group is its owner and first ADMIN. People who join by code are VIEWERs.
- **Personal group:** every user gets one named "Personal" at registration (same transaction; migration V3 backfilled existing users). It cannot be left, deleted, joined, rotated or have its members changed (all 409), it has no invite code, but it can be renamed.
- **Soft delete:** `DELETE /groups/{id}` sets `deleted_at`. An archived group disappears from the list and every endpoint answers 404 (also for its former admins). Rows are kept.
- **Tenant isolation:** whoever is not a member of an ACTIVE group (unknown id, someone else's group, archived group) gets exactly the same `404 Group not found` on every endpoint. Existence is never revealed. A member whose role is too low gets `403`.

## Endpoints

| Method and path | Who | Success | Notes |
|---|---|---|---|
| `POST /groups` | any user | 201 group | body `{name, type}`; type `FAMILY` or `BUSINESS` (`PERSONAL` is 400). Creator becomes ADMIN and owner. Response contains `inviteCode`. |
| `GET /groups` | any user | 200 list | my active groups: `{id, name, type, myRole, memberCount, ownerId}`. PERSONAL first, then by type and name. One query (no N+1). No invite codes. |
| `GET /groups/{id}` | member | 200 group | `{id, name, type, myRole, memberCount, ownerId, inviteCode?, settings}`; `inviteCode` only for an ADMIN of a non-personal group. |
| `PATCH /groups/{id}` | ADMIN | 200 group | body `{name?, settings?}`; at least one. `settings` replaces the whole object (max 4096 characters of JSON). |
| `DELETE /groups/{id}` | ADMIN | 200 | soft delete. PERSONAL: 409. The last admin may delete the group. |
| `POST /groups/join` | any user | 201 group (joined) / 200 group (already a member) | body `{inviteCode}`; joins as VIEWER. Rate limited. See below. |
| `POST /groups/{id}/invite/rotate` | ADMIN | 200 `{inviteCode, rotatedAt}` | old code stops working immediately. PERSONAL: 409. |
| `GET /groups/{id}/members` | member | 200 list | `{userId, displayName, role, joinedAt, email?}` oldest first; `email` only when the caller is an ADMIN. |
| `PATCH /groups/{id}/members/{userId}` | ADMIN | 200 member | body `{role}` (`ADMIN`/`EDITOR`/`VIEWER`, case-insensitive; anything else 400). Demoting the last admin: 409. Same role again: 200, no change. |
| `DELETE /groups/{id}/members/{userId}` | ADMIN (or the member themselves) | 200 | removing yourself is the leave path and is allowed for any member. Last admin: 409. |
| `POST /groups/{id}/leave` | member | 200 | last admin: 409. PERSONAL: 409. |

## Roles matrix

| Action | VIEWER | EDITOR | ADMIN |
|---|---|---|---|
| See group, list members (no e-mails) | yes | yes | yes |
| See e-mails of members, see the invite code | no | no | yes |
| Create/edit data inside the group (later modules, `requireRole(.., EDITOR)`) | no | yes | yes |
| Rename, settings, rotate code, change roles, remove members | no | no | yes |
| Delete the group | no | no | yes (even as last admin) |
| Leave the group | yes | yes | yes, unless last admin |

## Error cases

| Status | When | Message (examples) |
|---|---|---|
| 400 | blank/overlong/control-character name (1-100 characters, NameRules, max 400 UTF-8 bytes), missing or unknown `type`, `PERSONAL` on create, unknown role, empty PATCH, oversized settings, blank or oversized `inviteCode`, malformed JSON or UUID | `name must not be blank`, `role must be one of ADMIN, EDITOR, VIEWER`, `A personal group is created automatically and cannot be created manually` |
| 401 | no/invalid token, user deleted or not ACTIVE | `Authentication required` |
| 403 | caller is a member but the role is too low | `You do not have permission to do this in this group` |
| 404 | not a member / unknown / archived group (`Group not found`); target is not a member (`Member not found`, only reachable by an ADMIN); invite code unknown, rotated, malformed, PERSONAL or archived (`Invite code is invalid or no longer active`) | |
| 409 | last admin leaves, is demoted or removed (`A group must keep at least one admin. Make another member an admin first, or delete the group.`); PERSONAL group deleted, left, rotated or its members changed | |
| 429 | too many join attempts, with `Retry-After` | `Too many attempts to join a group. Try again later.` |
| 503 | Redis (rate limit store) unavailable | generic message (fail closed) |

## Joining with a code

- The code is 12 characters from `ABCDEFGHJKMNPQRSTUVWXYZ23456789` (no 0/O, 1/I/L), generated with `SecureRandom`, unique, case-insensitive on input (trimmed and upper-cased).
- **Joining twice is idempotent:** the first join is `201`, any later join with a valid code is `200` with the group as the caller sees it; the existing role is never changed (an ADMIN or EDITOR who pastes the code again keeps their role).
- Wrong shape, unknown, rotated, archived and PERSONAL codes are the same `404`, so a guesser learns nothing.
- Rate limit (every attempt counts, per authenticated user and per client IP, fixed window, same Redis/memory store as the login lockout): settings `spenticals.security.group-join-throttle.*` (`GROUP_JOIN_THROTTLE_ENABLED`, `GROUP_JOIN_WINDOW_MINUTES=15`, `GROUP_JOIN_MAX_PER_USER=10`, `GROUP_JOIN_MAX_PER_IP=30`). Behind a reverse proxy set `server.forward-headers-strategy` (see LOCAL_SETUP.md), otherwise everybody shares one IP counter.
- Adding another invite channel later (e-mail, phone): validate that channel's own token, then call `GroupMemberService.addMember(group, user, role, invitedBy)`; nothing in the code-based flow has to change.

## Last-admin guard and concurrency

Every operation that can remove or demote an admin (change role, remove, leave, delete, rotate) calls `GroupAccessService.requireRoleForUpdate` / `requireMemberForUpdate`, which runs `SELECT ... FOR UPDATE` on the group row, then re-reads the caller's membership, then counts admins and writes, all in one transaction. Concurrent admins are serialised: the second sees the first one's result and gets 409/403/404 instead of leaving the group without an admin. Migration V3 adds a deferred constraint trigger on `group_members` that refuses to commit an active group without an ADMIN (safety net, error code 23514). `GroupsLastAdminConcurrencyE2ETest` races admins against each other and fails when the lock is removed.

## Using `GroupAccessService` in later modules

Every module that stores data per group (categories, plans, transactions, ...) must start each service method with one of these calls, using the group id from the request (or from the parent row) and the authenticated user. Do not load group-owned rows by their own id alone; always include the group id the access check was done for.

```java
@Service
public class CategoryServiceImpl {
    private final GroupAccessService access;
    private final CurrentUserService currentUser;
    ...
    @Transactional(readOnly = true)
    public List<CategoryResponse> list(Principal principal, UUID groupId) {
        access.requireMember(groupId, principal);                      // any role; non-member -> 404
        return repo.findByGroupId(groupId)...;
    }

    @Transactional
    public CategoryResponse create(Principal principal, UUID groupId, CreateCategoryRequest req) {
        GroupAccess a = access.requireRole(groupId, principal, MemberRole.EDITOR);   // VIEWER -> 403
        ...                                                              // a.group(), a.role(), a.user()
    }
}
```

| Method | Meaning |
|---|---|
| `requireMember(groupId, User or Principal)` | any role; returns `GroupAccess(group, membership, user)` |
| `requireRole(groupId, User or Principal, minRole)` | `EDITOR` for writes, `ADMIN` for management; 403 when too low |
| `requireMemberForUpdate` / `requireRoleForUpdate(groupId, User, minRole)` | same, plus a row lock on the group; needs an active transaction; use for anything that changes memberships |

Outsiders and archived groups always give the same 404; the caller never needs its own existence check. `CurrentUserService.requireActiveUser(principal)` resolves the authenticated e-mail to the active user (401 otherwise).

## Database (migration V3)

- `groups.deleted_at timestamptz`, `groups.invite_code_rotated_at timestamptz`; `invite_code` stays `varchar(20) NOT NULL UNIQUE`.
- Partial unique index `uq_groups_one_active_personal_per_owner`.
- Deferred constraint trigger `trg_group_members_keep_admin` (an active group always has at least one ADMIN row).
- Backfill: one PERSONAL group named `Personal` plus an ADMIN membership for every user that has none (invite code `P` + 16 random hex characters, never exposed).

## Tests

Backend only; Postgres from `ScratchDb` (`SPENTICALS_TEST_REQUIRE_PG=true`), memory stores, no Redis needed.

| Class | What |
|---|---|
| `GroupAccessServiceTest`, `GroupServiceImplTest`, `GroupMemberServiceImplTest`, `GroupInviteServiceImplTest`, `GroupJoinThrottleTest`, `InviteCodeGeneratorTest`, `GroupValidatorTest`, `GroupMapperTest`, `PersonalGroupServiceTest`, `CurrentUserServiceTest`, `MemberRoleTest`, `RegisterPersonalGroupTest` | unit tests of every rule |
| `GroupControllerTest` | status codes and error bodies (standalone MockMvc) |
| `GroupsApiE2ETest` | every endpoint on the real app and Postgres |
| `GroupsCrossTenantE2ETest` | user B against user A's group on every endpoint: identical 404, nothing changed |
| `GroupsLastAdminConcurrencyE2ETest` | races for the last-admin guard, joins and deletes |
| `GroupsV3MigrationTest`, `FlywayMigrationTest`, `JpaSchemaTest` | V3 on top of V1/V2 with data, backfill, trigger, Hibernate validate |
