package com.spenticals.auth.e2e;

import static com.spenticals.auth.e2e.AuthApiHarness.PASSWORD;
import static com.spenticals.auth.e2e.AuthApiHarness.data;
import static com.spenticals.auth.e2e.AuthApiHarness.json;
import static com.spenticals.auth.e2e.AuthApiHarness.uniqueEmail;
import static org.assertj.core.api.Assertions.assertThat;

import com.fasterxml.jackson.databind.JsonNode;
import java.net.http.HttpResponse;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.concurrent.Callable;
import java.util.concurrent.ThreadLocalRandom;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

/** INT-010 / INT-011 (one phone rule, duplicate phone = 409) and BE-070 (login timing parity). IDs PH-API-xx. */
class PhoneE2ETest {

    private static final String CONFLICT = "A user with this phone number already exists";
    private static AuthApiHarness api;

    @BeforeAll
    static void init() throws Exception {
        api = AuthApiHarness.memory();
    }

    @AfterAll
    static void done() throws Exception {
        if (api != null) {
            api.close();
        }
    }

    /** A fresh valid 10-digit Indian mobile number (starts 6-9), as digits only. */
    private static String mobile() {
        return (6 + ThreadLocalRandom.current().nextInt(4)) + String.format("%09d", ThreadLocalRandom.current().nextLong(1_000_000_000L));
    }

    private static String digits(int n) {
        StringBuilder sb = new StringBuilder();
        for (int i = 0; i < n; i++) {
            sb.append(ThreadLocalRandom.current().nextInt(i == 0 ? 1 : 0, 10));
        }
        return sb.toString();
    }

    private HttpResponse<String> register(String email, String phone) {
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("email", email);
        body.put("password", PASSWORD);
        body.put("fullName", "Phone Tester");
        if (phone != null) {
            body.put("phone", phone);
        }
        return api.post("/auth/register", body);
    }

    private String storedPhone(String email) throws Exception {
        try (Connection c = api.db.connect();
                PreparedStatement ps = c.prepareStatement("select phone from users where lower(email)=lower(?)")) {
            ps.setString(1, email);
            try (ResultSet rs = ps.executeQuery()) {
                rs.next();
                return rs.getString(1);
            }
        }
    }

    private void sql(String statement, String... params) throws Exception {
        try (Connection c = api.db.connect(); PreparedStatement ps = c.prepareStatement(statement)) {
            for (int i = 0; i < params.length; i++) {
                ps.setString(i + 1, params[i]);
            }
            ps.executeUpdate();
        }
    }

    @Test
    @DisplayName("PH-API-01 one number, many spellings: the first registers (canonical +91... stored), every other spelling is 409")
    void spellingsOfOneNumberConflict() throws Exception {
        String m = mobile();
        String first = uniqueEmail("ph01");
        HttpResponse<String> r = register(first, m.substring(0, 5) + " " + m.substring(5));
        assertThat(r.statusCode()).as(r.body()).isEqualTo(201);
        assertThat(storedPhone(first)).isEqualTo("+91" + m);

        List<String> spellings = List.of(m, "+91" + m, "+91 " + m.substring(0, 5) + "-" + m.substring(5),
                "(" + m.substring(0, 5) + ") " + m.substring(5), m.substring(0, 5) + "." + m.substring(5),
                "+91 (" + m.substring(0, 3) + ")" + m.substring(3, 6) + "-" + m.substring(6));
        for (String s : spellings) {
            HttpResponse<String> dup = register(uniqueEmail("ph01d"), s);
            assertThat(dup.statusCode()).as("spelling '" + s + "' -> " + dup.body()).isEqualTo(409);
            assertThat(json(dup).path("message").asText()).isEqualTo(CONFLICT);
        }
        // /users/me shows the canonical form
        String access = api.loginOk(first, PASSWORD).path("accessToken").asText();
        assertThat(data(api.me(access)).path("phone").asText()).isEqualTo("+91" + m);
    }

    @Test
    @DisplayName("PH-API-13 (BE-046) validity is decided after normalisation: separators beyond 20 raw characters are fine, raw cap is 64")
    void longSpellingsAreNormalisedNotSizeRejected() throws Exception {
        String m = mobile();
        String spaced = "  +91 (" + m.substring(0, 3) + ") " + m.substring(3, 6) + "-" + m.substring(6) + " ";
        assertThat(spaced.length()).isGreaterThan(20);
        String email = uniqueEmail("ph13");
        assertThat(register(email, spaced).statusCode()).as("first spelling").isEqualTo(201);
        assertThat(storedPhone(email)).isEqualTo("+91" + m);
        for (String s : List.of("+91 - " + m.substring(0, 5) + " - " + m.substring(5) + "     ", m, "+91" + m)) {
            assertThat(register(uniqueEmail("ph13d"), s).statusCode()).as("'" + s + "'").isEqualTo(409);
        }
        // boundary of the raw cap: 64 characters accepted (valid number padded with spaces), 65 -> 400
        String core = "+91" + mobile();
        String p64 = core + " ".repeat(64 - core.length());
        String p65 = core + " ".repeat(65 - core.length());
        assertThat(p64.length()).isEqualTo(64);
        // trailing spaces: the DTO sees 64 characters
        assertThat(register(uniqueEmail("ph13e"), p64).statusCode()).as("64 raw characters").isEqualTo(201);
        assertThat(register(uniqueEmail("ph13f"), p65).statusCode()).as("65 raw characters").isEqualTo(400);
        // '+' and 20 digits is too long for E.164 (400), '+' and 15 digits is the maximum
        HttpResponse<String> tooLong = register(uniqueEmail("ph13g"), "+" + digits(20));
        assertThat(tooLong.statusCode()).isEqualTo(400);
        assertThat(register(uniqueEmail("ph13h"), "+" + digits(15)).statusCode()).isEqualTo(201);
        // profile update accepts separators too
        String access = api.loginOk(email, PASSWORD).path("accessToken").asText();
        String fresh = digits(12);
        HttpResponse<String> upd = put(access, "  +" + fresh.substring(0, 2) + " (" + fresh.substring(2, 5) + ") " + fresh.substring(5, 8) + "-" + fresh.substring(8) + " ");
        assertThat(upd.statusCode()).as(upd.body()).isEqualTo(200);
        assertThat(data(upd).path("phone").asText()).isEqualTo("+" + fresh);
        assertThat(put(access, " ".repeat(30) + "+" + digits(11) + " ".repeat(40)).statusCode()).as("over 64 raw chars on PUT").isEqualTo(400);
    }

    @Test
    @DisplayName("PH-API-14 (BE-046) OTP destination raw cap is 254: 254 characters pass validation, 255 are 400; login username is not capped")
    void destinationRawCap() {
        String local = "a".repeat(254 - "@example.com".length());
        String d254 = local + "@example.com";
        String d255 = "a" + d254;
        assertThat(d254.length()).isEqualTo(254);
        assertThat(api.post("/auth/otp/send", Map.of("destination", d254)).statusCode()).isEqualTo(200);
        assertThat(api.post("/auth/otp/send", Map.of("destination", d255)).statusCode()).isEqualTo(400);
        assertThat(api.post("/auth/password/forgot", Map.of("destination", d255)).statusCode()).isEqualTo(400);
        assertThat(api.post("/auth/password/forgot", Map.of("destination", d254)).statusCode()).isEqualTo(200);
        assertThat(api.post("/auth/otp/verify", Map.of("destination", d255, "otp", "123456")).statusCode()).isEqualTo(400);
        // the login username is deliberately NOT capped: a long unknown name is a plain generic 401
        assertThat(api.login("a".repeat(1000) + "@example.com", PASSWORD).statusCode()).isEqualTo(401);
    }

    @Test
    @DisplayName("PH-API-02 boundaries: E.164 needs 8..15 digits after '+'; bare numbers must be 10 digits starting 6-9")
    void lengthBoundaries() {
        for (int n : new int[] {7, 16, 20}) {
            HttpResponse<String> r = register(uniqueEmail("ph02"), "+" + digits(n));
            assertThat(r.statusCode()).as(n + " digits -> " + r.body()).isEqualTo(400);
            assertThat(json(r).path("message").asText()).startsWith("phone ");
        }
        for (int n : new int[] {8, 9, 12, 15}) {
            HttpResponse<String> r = register(uniqueEmail("ph02"), "+" + digits(n));
            assertThat(r.statusCode()).as(n + " digits -> " + r.body()).isEqualTo(201);
        }
        // bare numbers
        for (String bad : List.of("98765432", "987654321", "98765432101", "5123456789", "0123456789", "1234567890")) {
            assertThat(register(uniqueEmail("ph02b"), bad).statusCode()).as(bad).isEqualTo(400);
        }
        for (String lead : List.of("6", "7", "8", "9")) {
            assertThat(register(uniqueEmail("ph02g"), lead + digits(9)).statusCode()).as("lead " + lead).isEqualTo(201);
        }
    }

    @Test
    @DisplayName("PH-API-03 invalid characters: Unicode digits, letters, stray/double '+', empty '+' are 400 (message names the rule)")
    void invalidCharacters() {
        List<String> bad = List.of("٩٨٧٦٥٤٣٢١٠", // Arabic-Indic digits
                "９８７６５４３２１０", // full-width digits
                "98765abcde", "abcdefghij", "98+7654321", "++919876543210", "+", "+91", "9876543210+",
                "98765 43210 ext 5", "98765/43210", "98765\t43210");
        for (String p : bad) {
            HttpResponse<String> r = register(uniqueEmail("ph03"), p);
            assertThat(r.statusCode()).as("phone '" + p + "' -> " + r.body()).isEqualTo(400);
            assertThat(json(r).path("message").asText()).startsWith("phone ");
        }
        // no phone at all is fine, and so is a blank one
        assertThat(register(uniqueEmail("ph03n"), null).statusCode()).isEqualTo(201);
        assertThat(register(uniqueEmail("ph03b"), "   ").statusCode()).isEqualTo(201);
    }

    @Test
    @DisplayName("PH-API-04 login by phone works with every spelling of the registered number")
    void loginBySpellings() {
        String m = mobile();
        String email = uniqueEmail("ph04");
        assertThat(register(email, "+91 " + m).statusCode()).isEqualTo(201);
        for (String s : List.of(m, "+91" + m, " " + m.substring(0, 5) + " " + m.substring(5) + " ",
                "(" + m.substring(0, 5) + ")" + m.substring(5), "+91-" + m.substring(0, 5) + "-" + m.substring(5))) {
            HttpResponse<String> r = api.login(s, PASSWORD);
            assertThat(r.statusCode()).as("login as '" + s + "' -> " + r.body()).isEqualTo(200);
            assertThat(data(api.me(data(r).path("accessToken").asText())).path("email").asText()).isEqualTo(email);
        }
        assertThat(api.login(m, "Wrong-Pass-1").statusCode()).isEqualTo(401);
        // a different number never matches
        assertThat(api.login(mobile(), PASSWORD).statusCode()).isEqualTo(401);
    }

    @Test
    @DisplayName("PH-API-05 legacy rows (phone stored before the rule, written via SQL) can still log in by the exact typed string")
    void legacyStoredPhones() throws Exception {
        String m = mobile();
        String email = uniqueEmail("ph05");
        api.register(email);
        sql("update users set phone=? where lower(email)=lower(?)", m, email); // legacy: bare digits, no +91
        assertThat(api.login(m, PASSWORD).statusCode()).as("legacy exact typed string").isEqualTo(200);
        assertThat(api.login(m.substring(0, 5) + " " + m.substring(5), PASSWORD).statusCode())
                .as("legacy with a space typed").isEqualTo(200);
        assertThat(api.login("+91" + m, PASSWORD).statusCode()).as("canonical spelling does not find a legacy row")
                .isEqualTo(401);

        // a legacy value that is not even a valid phone any more
        String weird = "12345" + digits(3);
        String email2 = uniqueEmail("ph05b");
        api.register(email2);
        sql("update users set phone=? where lower(email)=lower(?)", weird, email2);
        assertThat(api.login(weird, PASSWORD).statusCode()).isEqualTo(200);

        // legacy spaced storage ("98765 43210") is found by the typed string with the space removed
        String m3 = mobile();
        String email3 = uniqueEmail("ph05c");
        api.register(email3);
        sql("update users set phone=? where lower(email)=lower(?)", m3.substring(0, 5) + m3.substring(5), email3);
        assertThat(api.login(m3.substring(0, 5) + " " + m3.substring(5), PASSWORD).statusCode()).isEqualTo(200);
    }

    @Test
    @DisplayName("PH-API-06 concurrent duplicate registers: 10 parallel with one phone -> exactly one 201, nine 409; same for one e-mail")
    void concurrentDuplicateRegisters() throws Exception {
        String m = mobile();
        String[] spell = {m, "+91" + m, "+91 " + m, m.substring(0, 5) + " " + m.substring(5), "(" + m.substring(0, 5) + ")" + m.substring(5)};
        List<Callable<Integer>> tasks = new ArrayList<>();
        for (int i = 0; i < 10; i++) {
            final int n = i;
            tasks.add(() -> register(uniqueEmail("ph06"), spell[n % spell.length]).statusCode());
        }
        List<Integer> codes = Race.run(tasks);
        assertThat(codes.stream().filter(c -> c == 201).count()).as(codes.toString()).isEqualTo(1);
        assertThat(codes.stream().filter(c -> c == 409).count()).as(codes.toString()).isEqualTo(9);

        String email = uniqueEmail("ph06e");
        List<Callable<Integer>> sameEmail = new ArrayList<>();
        for (int i = 0; i < 10; i++) {
            sameEmail.add(() -> register(email, null).statusCode());
        }
        List<Integer> c2 = Race.run(sameEmail);
        assertThat(c2.stream().filter(c -> c == 201).count()).as(c2.toString()).isEqualTo(1);
        assertThat(c2.stream().filter(c -> c == 409).count()).as(c2.toString()).isEqualTo(9);
        assertThat(c2.stream().filter(c -> c >= 500).count()).isZero();
    }

    @Test
    @DisplayName("PH-API-07 PUT /users/me: other user's number (any spelling) -> 409; own number in another spelling -> 200; blank clears; invalid -> 400")
    void profilePhoneUpdate() throws Exception {
        String mine = mobile();
        String theirs = mobile();
        String emailA = uniqueEmail("ph07a");
        String emailB = uniqueEmail("ph07b");
        assertThat(register(emailA, mine).statusCode()).isEqualTo(201);
        assertThat(register(emailB, theirs).statusCode()).isEqualTo(201);
        String access = api.loginOk(emailA, PASSWORD).path("accessToken").asText();

        assertThat(put(access, theirs).statusCode()).isEqualTo(409);
        assertThat(put(access, "+91 " + theirs.substring(0, 5) + "-" + theirs.substring(5)).statusCode()).isEqualTo(409);
        HttpResponse<String> same = put(access, "+91-" + mine.substring(0, 5) + " " + mine.substring(5));
        assertThat(same.statusCode()).as("own number, other spelling: " + same.body()).isEqualTo(200);
        assertThat(data(same).path("phone").asText()).isEqualTo("+91" + mine);
        assertThat(put(access, "12ab").statusCode()).isEqualTo(400);
        assertThat(put(access, "+" + digits(7)).statusCode()).isEqualTo(400);

        String fresh = "+" + digits(12);
        HttpResponse<String> changed = put(access, fresh);
        assertThat(changed.statusCode()).isEqualTo(200);
        assertThat(storedPhone(emailA)).isEqualTo(fresh);
        assertThat(register(uniqueEmail("ph07c"), mine).statusCode()).as("old number is free again").isEqualTo(201);

        HttpResponse<String> cleared = put(access, "");
        assertThat(cleared.statusCode()).isEqualTo(200);
        assertThat(storedPhone(emailA)).isNull();
    }

    private HttpResponse<String> put(String access, String phone) throws Exception {
        return api.raw("PUT", "/users/me", "application/json",
                AuthApiHarness.JSON.writeValueAsString(Map.of("phone", phone)), access);
    }

    @Test
    @DisplayName("PH-API-08 OTP/forgot by any spelling reach the same account; reset by phone spelling revokes sessions")
    void otpAndForgotBySpelling() {
        String m = mobile();
        String email = uniqueEmail("ph08");
        JsonNode reg = api.register(email, m, PASSWORD);
        String otp = api.sendOtp("+91 " + m);
        HttpResponse<String> v = api.post("/auth/otp/verify", Map.of("destination", m.substring(0, 5) + " " + m.substring(5), "otp", otp));
        assertThat(v.statusCode()).isEqualTo(200);
        assertThat(data(api.me(data(v).path("tokens").path("accessToken").asText())).path("email").asText()).isEqualTo(email);

        String token = api.forgotToken("(" + m.substring(0, 5) + ")" + m.substring(5));
        assertThat(token).as("forgot by a phone spelling finds the account").isNotBlank();
        assertThat(api.post("/auth/password/reset", Map.of("resetToken", token, "newPassword", "PhoneReset789!")).statusCode())
                .isEqualTo(200);
        assertThat(api.login("+91" + m, "PhoneReset789!").statusCode()).isEqualTo(200);
        assertThat(api.refresh(reg.path("refreshToken").asText()).statusCode()).isEqualTo(401);
    }

    @Test
    @DisplayName("PH-API-09 registering with a phone that equals another user's e-mail-like or invalid text never creates a user")
    void rejectedRegisterCreatesNothing() {
        String email = uniqueEmail("ph09");
        assertThat(register(email, "not-a-phone").statusCode()).isEqualTo(400);
        assertThat(api.login(email, PASSWORD).statusCode()).isEqualTo(401);
        assertThat(register(email, null).statusCode()).as("the e-mail is still free").isEqualTo(201);
    }

    @Test
    @DisplayName("PH-API-10 BE-070 timing parity (FYI numbers): unknown / wrong password / inactive / unknown phone all pay one BCrypt compare")
    void loginTimingParity() throws Exception {
        String known = uniqueEmail("ph10k");
        api.register(known);
        String inactive = uniqueEmail("ph10i");
        api.register(inactive);
        api.setStatus(inactive, "INACTIVE");
        int n = 40;
        for (int i = 0; i < 5; i++) { // warm up JIT / BCrypt
            api.login(known, "Wrong-" + i);
        }
        Map<String, long[]> samples = new LinkedHashMap<>();
        samples.put("known user, wrong password", new long[n]);
        samples.put("unknown e-mail", new long[n]);
        samples.put("inactive user, right password", new long[n]);
        samples.put("unknown phone", new long[n]);
        for (int i = 0; i < n; i++) {
            long t0 = System.nanoTime();
            api.login(known, "Wrong-" + i);
            samples.get("known user, wrong password")[i] = System.nanoTime() - t0;
            t0 = System.nanoTime();
            api.login(uniqueEmail("ghost"), "Wrong-" + i);
            samples.get("unknown e-mail")[i] = System.nanoTime() - t0;
            t0 = System.nanoTime();
            api.login(inactive, PASSWORD);
            samples.get("inactive user, right password")[i] = System.nanoTime() - t0;
            t0 = System.nanoTime();
            api.login(mobile(), "Wrong-" + i);
            samples.get("unknown phone")[i] = System.nanoTime() - t0;
        }
        double reference = median(samples.get("known user, wrong password"));
        StringBuilder report = new StringBuilder("[BE-070 timing, ms, n=" + n + "] ");
        for (Map.Entry<String, long[]> e : samples.entrySet()) {
            double med = median(e.getValue());
            double mean = Arrays.stream(e.getValue()).average().orElse(0) / 1e6;
            report.append(String.format("%s: median %.1f mean %.1f | ", e.getKey(), med / 1e6, mean));
            // no BCrypt compare would be ~1-5 ms against ~50+ ms; allow a wide statistical band
            assertThat(med).as(e.getKey() + " must cost about as much as a real password check").isGreaterThan(reference * 0.6)
                    .isLessThan(reference * 1.6);
        }
        System.out.println(report);
    }

    private static double median(long[] v) {
        long[] c = v.clone();
        Arrays.sort(c);
        return c[c.length / 2];
    }
}
