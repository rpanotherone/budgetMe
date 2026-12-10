package com.spenticals.notifications.service;

import com.spenticals.budgets.dto.BudgetStatus;
import com.spenticals.budgets.service.BudgetMath;
import com.spenticals.budgets.validator.BudgetValidator;
import com.spenticals.infrastructure.notification.email.EmailClient;
import com.spenticals.infrastructure.notification.push.NoopPushNotificationGateway;
import com.spenticals.infrastructure.notification.push.PushNotificationGateway;
import com.spenticals.infrastructure.notification.push.PushTokenInvalidException;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.sql.Timestamp;
import java.text.NumberFormat;
import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;

/**
 * Finds what each person should be told (budget limits, large expenses, recurring entries added, shared expenses and
 * payments by others) and sends it once per channel: one push message per event, one e-mail listing the new ones.
 * An event is claimed in {@code notification_dispatch} before it is sent and released if sending fails, so it is tried
 * again on the next run and two servers cannot both send it.
 */
@Service
public class NotificationDispatchService {

    private static final Logger log = LoggerFactory.getLogger(NotificationDispatchService.class);
    private static final int MAX_PUSH_PER_RUN = 5;
    private static final int LOOK_BACK_DAYS = 3;

    record Event(String key, String title, String body) {
    }

    private record Person(UUID id, String email, boolean push, boolean mail, Instant since) {
    }

    private record Limit(String planId, String key, String name, BigDecimal spent, BigDecimal limit, int threshold) {
    }

    private final JdbcTemplate jdbc;
    private final PushNotificationGateway push;
    private final EmailClient email;
    private final Clock clock;

    @Autowired
    public NotificationDispatchService(JdbcTemplate jdbc, PushNotificationGateway push, EmailClient email) {
        this(jdbc, push, email, Clock.systemDefaultZone());
    }

    public NotificationDispatchService(JdbcTemplate jdbc, PushNotificationGateway push, EmailClient email,
            Clock clock) {
        this.jdbc = jdbc;
        this.push = push;
        this.email = email;
        this.clock = clock;
    }

    /** Sends everything that is due. Returns the number of messages sent. */
    public int dispatch() {
        boolean pushOn = !(push instanceof NoopPushNotificationGateway);
        boolean mailOn = email.enabled();
        if (!pushOn && !mailOn) {
            return 0;
        }
        List<Person> people = jdbc.query("select u.id, u.email, p.push_enabled, p.email_enabled and u.email_verified, "
                + "p.enabled_since from notification_preference p join users u on u.id = p.user_id "
                + "where u.status = 'ACTIVE' and (p.push_enabled or p.email_enabled)",
                (rs, i) -> new Person(rs.getObject(1, UUID.class), rs.getString(2), rs.getBoolean(3),
                        rs.getBoolean(4), rs.getTimestamp(5).toInstant()));
        int sent = 0;
        for (Person person : people) {
            try {
                sent += notify(person, pushOn, mailOn);
            } catch (RuntimeException e) {
                log.warn("notifications failed for user {}: {}", person.id(), e.getClass().getSimpleName());
            }
        }
        return sent;
    }

    private int notify(Person person, boolean pushOn, boolean mailOn) {
        List<String> tokens = pushOn && person.push()
                ? jdbc.queryForList("select token from device_token where user_id = ?", String.class, person.id())
                : List.of();
        boolean mail = mailOn && person.mail();
        if (tokens.isEmpty() && !mail) {
            return 0;
        }
        List<Event> events = events(person);
        int sent = 0;
        if (!tokens.isEmpty()) {
            for (Event event : events) {
                if (sent >= MAX_PUSH_PER_RUN) {
                    break;
                }
                if (!claim(person.id(), event, "PUSH")) {
                    continue;
                }
                if (sendPush(tokens, event)) {
                    sent++;
                } else {
                    release(person.id(), event, "PUSH");
                }
            }
        }
        return mail ? sent + sendMail(person, events) : sent;
    }

    private int sendMail(Person person, List<Event> events) {
        List<Event> fresh = events.stream().filter(e -> claim(person.id(), e, "EMAIL")).toList();
        if (fresh.isEmpty()) {
            return 0;
        }
        StringBuilder text = new StringBuilder("What is new in Spenticals:\n");
        fresh.forEach(e -> text.append("\n- ").append(e.title()).append(": ").append(e.body()));
        text.append("\n\nYou can turn these e-mails off in the app under Profile, Notification settings.\n");
        try {
            email.send(person.email(),
                    fresh.size() == 1 ? fresh.get(0).title() : fresh.size() + " new Spenticals alerts",
                    text.toString());
            return 1;
        } catch (RuntimeException e) {
            fresh.forEach(event -> release(person.id(), event, "EMAIL"));
            log.warn("notification e-mail failed for user {}: {}", person.id(), e.getClass().getSimpleName());
            return 0;
        }
    }

    /** True when at least one phone took the message. */
    private boolean sendPush(List<String> tokens, Event event) {
        boolean delivered = false;
        for (String token : tokens) {
            try {
                push.send(token, event.title(), event.body());
                delivered = true;
            } catch (PushTokenInvalidException e) {
                jdbc.update("delete from device_token where token = ?", token);
            } catch (RuntimeException e) {
                log.warn("push failed: {}", e.getMessage());
            }
        }
        return delivered;
    }

    private boolean claim(UUID user, Event event, String channel) {
        return jdbc.update("insert into notification_dispatch (user_id, event_key, channel) values (?, ?, ?) "
                + "on conflict do nothing", user, event.key(), channel) == 1;
    }

    private void release(UUID user, Event event, String channel) {
        jdbc.update("delete from notification_dispatch where user_id = ? and event_key = ? and channel = ?", user,
                event.key(), channel);
    }

    private List<Event> events(Person person) {
        Instant floor = clock.instant().minus(LOOK_BACK_DAYS, ChronoUnit.DAYS);
        Timestamp since = Timestamp.from(person.since().isAfter(floor) ? person.since() : floor);
        UUID user = person.id();
        List<Event> events = new ArrayList<>();
        budgets(user, events);

        // Expenses at or above the group's lowest "large expense" rule.
        events.addAll(jdbc.query("select t.id, t.amount, c.name from transactions t "
                + "join group_members m on m.group_id = t.group_id and m.user_id = ? "
                + "join groups g on g.id = t.group_id and g.deleted_at is null "
                + "left join categories c on c.id = t.category_id "
                + "where t.deleted_at is null and t.type = 'EXPENSE' and t.created_at > ? and t.amount >= "
                + "(select min(r.amount) from spending_rule r where r.group_id = t.group_id and r.kind = 'LARGE') "
                + "order by t.created_at",
                (rs, i) -> new Event("large:" + rs.getString(1), "Large expense: " + money(rs.getBigDecimal(2)),
                        rs.getString(3) == null ? "A new expense." : "In " + rs.getString(3) + "."),
                user, since));

        events.addAll(jdbc.query("select t.id, t.amount, coalesce(nullif(t.description, ''), c.name) "
                + "from transactions t left join categories c on c.id = t.category_id "
                + "where t.user_id = ? and t.recurring_rule_id is not null and t.deleted_at is null "
                + "and t.created_at > ? order by t.created_at",
                (rs, i) -> new Event("recurring:" + rs.getString(1), "Recurring entry added",
                        rs.getString(3) + ": " + money(rs.getBigDecimal(2))),
                user, since));

        events.addAll(jdbc.query("select e.id, e.description, s.amount from expense_split_share s "
                + "join expense_split e on e.id = s.split_id "
                + "join group_members m on m.group_id = e.group_id and m.user_id = s.user_id "
                + "join groups g on g.id = e.group_id and g.deleted_at is null "
                + "where s.user_id = ? and e.created_by <> ? and e.deleted_at is null and e.created_at > ? "
                + "order by e.created_at",
                (rs, i) -> new Event("split:" + rs.getString(1), "New shared expense",
                        rs.getString(2) + ": your share is " + money(rs.getBigDecimal(3))),
                user, user, since));

        events.addAll(jdbc.query("select s.id, s.amount, u.full_name from settlement s "
                + "join users u on u.id = s.from_user "
                + "join group_members m on m.group_id = s.group_id and m.user_id = s.to_user "
                + "join groups g on g.id = s.group_id and g.deleted_at is null "
                + "where s.to_user = ? and s.created_by <> ? and s.deleted_at is null and s.created_at > ? "
                + "order by s.created_at",
                (rs, i) -> new Event("settle:" + rs.getString(1), "Payment recorded",
                        rs.getString(3) + " paid you " + money(rs.getBigDecimal(2))),
                user, user, since));
        return events;
    }

    /** This month's budgets near or over their limit: the same rule as the Budget screen. */
    private void budgets(UUID user, List<Event> events) {
        LocalDate today = LocalDate.now(clock);
        String plans = "from plans p join group_members m on m.group_id = p.group_id and m.user_id = ? "
                + "join groups g on g.id = p.group_id and g.deleted_at is null ";
        String spent = "coalesce((select sum(t.amount) from transactions t left join categories tc on "
                + "tc.id = t.category_id where t.group_id = p.group_id and t.type = 'EXPENSE' and t.deleted_at is null "
                + "and t.txn_date between p.start_date and p.end_date%s), 0)";
        String current = " where p.archived_at is null and ? between p.start_date and p.end_date";

        List<Limit> limits = new ArrayList<>(jdbc.query("select p.id, p.total_amount, " + spent.formatted("") + " "
                + plans + current,
                (rs, i) -> new Limit(rs.getString(1), "total", "Your budget", rs.getBigDecimal(3),
                        rs.getBigDecimal(2), BudgetValidator.DEFAULT_THRESHOLD),
                user, today));
        limits.addAll(jdbc.query("select p.id, a.category_id, coalesce(o.display_name, c.name), a.allocated_amount, "
                + spent.formatted(" and (t.category_id = a.category_id or tc.parent_id = a.category_id)")
                + ", a.alert_threshold_pct " + plans
                + "join budget_allocations a on a.plan_id = p.id join categories c on c.id = a.category_id "
                + "left join category_group_settings o on o.group_id = p.group_id and o.category_id = c.id" + current,
                (rs, i) -> new Limit(rs.getString(1), rs.getString(2), rs.getString(3), rs.getBigDecimal(5),
                        rs.getBigDecimal(4), BudgetValidator.effectiveThreshold((Integer) rs.getObject(6))),
                user, today));

        for (Limit limit : limits) {
            if (limit.limit().signum() == 0) {
                continue;
            }
            BudgetStatus status = BudgetMath.status(limit.spent(), limit.limit(), limit.threshold());
            if (status == BudgetStatus.OK) {
                continue;
            }
            String title = status == BudgetStatus.OVER ? limit.name() + " is over budget"
                    : limit.name() + " is at " + BudgetMath.percent(limit.spent(), limit.limit())
                            .setScale(0, RoundingMode.DOWN) + "%";
            events.add(new Event("budget:" + limit.planId() + ":" + limit.key() + ":" + status, title,
                    money(limit.spent()) + " of " + money(limit.limit()) + " used this month."));
        }
    }

    private static String money(BigDecimal amount) {
        NumberFormat format = NumberFormat.getNumberInstance(Locale.of("en", "IN"));
        format.setMaximumFractionDigits(2);
        return "Rs " + format.format(amount);
    }
}
