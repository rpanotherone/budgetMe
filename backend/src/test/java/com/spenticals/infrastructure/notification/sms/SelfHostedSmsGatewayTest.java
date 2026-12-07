package com.spenticals.infrastructure.notification.sms;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.sun.net.httpserver.HttpServer;
import java.net.InetSocketAddress;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.concurrent.atomic.AtomicReference;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;

class SelfHostedSmsGatewayTest {

    private HttpServer server;
    private final AtomicInteger calls = new AtomicInteger();
    private final AtomicReference<String> body = new AtomicReference<>();
    private final AtomicReference<String> auth = new AtomicReference<>();

    private SelfHostedSmsGateway start(int status) throws Exception {
        server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        server.createContext("/v1/sms", ex -> {
            calls.incrementAndGet();
            body.set(new String(ex.getRequestBody().readAllBytes()));
            auth.set(ex.getRequestHeaders().getFirst("Authorization"));
            ex.sendResponseHeaders(status, -1);
            ex.close();
        });
        server.start();
        return new SelfHostedSmsGateway("http://127.0.0.1:" + server.getAddress().getPort() + "/", "k3y", 500, 2000);
    }

    @AfterEach void stop() { if (server != null) server.stop(0); }

    @Test
    void postsNumberAndTextWithBearerKey() throws Exception {
        start(200).send("+916394653716", "code 123456");
        assertThat(auth.get()).isEqualTo("Bearer k3y");
        assertThat(body.get()).contains("\"to\":\"+916394653716\"").contains("code 123456");
    }

    @Test
    void allSendersExhaustedBecomesSmsDeliveryExceptionAndIsNotRetried() throws Exception {
        SelfHostedSmsGateway g = start(503);
        assertThatThrownBy(() -> g.send("+916394653716", "x")).isInstanceOf(SmsDeliveryException.class).hasMessageContaining("503");
        assertThat(calls.get()).as("no retry: a retry could text the code twice").isEqualTo(1);
    }

    @Test
    void unreachableServiceBecomesSmsDeliveryException() {
        SelfHostedSmsGateway g = new SelfHostedSmsGateway("http://127.0.0.1:1", "k", 300, 300);
        assertThatThrownBy(() -> g.send("+916394653716", "x")).isInstanceOf(SmsDeliveryException.class);
    }
}
