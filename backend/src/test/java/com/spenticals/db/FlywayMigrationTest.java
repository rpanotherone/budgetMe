package com.spenticals.db;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.junit.jupiter.api.Assumptions.assumeTrue;

import java.sql.Connection;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;
import java.util.ArrayList;
import java.util.List;
import org.flywaydb.core.Flyway;
import org.flywaydb.core.api.FlywayException;
import org.flywaydb.core.api.MigrationState;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

/** Runs V1 against a scratch Postgres DB. Skipped when Postgres is unreachable. */
class FlywayMigrationTest {

    private static final List<String> TABLES = List.of("users", "groups", "group_members", "categories", "plans",
            "budget_allocations", "transactions", "investments", "loans", "notifications", "sync_log", "audit_log",
            "category_group_settings", "security_audit_event", "recurring_rule", "loan_payment", "spending_rule",
            "expense_split", "expense_split_share", "settlement", "receipt",
            "device_token", "notification_preference", "notification_dispatch", "client_request");

    private ScratchDb db;

    @BeforeEach
    void setUp() throws SQLException {
        assumeTrue(ScratchDb.available(), "No reachable Postgres - skipping");
        db = ScratchDb.create();
    }

    @AfterEach
    void tearDown() throws SQLException {
        if (db != null) {
            db.close();
        }
    }

    private Flyway flyway(boolean baseline) {
        var c = Flyway.configure().dataSource(db.url(), db.user(), db.password()).locations("classpath:db/migration");
        if (baseline) {
            c.baselineOnMigrate(true).baselineVersion("1");
        }
        return c.load();
    }

    private List<String> col(String sql) throws SQLException {
        List<String> out = new ArrayList<>();
        try (Connection c = db.connect(); Statement s = c.createStatement(); ResultSet rs = s.executeQuery(sql)) {
            while (rs.next()) {
                out.add(rs.getString(1));
            }
        }
        return out;
    }

    private void exec(String sql) throws SQLException {
        try (Connection c = db.connect(); Statement s = c.createStatement()) {
            s.execute(sql);
        }
    }

    private void expectFail(String sql, String... fragments) {
        assertThatThrownBy(() -> exec(sql)).isInstanceOf(SQLException.class).satisfies(e -> {
            for (String f : fragments) {
                assertThat(e.getMessage()).contains(f);
            }
        });
    }

    @Test
    void appliesCleanlyAndRecordsHistory() throws SQLException {
        var result = flyway(false).migrate();
        assertThat(result.success).isTrue();
        assertThat(result.migrationsExecuted).isEqualTo(14);
        assertThat(col("select version || '|' || success from flyway_schema_history where version is not null order by installed_rank"))
                .containsExactly("1|true", "2|true", "3|true", "4|true", "5|true", "6|true", "7|true", "8|true", "9|true", "10|true", "11|true", "12|true", "13|true", "14|true");
        assertThat(flyway(false).info().current().getState()).isEqualTo(MigrationState.SUCCESS);
    }

    @Test
    void createsAllTablesAndEnumTypes() throws SQLException {
        flyway(false).migrate();
        assertThat(col("select tablename from pg_tables where schemaname='public' "
                + "and tablename <> 'flyway_schema_history'")).containsExactlyInAnyOrderElementsOf(TABLES);
        assertThat(col("select typname from pg_type where typtype='e'")).hasSize(13).contains("user_status",
                "txn_type", "sync_operation", "notification_channel");
        assertThat(col("select count(*) from information_schema.columns where column_name='id' and "
                + "data_type='uuid' and column_default like '%gen_random_uuid()%' and table_schema='public'"))
                .containsExactly("14");
    }

    @Test
    void uniqueConstraintsEnforced() throws SQLException {
        flyway(false).migrate();
        exec("insert into users(email,password_hash,phone) values('a@x.com','h','111')");
        expectFail("insert into users(email,password_hash) values('a@x.com','h')", "uq_users_email");
        expectFail("insert into users(email,password_hash,phone) values('b@x.com','h','111')", "uq_users_phone");
        exec("insert into users(email,password_hash) values('c@x.com','h')");
        exec("insert into users(email,password_hash) values('d@x.com','h')");
        assertThat(col("select count(*) from users where phone is null")).containsExactly("2");

        exec("insert into groups(name,type,invite_code) values('g','FAMILY','INV1')");
        expectFail("insert into groups(name,type,invite_code) values('g2','FAMILY','INV1')", "uq_groups_invite_code");

        exec("insert into group_members(group_id,user_id,role) select g.id,u.id,'ADMIN' from groups g, users u "
                + "where u.email='a@x.com'");
        expectFail("insert into group_members(group_id,user_id,role) select g.id,u.id,'VIEWER' from groups g, "
                + "users u where u.email='a@x.com'", "uq_group_members_group_user");
    }

    @Test
    void foreignKeysEnforced() throws SQLException {
        flyway(false).migrate();
        String ghost = "'00000000-0000-0000-0000-000000000001'";
        expectFail("insert into groups(name,type,invite_code,owner_id) values('g','FAMILY','I'," + ghost + ")",
                "foreign key");
        expectFail("insert into categories(name,parent_id) values('c'," + ghost + ")", "foreign key");
        expectFail("insert into transactions(plan_id,group_id,amount,type,txn_date) values(" + ghost + "," + ghost
                + ",1,'INCOME',now())", "foreign key");
        expectFail("insert into audit_log(actor_id,action,entity_type,entity_id) values(" + ghost + ",'a','b',"
                + ghost + ")", "foreign key");
    }

    @Test
    void enumRejectsInvalidValues() throws SQLException {
        flyway(false).migrate();
        expectFail("insert into groups(name,type,invite_code) values('g','NOPE','I')",
                "invalid input value for enum");
        expectFail("insert into users(email,password_hash,status) values('e@x.com','h','WEIRD')",
                "invalid input value for enum");
    }

    @Test
    void emailUniqueIgnoringCase() throws SQLException {
        flyway(false).migrate();
        exec("insert into users(email,password_hash) values('Case@x.com','h')");
        expectFail("insert into users(email,password_hash) values('case@X.COM','h')", "uq_users_email_lower");
    }

    @Test
    void migrateIsIdempotent() throws SQLException {
        flyway(false).migrate();
        var second = flyway(false).migrate();
        assertThat(second.migrationsExecuted).isZero();
        assertThat(col("select count(*) from flyway_schema_history")).containsExactly("14");
    }

    @Test
    void baselineOnMigrateAdoptsHandBuiltSchema() throws Exception {
        // a hand-built database that equals V1 (here: V1 run by hand) plus an existing user
        exec(new String(getClass().getResourceAsStream("/db/migration/V1__baseline_schema.sql").readAllBytes(),
                java.nio.charset.StandardCharsets.UTF_8));
        exec("insert into users(email,password_hash) values('legacy@x.com','h')");
        var result = flyway(true).migrate();
        assertThat(result.success).isTrue();
        assertThat(result.migrationsExecuted).isEqualTo(13); // V1 baselined, V2 to V14 run
        assertThat(col("select version from flyway_schema_history order by installed_rank")).containsExactly("1", "2", "3", "4", "5", "6", "7", "8", "9", "10", "11", "12", "13", "14");
        assertThat(col("select type from flyway_schema_history order by installed_rank")).containsExactly("BASELINE", "SQL", "SQL", "SQL", "SQL", "SQL", "SQL", "SQL", "SQL", "SQL", "SQL", "SQL", "SQL", "SQL");
        assertThat(col("select count(*) from groups where type='PERSONAL'")).containsExactly("1"); // V3 backfill ran
    }

    @Test
    void withoutBaselineNonEmptySchemaIsRefused() throws SQLException {
        exec("create table users(id uuid primary key, email text)");
        assertThatThrownBy(() -> flyway(false).migrate()).isInstanceOf(FlywayException.class)
                .hasMessageContaining("non-empty schema");
        assertThat(col("select tablename from pg_tables where tablename='groups'")).isEmpty();
    }
}
