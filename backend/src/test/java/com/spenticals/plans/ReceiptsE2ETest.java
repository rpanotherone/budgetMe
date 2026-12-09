package com.spenticals.plans;

import static com.spenticals.plans.PlansApi.data;
import static org.assertj.core.api.Assertions.assertThat;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;

class ReceiptsE2ETest {

    private static final byte[] JPEG = {(byte) 0xff, (byte) 0xd8, (byte) 0xff, (byte) 0xe0, 1, 2, 3, 4};

    private static PlansApi api;

    @BeforeAll
    static void start() throws Exception {
        api = PlansApi.start("--spenticals.recurring.job-enabled=false");
    }

    @AfterAll
    static void stop() throws Exception {
        if (api != null) {
            api.close();
        }
    }

    private static HttpResponse<byte[]> send(String method, String path, byte[] body, PlansApi.Person who)
            throws Exception {
        var request = HttpRequest.newBuilder(URI.create(api.base() + path))
                .header("Authorization", "Bearer " + who.token())
                .method(method, body == null ? HttpRequest.BodyPublishers.noBody()
                        : HttpRequest.BodyPublishers.ofByteArray(body));
        if (body != null) {
            request.header("Content-Type", "image/jpeg");
        }
        return HttpClient.newHttpClient().send(request.build(), HttpResponse.BodyHandlers.ofByteArray());
    }

    @Test
    void anUploadedProfileBringsItsPhotos() throws Exception {
        var user = api.newPerson("rcpt-up");
        String phoneId = UUID.randomUUID().toString();
        var upload = Map.of("categories", java.util.List.of(), "categorySettings", java.util.List.of(),
                "plans", java.util.List.of(), "transactions", java.util.List.of(Map.of("id", phoneId,
                        "type", "EXPENSE", "amount", "50", "txnDate", "2026-11-10",
                        "categoryId", PlansApi.systemId("expense.dining"))));
        assertThat(api.post("/users/me/import", upload, user).statusCode()).isEqualTo(200);

        String path = "/users/me/import/receipts/" + phoneId;
        assertThat(send("PUT", path, JPEG, user).statusCode()).isEqualTo(200);
        assertThat(send("PUT", path, JPEG, api.newPerson("rcpt-other")).statusCode()).isEqualTo(404);
        assertThat(api.scalar("select count(*) from receipt where created_by = '" + user.id() + "'")).isEqualTo(1L);
    }

    @Test
    void aPhotoFollowsItsTransaction() throws Exception {
        var owner = api.newPerson("rcpt-a");
        var editor = api.newPerson("rcpt-b");
        var stranger = api.newPerson("rcpt-c");
        var group = api.createGroup(owner, "Flat", "FAMILY");
        api.addMember(owner, group, editor, "EDITOR");
        String txns = "/groups/" + group.path("id").asText() + "/transactions";
        var created = api.post(txns, Map.of("type", "EXPENSE", "amount", "120", "txnDate", "2026-11-10",
                "categoryId", PlansApi.systemId("expense.dining")), owner);
        assertThat(created.statusCode()).isEqualTo(201);
        String txn = data(created).path("id").asText();
        String path = txns + "/" + txn + "/receipt";

        assertThat(send("GET", path, null, owner).statusCode()).isEqualTo(404);
        assertThat(send("PUT", path, "not a photo".getBytes(), owner).statusCode()).isEqualTo(400);
        assertThat(send("PUT", path, new byte[2 * 1024 * 1024 + 1], owner).statusCode()).isEqualTo(400);
        assertThat(send("PUT", path, JPEG, editor).statusCode()).isEqualTo(403);
        assertThat(send("PUT", path, JPEG, stranger).statusCode()).isEqualTo(404);
        assertThat(send("PUT", path, JPEG, owner).statusCode()).isEqualTo(200);

        var got = send("GET", path, null, editor);
        assertThat(got.statusCode()).isEqualTo(200);
        assertThat(got.headers().firstValue("content-type")).hasValue("image/jpeg");
        assertThat(got.body()).isEqualTo(JPEG);

        // deleting the entry removes the photo
        assertThat(api.delete(txns + "/" + txn, owner).statusCode()).isEqualTo(200);
        assertThat(send("GET", path, null, owner).statusCode()).isEqualTo(404);
        assertThat(api.scalar("select count(*) from receipt where transaction_id = '" + UUID.fromString(txn) + "'"))
                .isEqualTo(0L);
    }
}
