package com.spenticals.db;

import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.SQLException;
import java.sql.Statement;
import java.util.concurrent.atomic.AtomicInteger;

/**
 * Creates/drops throw-away Postgres databases named spenticals_tester_*. Never touches any other database:
 * the admin connection targets the built-in "postgres" maintenance DB. Override with
 * SPENTICALS_TEST_PG_URL / _USER / _PASSWORD (URL = server URL incl. maintenance db).
 */
public final class ScratchDb implements AutoCloseable {

    private static final String ADMIN_URL = env("SPENTICALS_TEST_PG_URL", "jdbc:postgresql://localhost:5432/postgres");
    private static final String USER = env("SPENTICALS_TEST_PG_USER", "postgres");
    private static final String PASSWORD = env("SPENTICALS_TEST_PG_PASSWORD", "root");
    private static final AtomicInteger SEQ = new AtomicInteger();

    public final String name;

    private ScratchDb(String name) {
        this.name = name;
    }

    private static String env(String k, String d) {
        String v = System.getenv(k);
        return v == null || v.isBlank() ? d : v;
    }

    public static boolean available() {
        try (Connection c = DriverManager.getConnection(ADMIN_URL, USER, PASSWORD)) {
            return c.isValid(2);
        } catch (SQLException e) {
            // CI guard: set env SPENTICALS_TEST_REQUIRE_PG=true (or -Dspenticals.test.requirePg=true) to FAIL instead of
            // silently skipping DB tests.
            if ("true".equalsIgnoreCase(env("SPENTICALS_TEST_REQUIRE_PG", System.getProperty("spenticals.test.requirePg", "false")))) {
                throw new IllegalStateException(
                        "SPENTICALS_TEST_REQUIRE_PG=true but Postgres is unreachable at " + ADMIN_URL, e);
            }
            return false;
        }
    }

    public static ScratchDb create() throws SQLException {
        // Random suffix: a leftover DB from a killed JVM plus PID reuse can no longer collide; drop-if-exists as a belt.
        String name = "spenticals_tester_" + ProcessHandle.current().pid() + "_" + SEQ.incrementAndGet() + "_"
                + Long.toString(System.nanoTime() & 0xffffffffL, 36);
        try (Connection c = DriverManager.getConnection(ADMIN_URL, USER, PASSWORD); Statement s = c.createStatement()) {
            s.execute("DROP DATABASE IF EXISTS " + name + " WITH (FORCE)"); // name is always spenticals_tester_*
            s.execute("CREATE DATABASE " + name);
        }
        return new ScratchDb(name);
    }

    public String url() {
        int i = ADMIN_URL.lastIndexOf('/');
        return ADMIN_URL.substring(0, i + 1) + name;
    }

    public String user() {
        return USER;
    }

    public String password() {
        return PASSWORD;
    }

    public Connection connect() throws SQLException {
        return DriverManager.getConnection(url(), USER, PASSWORD);
    }

    @Override
    public void close() throws SQLException {
        if (!name.startsWith("spenticals_tester_")) {
            throw new IllegalStateException("refusing to drop " + name);
        }
        try (Connection c = DriverManager.getConnection(ADMIN_URL, USER, PASSWORD); Statement s = c.createStatement()) {
            s.execute("DROP DATABASE IF EXISTS " + name + " WITH (FORCE)");
        }
    }
}
