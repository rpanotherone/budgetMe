package com.spenticals.auth.service;

import com.spenticals.audit.service.SecurityAuditService;
import com.spenticals.common.exception.BadRequestException;
import com.spenticals.common.exception.ConflictException;
import com.spenticals.config.properties.SpenticalsProperties;
import com.spenticals.users.entity.User;
import com.spenticals.users.service.CurrentUserService;
import java.security.Principal;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.UUID;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Deletes an account (required by both app stores). In one transaction:
 * <ul>
 *   <li>every group nobody else belongs to (always the personal group) is removed with all its data;</li>
 *   <li>shared groups stay for the other members: the user leaves, ownership moves to another admin, and entries the
 *       user recorded remain, attributed to "Deleted user". A group where the user is the only admin blocks the
 *       deletion until another admin is chosen or the group is deleted;</li>
 *   <li>the user row is anonymised (it is still referenced by those shared entries) and can no longer sign in.</li>
 * </ul>
 * The e-mail address becomes free for a new registration. Security audit events (ids and IP only) are kept.
 */
@Service
public class AccountDeletionService {

    private record Membership(UUID groupId, String name, boolean archived, boolean admin, long others, long otherAdmins) {
    }

    private final CurrentUserService currentUserService;
    private final PasswordEncoder passwordEncoder;
    private final RefreshTokenStore refreshTokenStore;
    private final LoginThrottle throttle;
    private final JdbcTemplate jdbc;
    private final SecurityAuditService audit;

    public AccountDeletionService(CurrentUserService currentUserService, PasswordEncoder passwordEncoder,
            RefreshTokenStore refreshTokenStore, VerificationCodeStore verificationCodeStore,
            SpenticalsProperties properties, JdbcTemplate jdbc, SecurityAuditService audit) {
        this.currentUserService = currentUserService;
        this.passwordEncoder = passwordEncoder;
        this.refreshTokenStore = refreshTokenStore;
        this.throttle = new LoginThrottle(verificationCodeStore, properties);
        this.jdbc = jdbc;
        this.audit = audit;
    }

    @Transactional
    public void delete(Principal principal, String password, String clientIp) {
        User user = currentUserService.requireActiveUser(principal);
        UUID userId = user.getId();
        requirePassword(user, password, clientIp);

        // Lock the user's groups first, so a concurrent join or role change cannot slip between check and delete.
        jdbc.queryForList("select id from groups where id in (select group_id from group_members where user_id = ?) "
                + "order by id for update", UUID.class, userId);
        List<Membership> memberships = jdbc.query(
                "select g.id, g.name, g.deleted_at is not null as archived, m.role = 'ADMIN' as admin, "
                        + "(select count(*) from group_members o where o.group_id = g.id and o.user_id <> m.user_id) as others, "
                        + "(select count(*) from group_members o where o.group_id = g.id and o.user_id <> m.user_id "
                        + "   and o.role = 'ADMIN') as other_admins "
                        + "from group_members m join groups g on g.id = m.group_id where m.user_id = ?",
                (rs, i) -> new Membership(rs.getObject("id", UUID.class), rs.getString("name"),
                        rs.getBoolean("archived"), rs.getBoolean("admin"), rs.getLong("others"),
                        rs.getLong("other_admins")),
                userId);

        List<String> blocking = new ArrayList<>();
        for (Membership m : memberships) {
            if (!m.archived() && m.admin() && m.others() > 0 && m.otherAdmins() == 0) {
                blocking.add(m.name());
            }
        }
        if (!blocking.isEmpty()) {
            throw new ConflictException("You are the only admin of: " + String.join(", ", blocking)
                    + ". Make another member an admin or delete the group first.");
        }

        for (Membership m : memberships) {
            // an archived group is invisible to everyone, so nothing of it is worth keeping
            if (m.others() == 0 || (m.archived() && m.otherAdmins() == 0)) {
                purgeGroup(m.groupId());
            } else {
                jdbc.update("delete from group_members where group_id = ? and user_id = ?", m.groupId(), userId);
            }
        }
        // Groups still owned by the user (shared ones, or ones left earlier) pass to another admin.
        jdbc.update("update groups g set owner_id = (select m.user_id from group_members m where m.group_id = g.id "
                + "and m.role = 'ADMIN' order by m.joined_at, m.id limit 1) where g.owner_id = ?", userId);
        jdbc.update("update group_members set invited_by = null where invited_by = ?", userId);
        jdbc.update("update recurring_rule set deleted_at = now() where user_id = ? and deleted_at is null", userId);
        jdbc.update("update loans set deleted_at = now() where user_id = ? and deleted_at is null", userId);
        jdbc.update("update investments set deleted_at = now() where user_id = ? and deleted_at is null", userId);
        jdbc.update("delete from spending_rule where user_id = ?", userId);
        jdbc.update("delete from receipt where created_by = ?", userId);
        jdbc.update("delete from notifications where user_id = ?", userId);
        jdbc.update("delete from device_token where user_id = ?", userId);
        jdbc.update("delete from notification_preference where user_id = ?", userId);
        jdbc.update("delete from notification_dispatch where user_id = ?", userId);
        jdbc.update("delete from client_request where user_id = ?", userId);
        jdbc.update("delete from sync_log where user_id = ?", userId);
        jdbc.update("update users set email = ?, phone = null, full_name = 'Deleted user', avatar_url = null, "
                + "password_hash = '', status = 'INACTIVE', email_verified = false, preferred_currency = null, "
                + "locale = null where id = ?", "deleted-" + userId + "@deleted.invalid", userId);

        refreshTokenStore.revokeAllForUser(userId);
        audit.success(SecurityAuditService.ACCOUNT_DELETE, userId, null, null, clientIp);
    }

    /** Same lockout counters as sign-in, so a stolen access token cannot be used to guess the password. */
    private void requirePassword(User user, String password, String clientIp) {
        String identifier = user.getEmail().toLowerCase(Locale.ROOT);
        String ip = clientIp == null || clientIp.isBlank() ? "unknown" : clientIp;
        throttle.begin(identifier, ip);
        if (!passwordEncoder.matches(password, user.getPasswordHash())) {
            throttle.recordFailure(identifier, ip);
            // 400, not 401: the session is fine, and a 401 would make the app try to refresh it.
            throw new BadRequestException("The password is not correct");
        }
        throttle.recordSuccess(identifier, ip);
    }

    private void purgeGroup(UUID groupId) {
        String plans = "(select id from plans where group_id = ?)";
        jdbc.update("delete from investments where plan_id in " + plans, groupId);
        jdbc.update("delete from loans where plan_id in " + plans, groupId);
        jdbc.update("delete from loans where group_id = ?", groupId);
        jdbc.update("delete from investments where group_id = ?", groupId);
        jdbc.update("update transactions set recurring_rule_id = null where group_id = ?", groupId);
        jdbc.update("delete from transactions where group_id = ?", groupId);
        jdbc.update("delete from recurring_rule where group_id = ?", groupId);
        jdbc.update("delete from budget_allocations where plan_id in " + plans, groupId);
        jdbc.update("delete from plans where group_id = ?", groupId);
        jdbc.update("delete from spending_rule where group_id = ?", groupId);
        jdbc.update("delete from settlement where group_id = ?", groupId);
        jdbc.update("delete from expense_split where group_id = ?", groupId);
        jdbc.update("delete from category_group_settings where group_id = ?", groupId);
        jdbc.update("delete from categories where group_id = ? and parent_id is not null", groupId);
        jdbc.update("delete from categories where group_id = ?", groupId);
        jdbc.update("delete from group_members where group_id = ?", groupId);
        jdbc.update("delete from groups where id = ?", groupId);
    }
}
