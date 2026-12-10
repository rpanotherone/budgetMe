package com.spenticals.plans;

import static com.spenticals.plans.PlansApi.data;
import static org.assertj.core.api.Assertions.assertThat;

import com.spenticals.infrastructure.notification.email.EmailClient;
import com.spenticals.infrastructure.notification.push.PushNotificationGateway;
import com.spenticals.infrastructure.notification.push.PushTokenInvalidException;
import com.spenticals.notifications.service.NotificationDispatchService;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;
import org.springframework.jdbc.core.JdbcTemplate;

/** Release 0.6.0: push and e-mail notifications, and the Idempotency-Key used by entries added offline. */
class NotificationsE2ETest {

    private static PlansApi api;

    @BeforeAll
    static void start() throws Exception {
        api = PlansApi.start("--spenticals.recurring.job-enabled=false", "--spenticals.notifications.job-enabled=false");
    }

    @AfterAll
    static void stop() throws Exception {
        if (api != null) {
            api.close();
        }
    }

    /** Records what would be sent; can be told to fail. */
    private static final class Outbox implements PushNotificationGateway {
        final List<String> pushes = new ArrayList<>();
        final List<String> mails = new ArrayList<>();
        boolean down;

        @Override
        public void send(String deviceToken, String title, String body) {
            if (deviceToken.startsWith("gone")) {
                throw new PushTokenInvalidException("gone");
            }
            if (down) {
                throw new IllegalStateException("down");
            }
            pushes.add(deviceToken + " | " + title + " | " + body);
        }

        final EmailClient mail = (to, subject, body) -> {
            if (down) {
                throw new IllegalStateException("down");
            }
            mails.add(to + " | " + subject + " | " + body);
        };
    }

    private static NotificationDispatchService dispatcher(Outbox outbox) {
        return new NotificationDispatchService(api.ctx.getBean(JdbcTemplate.class), outbox, outbox.mail);
    }

    private static void addExpense(PlansApi.Person p, String group, String amount) {
        var body = Map.of("type", "EXPENSE", "amount", amount, "categoryId", PlansApi.systemId("expense.dining"),
                "txnDate", LocalDate.now().toString(), "description", "Dinner");
        assertThat(api.post("/groups/" + group + "/transactions", body, p).statusCode()).isEqualTo(201);
    }

    @Test
    void anAlertIsSentOnceOnEachChannelThatIsOn() throws Exception {
        var a = api.newPerson("notify-a");
        String group = api.personalGroupId(a);
        api.exec("update users set email_verified = true where id = '" + a.id() + "'");
        assertThat(api.put("/users/me/notification-settings", Map.of("pushEnabled", true, "emailEnabled", true), a)
                .statusCode()).isEqualTo(200);
        assertThat(api.post("/users/me/devices", Map.of("token", "phone-a", "platform", "ANDROID"), a).statusCode())
                .isEqualTo(200);
        assertThat(api.post("/users/me/devices", Map.of("token", "gone-a", "platform", "IOS"), a).statusCode())
                .isEqualTo(200);
        assertThat(api.post("/groups/" + group + "/rules", Map.of("kind", "LARGE", "amount", "500"), a)
                .statusCode()).isEqualTo(201);
        var today = LocalDate.now();
        var plan = api.createPlan(a, group, today.getYear(), today.getMonthValue(), "1000");
        api.putAllocation(a, group, plan.path("id").asText(), PlansApi.systemId("expense.dining"), "600");
        addExpense(a, group, "700");

        Outbox outbox = new Outbox();
        outbox.down = true;
        dispatcher(outbox).dispatch();
        assertThat(outbox.pushes).isEmpty();

        // nothing was marked as sent while the services were down
        outbox.down = false;
        dispatcher(outbox).dispatch();
        assertThat(outbox.pushes).anyMatch(s -> s.contains("is over budget"))
                .anyMatch(s -> s.contains("Large expense: Rs 700"))
                .noneMatch(s -> s.startsWith("gone"));
        assertThat(outbox.mails).hasSize(1);
        assertThat(outbox.mails.get(0)).startsWith(a.email()).contains("over budget").contains("Large expense");

        int pushed = outbox.pushes.size();
        dispatcher(outbox).dispatch();
        assertThat(outbox.pushes).hasSize(pushed);
        assertThat(outbox.mails).hasSize(1);
        // the dead token was forgotten
        assertThat(api.ctx.getBean(JdbcTemplate.class).queryForObject(
                "select count(*) from device_token where user_id = ?", Long.class, a.id())).isEqualTo(1);
    }

    @Test
    void sharedExpensesNotifyTheOthersAndEmailIsOffUntilAsked() {
        var a = api.newPerson("notify-s1");
        var b = api.newPerson("notify-s2");
        var group = api.createGroup(a, "Flat", "FAMILY");
        api.addMember(a, group, b, "EDITOR");
        api.post("/users/me/devices", Map.of("token", "phone-s1", "platform", "ANDROID"), a);
        api.post("/users/me/devices", Map.of("token", "phone-s2", "platform", "ANDROID"), b);
        var settings = data(api.get("/users/me/notification-settings", b));
        assertThat(settings.path("emailEnabled").asBoolean()).isFalse();
        assertThat(settings.path("pushEnabled").asBoolean()).isTrue();
        // this server has neither channel configured
        assertThat(settings.path("pushAvailable").asBoolean()).isFalse();

        var split = Map.of("description", "Rent", "amount", "100", "date", LocalDate.now().toString(), "paidBy",
                a.id(), "mode", "EQUAL", "shares", List.of(Map.of("userId", a.id()), Map.of("userId", b.id())));
        assertThat(api.post("/groups/" + group.path("id").asText() + "/splits", split, a).statusCode()).isEqualTo(201);

        Outbox outbox = new Outbox();
        dispatcher(outbox).dispatch();
        assertThat(outbox.pushes).anyMatch(s -> s.startsWith("phone-s2 | New shared expense | Rent: your share is Rs 50"))
                .noneMatch(s -> s.startsWith("phone-s1 | New shared expense"));
        assertThat(outbox.mails).noneMatch(s -> s.startsWith(b.email()));

        // after signing out the phone gets nothing
        assertThat(api.post("/users/me/devices/remove", Map.of("token", "phone-s2"), b).statusCode()).isEqualTo(200);
        assertThat(api.ctx.getBean(JdbcTemplate.class).queryForObject(
                "select count(*) from device_token where user_id = ?", Long.class, b.id())).isZero();
    }

    @Test
    void theSameIdempotencyKeyCreatesOneEntry() throws Exception {
        var a = api.newPerson("idem-a");
        var other = api.newPerson("idem-b");
        String group = api.personalGroupId(a);
        String body = PlansApi.JSON.writeValueAsString(Map.of("type", "EXPENSE", "amount", "42.50", "categoryId",
                PlansApi.systemId("expense.dining"), "txnDate", LocalDate.now().toString()));
        String key = UUID.randomUUID().toString();

        var first = send(group, body, key, a);
        var second = send(group, body, key, a);
        assertThat(first.statusCode()).isEqualTo(201);
        assertThat(second.statusCode()).isEqualTo(201);
        assertThat(data(second).path("id").asText()).isEqualTo(data(first).path("id").asText());
        assertThat(data(api.get("/groups/" + group + "/transactions", a)).path("items")).hasSize(1);

        // a key belongs to its user
        assertThat(send(api.personalGroupId(other), body, key, other).statusCode()).isEqualTo(201);
        // a refused request keeps no key: the corrected one is created
        String retry = UUID.randomUUID().toString();
        assertThat(send(group, body.replace("42.50", "-1"), retry, a).statusCode()).isEqualTo(400);
        assertThat(send(group, body, retry, a).statusCode()).isEqualTo(201);
        assertThat(data(api.get("/groups/" + group + "/transactions", a)).path("items")).hasSize(2);
    }

    private static HttpResponse<String> send(String group, String body, String key, PlansApi.Person p)
            throws Exception {
        return HttpClient.newHttpClient().send(HttpRequest
                .newBuilder(URI.create(api.base() + "/groups/" + group + "/transactions"))
                .header("Authorization", "Bearer " + p.token())
                .header("Content-Type", "application/json")
                .header("Idempotency-Key", key)
                .POST(HttpRequest.BodyPublishers.ofString(body)).build(), HttpResponse.BodyHandlers.ofString());
    }
}
