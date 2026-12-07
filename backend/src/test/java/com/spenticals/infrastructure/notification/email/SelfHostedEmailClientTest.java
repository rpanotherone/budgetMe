package com.spenticals.infrastructure.notification.email;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.sun.net.httpserver.HttpServer;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.concurrent.CopyOnWriteArrayList;
import java.util.concurrent.atomic.AtomicInteger;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;

class SelfHostedEmailClientTest {

    private HttpServer server;
    private final List<String> auth = new CopyOnWriteArrayList<>();
    private final List<String> bodies = new CopyOnWriteArrayList<>();
    private final AtomicInteger calls = new AtomicInteger();

    /** Starts a server whose n-th call (1-based) answers statuses[min(n, len) - 1]. */
    private String serve(int... statuses) throws Exception {
        server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        server.createContext("/v1/emails", ex -> {
            int n = calls.incrementAndGet();
            auth.add(ex.getRequestHeaders().getFirst("Authorization"));
            bodies.add(new String(ex.getRequestBody().readAllBytes(), StandardCharsets.UTF_8));
            int status = statuses[Math.min(n, statuses.length) - 1];
            byte[] resp = "{}".getBytes(StandardCharsets.UTF_8);
            ex.getResponseHeaders().add("Content-Type", "application/json");
            ex.sendResponseHeaders(status, resp.length);
            ex.getResponseBody().write(resp);
            ex.close();
        });
        server.start();
        return "http://127.0.0.1:" + server.getAddress().getPort() + "/";
    }

    private SelfHostedEmailClient client(String url, int retries) {
        return new SelfHostedEmailClient(url, "secret", 500, 1000, retries, 1);
    }

    @AfterEach
    void stop() {
        if (server != null) {
            server.stop(0);
        }
    }

    @Test
    void sendsBearerAuthenticatedJson() throws Exception {
        client(serve(202), 2).send("a@example.com", "Subj", "Body 123456");
        assertThat(calls.get()).isEqualTo(1);
        assertThat(auth).containsExactly("Bearer secret");
        assertThat(bodies.get(0)).contains("\"to\":\"a@example.com\"").contains("\"subject\":\"Subj\"")
                .contains("\"text\":\"Body 123456\"").contains("\"idempotencyKey\"");
    }

    @Test
    void sendsTheHtmlPartWhenGivenAndOmitsItOtherwise() throws Exception {
        SelfHostedEmailClient c = client(serve(202), 0);
        c.send("a@example.com", "s", "plain", "<p>rich</p>");
        c.send("a@example.com", "s", "plain-only");
        assertThat(bodies.get(0)).contains("\"html\":\"<p>rich</p>\"").contains("\"text\":\"plain\"");
        assertThat(bodies.get(1)).doesNotContain("\"html\"");
    }

    @Test
    void retriesServerErrorsReusingTheSameIdempotencyKey() throws Exception {
        client(serve(503, 502, 202), 2).send("a@example.com", "s", "t");
        assertThat(calls.get()).isEqualTo(3);
        String key = bodies.get(0).replaceAll(".*\"idempotencyKey\":\"([^\"]+)\".*", "$1");
        assertThat(bodies).allSatisfy(b -> assertThat(b).contains(key));
    }

    @Test
    void givesUpAfterRetriesAreExhausted() throws Exception {
        SelfHostedEmailClient c = client(serve(503), 2);
        assertThatThrownBy(() -> c.send("a@example.com", "s", "t")).isInstanceOf(EmailDeliveryException.class);
        assertThat(calls.get()).isEqualTo(3);
    }

    @Test
    void doesNotRetryClientErrors() throws Exception {
        for (int status : new int[] {400, 401, 429}) {
            calls.set(0);
            if (server != null) {
                server.stop(0);
            }
            SelfHostedEmailClient c = client(serve(status), 2);
            assertThatThrownBy(() -> c.send("a@example.com", "s", "t"))
                    .isInstanceOf(EmailDeliveryException.class).hasMessageContaining("HTTP " + status);
            assertThat(calls.get()).as("status %d", status).isEqualTo(1);
        }
    }

    @Test
    void unreachableServiceFailsWithDeliveryException() {
        // nothing listens on port 1
        SelfHostedEmailClient c = client("http://127.0.0.1:1", 1);
        assertThatThrownBy(() -> c.send("a@example.com", "s", "t")).isInstanceOf(EmailDeliveryException.class);
    }
}
