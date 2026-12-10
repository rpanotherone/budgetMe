package com.spenticals.notifications.service;

import com.spenticals.infrastructure.notification.email.EmailClient;
import com.spenticals.infrastructure.notification.push.NoopPushNotificationGateway;
import com.spenticals.infrastructure.notification.push.PushNotificationGateway;
import com.spenticals.notifications.dto.NotificationSettings;
import com.spenticals.users.entity.User;
import com.spenticals.users.service.CurrentUserService;
import java.security.Principal;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** A person's notification switches and the phones that receive push messages. */
@Service
public class NotificationSettingsService {

    private final CurrentUserService users;
    private final JdbcTemplate jdbc;
    private final boolean pushConfigured;
    private final boolean emailConfigured;

    public NotificationSettingsService(CurrentUserService users, JdbcTemplate jdbc, PushNotificationGateway push,
            EmailClient email) {
        this.users = users;
        this.jdbc = jdbc;
        this.pushConfigured = !(push instanceof NoopPushNotificationGateway);
        this.emailConfigured = email.enabled();
    }

    @Transactional(readOnly = true)
    public NotificationSettings get(Principal principal) {
        User user = users.requireActiveUser(principal);
        return jdbc.query("select push_enabled, email_enabled from notification_preference where user_id = ?",
                rs -> rs.next() ? view(user, rs.getBoolean(1), rs.getBoolean(2)) : view(user, true, false),
                user.getId());
    }

    @Transactional
    public NotificationSettings update(Principal principal, boolean push, boolean email) {
        User user = users.requireActiveUser(principal);
        // Turning a channel on starts from now: what happened while it was off is not sent.
        jdbc.update("insert into notification_preference (user_id, push_enabled, email_enabled) values (?, ?, ?) "
                + "on conflict (user_id) do update set push_enabled = excluded.push_enabled, "
                + "email_enabled = excluded.email_enabled, enabled_since = case when "
                + "(excluded.push_enabled and not notification_preference.push_enabled) or "
                + "(excluded.email_enabled and not notification_preference.email_enabled) then now() "
                + "else notification_preference.enabled_since end", user.getId(), push, email);
        return view(user, push, email);
    }

    @Transactional
    public void register(Principal principal, String token, String platform) {
        User user = users.requireActiveUser(principal);
        jdbc.update("insert into notification_preference (user_id) values (?) on conflict do nothing", user.getId());
        // A phone belongs to whoever signed in on it last.
        jdbc.update("insert into device_token (token, user_id, platform) values (?, ?, ?) on conflict (token) "
                + "do update set user_id = excluded.user_id, platform = excluded.platform, updated_at = now()",
                token, user.getId(), platform);
    }

    @Transactional
    public void unregister(Principal principal, String token) {
        User user = users.requireActiveUser(principal);
        jdbc.update("delete from device_token where token = ? and user_id = ?", token, user.getId());
    }

    private NotificationSettings view(User user, boolean push, boolean email) {
        return new NotificationSettings(push, email, pushConfigured, emailConfigured && user.isEmailVerified());
    }
}
