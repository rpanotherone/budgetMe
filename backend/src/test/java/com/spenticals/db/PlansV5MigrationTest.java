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
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

/** V5 applied on top of V1-V4 WITH data (including legacy duplicates), and the database safety nets of the module. */
class PlansV5MigrationTest {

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

    private Flyway flyway(String target) {
        return Flyway.configure().dataSource(db.url(), db.user(), db.password())
                .locations("classpath:db/migration").target(target).load();
    }

    private void exec(String sql) throws SQLException {
        try (Connection c = db.connect(); Statement s = c.createStatement()) {
            s.execute(sql);
        }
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

    private void expectFail(String sql, String fragment) {
        assertThatThrownBy(() -> exec(sql)).isInstanceOf(SQLException.class).hasMessageContaining(fragment);
    }

    private static final String P1 = "00000000-0000-0000-0000-0000000000b1";
    private static final String P2 = "00000000-0000-0000-0000-0000000000b2"; // duplicate month of P1 (legacy)
    private static final String P3 = "00000000-0000-0000-0000-0000000000b3"; // another month
    private static final String CAT = "00000000-0000-0000-0000-0000000000a1";

    /** Data as it can exist at V4: a group, plans (two for the same month), allocations (two for one category). */
    private void seedV4() throws SQLException {
        exec("insert into users(email,password_hash,full_name) values ('u1@x.com','h','One')");
        exec("insert into groups(name,type,invite_code,owner_id) select 'Family','FAMILY','FAMCODE1',id from users");
        exec("insert into categories(id,group_id,name,type) select '" + CAT + "', g.id, 'Legacy cat', 'EXPENSE' from groups g where g.invite_code='FAMCODE1'");
        for (String[] p : new String[][] {{P1, "2026-11-01", "2026-11-30"}, {P2, "2026-11-01", "2026-11-30"}, {P3, "2026-12-01", "2026-12-31"}}) {
            exec("insert into plans(id,group_id,name,currency,period_type,start_date,end_date) select '" + p[0]
                    + "', g.id, 'Plan " + p[1] + "', 'INR', 'MONTHLY', '" + p[1] + "', '" + p[2] + "' from groups g where g.invite_code='FAMCODE1'");
        }
        exec("insert into budget_allocations(plan_id,category_id,period_start,period_end,allocated_amount,alert_threshold_pct) values "
                + "('" + P3 + "', '" + CAT + "', '2026-12-01', '2026-12-31', 100, 90), "
                + "('" + P3 + "', '" + CAT + "', '2026-12-01', '2026-12-31', 50, 75), "
                + "('" + P1 + "', '" + CAT + "', '2026-11-01', '2026-11-30', 70, NULL)");
        exec("insert into transactions(plan_id,category_id,amount,type,txn_date) values ('" + P1 + "', '" + CAT + "', 5, 'EXPENSE', '2026-11-02')");
    }

    @Test
    void v5AppliesOnTopOfV1ToV4WithExistingDataRepairsDuplicatesAndKeepsTheRest() throws SQLException {
        assertThat(flyway("4").migrate().migrationsExecuted).isEqualTo(4);
        seedV4();

        var result = flyway("5").migrate();
        assertThat(result.success).isTrue();
        assertThat(result.migrationsExecuted).isEqualTo(1);
        assertThat(col("select version from flyway_schema_history where version is not null order by installed_rank"))
                .containsExactly("1", "2", "3", "4", "5");

        // new columns: total defaults to 0, nothing archived except the legacy duplicate month (the higher id)
        assertThat(col("select total_amount::text from plans order by id")).containsExactly("0.00", "0.00", "0.00");
        assertThat(col("select id::text from plans where archived_at is not null")).containsExactly(P2);
        assertThat(col("select count(*) from plans")).containsExactly("3");
        // duplicate allocations of one plan and category are merged (amounts added up), others untouched
        assertThat(col("select count(*) from budget_allocations")).containsExactly("2");
        assertThat(col("select allocated_amount::text from budget_allocations where plan_id = '" + P3 + "'")).containsExactly("150.00");
        assertThat(col("select allocated_amount::text from budget_allocations where plan_id = '" + P1 + "'")).containsExactly("70.00");
        assertThat(col("select count(*) from transactions")).containsExactly("1");
    }

    @Test
    void v5AppliesOnAnEmptyV4Database() throws SQLException {
        assertThat(flyway("5").migrate().migrationsExecuted).isEqualTo(5);
        assertThat(col("select count(*) from plans")).containsExactly("0");
        assertThat(col("select column_name from information_schema.columns where table_name = 'plans' and column_name in ('total_amount','archived_at') order by 1"))
                .containsExactly("archived_at", "total_amount");
    }

    @Test
    void databaseConstraintsAreTheSafetyNetOfTheServiceRules() throws SQLException {
        flyway("4").migrate();
        seedV4();
        flyway("5").migrate();
        exec("insert into groups(id,name,type,invite_code,owner_id) select '00000000-0000-0000-0000-0000000000c1','G2','FAMILY','FAMCODE2',id from users");

        // one ACTIVE monthly plan per group and start date
        expectFail("insert into plans(group_id,name,currency,period_type,start_date,end_date) select id,'dup','INR','MONTHLY','2026-11-01','2026-11-30' from groups where invite_code='FAMCODE1'",
                "uq_plans_group_month_active");
        // ... but not across groups, for archived plans, or for other period types
        exec("insert into plans(group_id,name,currency,period_type,start_date,end_date) values ('00000000-0000-0000-0000-0000000000c1','other group','INR','MONTHLY','2026-11-01','2026-11-30')");
        exec("insert into plans(group_id,name,currency,period_type,start_date,end_date,archived_at) select id,'archived','INR','MONTHLY','2026-11-01','2026-11-30',now() from groups where invite_code='FAMCODE1'");
        exec("insert into plans(group_id,name,currency,period_type,start_date,end_date) select id,'yearly','INR','YEARLY','2026-11-01','2027-10-31' from groups where invite_code='FAMCODE1'");
        // archiving frees the month: the archived row can be restored only when the month is free again
        expectFail("update plans set archived_at = null where name = 'archived'", "uq_plans_group_month_active");

        expectFail("update plans set total_amount = -1 where id = '" + P1 + "'", "ck_plans_total_amount_non_negative");
        expectFail("insert into plans(group_id,name,currency,period_type,start_date,end_date) values ('00000000-0000-0000-0000-0000000000c1','bad','INR','MONTHLY','2026-05-10','2026-05-01')",
                "ck_plans_dates_ordered");

        // one allocation per (plan, category), positive amounts, thresholds 75/80/90 or null
        expectFail("insert into budget_allocations(plan_id,category_id,period_start,period_end,allocated_amount) values ('" + P1 + "', '" + CAT + "', '2026-11-01', '2026-11-30', 1)",
                "uq_budget_allocations_plan_category");
        expectFail("insert into budget_allocations(plan_id,category_id,period_start,period_end,allocated_amount) values ('" + P3 + "', '00000000-0000-0000-0000-0000000000a9', '2026-12-01', '2026-12-31', 0)",
                "ck_budget_allocations_amount_positive");
        expectFail("update budget_allocations set alert_threshold_pct = 85 where plan_id = '" + P1 + "'", "ck_budget_allocations_threshold");
        expectFail("update budget_allocations set allocated_amount = -5 where plan_id = '" + P1 + "'", "ck_budget_allocations_amount_positive");
        exec("update budget_allocations set alert_threshold_pct = 75 where plan_id = '" + P1 + "'");
        exec("update budget_allocations set alert_threshold_pct = NULL where plan_id = '" + P1 + "'");
    }
}
