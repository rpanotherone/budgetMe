# Groups frontend (module 1, Flutter)

Branch `feature/groups-fe` (cut from `v_0.0.1`, which has the Groups backend). The contract is `GROUPS_API.md`; this note only describes how the Flutter code is organised. Splits, per-group data and everything in `docs/POST_MVP_BACKLOG.md` are not part of it.

## Layout (`frontend/lib/features/groups`)

| Path | What |
|---|---|
| `data/group_models.dart` | `Group` (summary and detail in one type: id, name, `GroupType`, my `GroupRole`, member count, owner, optional invite code), `GroupMember`, `InviteRotation`, `JoinResult` (201 joined / 200 already a member). The role rules live on `Group` (`canRename`, `canLeave`, `canDelete`, `canManageMembers`, `canSeeInvite`), so screens never repeat them. |
| `data/group_failure.dart` | Sealed `GroupFailure` and `mapGroupError(DioException)`: 400 validation, 401 unauthenticated, 403 forbidden, 404 not found, 409 conflict (server message kept verbatim), 429 rate limited (with `Retry-After` seconds), everything else unavailable. `toString()` is the message, so the shared `apiErrorMessage` and `AsyncValueView` work unchanged. |
| `data/groups_repository.dart` | `GroupsRepository` interface, `HttpGroupsRepository` (shared authenticated Dio; Bearer token and refresh come from `AuthInterceptor`) and `groupsRepositoryProvider`. Every method throws a `GroupFailure`. |
| `data/mock_groups_repository.dart` | `MockGroupsRepository`: in-memory test double that applies the server rules (roles, last-admin 409, personal group 409, idempotent join, same 404 for outsiders). Used by widget tests only, never by the app. |
| `application/groups_providers.dart` | `groupsListProvider`, `groupDetailProvider(id)`, `groupMembersProvider(id)` (autoDispose `FutureProvider`s: loading, data, error; empty is an empty list) and `currentUserIdProvider`. |
| `presentation/pages` | `groups_page` (list), `create_group_page`, `join_group_page`, `group_detail_page`, `group_members_page`, plus the untouched `group_split_page` (mock-backed). |
| `presentation/widgets` | `group_widgets.dart` (role pill, avatar, snack, confirm and problem dialogs, `reportGroupFailure`), `group_flows.dart` (leave and delete flows shared by the detail and members screens). |

Shared code touched outside the feature: `ApiEndpoints` (group paths), `parseDataList` in `api_response.dart`, `validateGroupName` in `validators.dart` (1-100 characters, no control characters, as the backend NameRules).

## Routes (hash deep links, default-deny guard)

`/groups`, `/groups/new`, `/groups/join` (optional `?code=` prefill), `/groups/:id`, `/groups/:id/members`. The static segments are registered before `:id`. They are not in `publicPaths`, so a signed-out visit goes to the entry page like every other protected route; `router_matrix_test.dart` lists them and `groups_router_test.dart` runs the real router.

## Error handling rules

- 404 on a group (load or any action): back to `/groups` with "That group is no longer available to you." The only other 404 is `Member not found` for an ADMIN acting on someone who already left; the client recognises it by the word "member" in the message (the API has no error codes), refreshes the members and says so.
- 403: dialog with the server message plus "Your role may have changed", and the screen reloads so the buttons match the real role.
- 409 (last admin, personal group): dialog with the server message.
- 429 on join: amber banner and a disabled "Try again in mm:ss" button (`Retry-After`, 15 minutes if the header is missing); a blank code is caught in the app because the server counts every attempt.
- Network, 5xx: error state with Retry on loads, snack bar on actions.

## Behaviour notes

- Invite code (copy, new code) is shown only when the detail response carries it (ADMIN of a non-personal group). Copy only; no share plugin is in the project.
- The personal group is listed first and marked "Personal group | only you"; Leave, Delete, invite and member management are hidden for it (rename stays).
- A rename dialog is included on the detail screen (ADMIN) because the repository and the API support it; it is the only addition beyond the listed screens.
- The Groups list keeps a "Share a bill" card that opens the split screen. The split screen still reads its own mock repository.

## Tests (`frontend/test`)

`features/groups/groups_repository_test.dart` (every endpoint, every status mapping, malformed bodies, role rules), `groups_pages_test.dart` (every screen state and role), `groups_router_test.dart`, `groups_logic_test.dart` (validator, mock rules). Groups routes are also in the a11y matrices (`a11y_baseline`, `overflow_matrix`, `r3_contrast`, `r3_matrix`) and the `test/ui` matrices through `allScreens`.
