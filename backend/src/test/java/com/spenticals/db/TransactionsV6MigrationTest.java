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
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

/** V6 applied on top of V1-V5 WITH existing transactions (group backfill, NOT NULL, new columns, safety nets). */
class TransactionsV6MigrationTest {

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

    private static final String U1 = "00000000-0000-0000-0000-0000000000d1"; // owns a personal group and a family group
    private static final String U2 = "00000000-0000-0000-0000-0000000000d2"; // only a member of the family group
    private static final String G_FAMILY = "00000000-0000-0000-0000-0000000000e1";
    private static final String G_PERSONAL = "00000000-0000-0000-0000-0000000000e2";
    private static final String PLAN = "00000000-0000-0000-0000-0000000000b1";
    private static final String CAT = "00000000-0000-0000-0000-0000000000a1";

    private void seedV5() throws SQLException {
        exec("insert into users(id,email,password_hash,full_name) values ('" + U1 + "','u1@x.com','h','One'), ('" + U2 + "','u2@x.com','h','Two')");
        exec("insert into groups(id,name,type,invite_code,owner_id) values ('" + G_FAMILY + "','Family','FAMILY','FAMCODE1','" + U1 + "')");
        exec("insert into groups(id,name,type,invite_code,owner_id) values ('" + G_PERSONAL + "','Mine','PERSONAL','PERCODE1','" + U1 + "')");
        exec("insert into group_members(group_id,user_id,role) values ('" + G_FAMILY + "','" + U1 + "','ADMIN'), ('" + G_PERSONAL + "','" + U1 + "','ADMIN'), ('" + G_FAMILY + "','" + U2 + "','EDITOR')");
        exec("insert into categories(id,group_id,name,type) values ('" + CAT + "','" + G_FAMILY + "','Legacy','EXPENSE')");
        exec("insert into plans(id,group_id,name,currency,period_type,start_date,end_date) values ('" + PLAN + "','" + G_FAMILY + "','P','INR','MONTHLY','2026-11-01','2026-11-30')");
        // 1: with plan (group from the plan, even though the user owns another group)
        exec("insert into transactions(plan_id,category_id,user_id,amount,type,txn_date,description) values ('" + PLAN + "','" + CAT + "','" + U1 + "',5,'EXPENSE','2026-11-02','with plan')");
        // 2: no plan, user has a personal group -> that group
        exec("insert into transactions(user_id,amount,type,txn_date,description) values ('" + U1 + "',6,'INCOME','2026-11-03','personal fallback')");
        // 3: no plan, user is only a member of the family group -> that group
        exec("insert into transactions(user_id,amount,type,txn_date,description) values ('" + U2 + "',7,'EXPENSE','2026-11-04','membership fallback')");
    }

    @Test
    void v6BackfillsGroupsAddsColumnsAndKeepsEveryRow() throws SQLException {
        assertThat(flyway("5").migrate().migrationsExecuted).isEqualTo(5);
        seedV5();

        var result = flyway("6").migrate();
        assertThat(result.success).isTrue();
        assertThat(result.migrationsExecuted).isEqualTo(1);
        assertThat(col("select version from flyway_schema_history where version is not null order by installed_rank"))
                .containsExactly("1", "2", "3", "4", "5", "6");

        assertThat(col("select count(*) from transactions")).containsExactly("3");
        assertThat(col("select group_id::text from transactions where description = 'with plan'")).containsExactly(G_FAMILY);
        assertThat(col("select group_id::text from transactions where description = 'personal fallback'")).containsExactly(G_PERSONAL);
        assertThat(col("select group_id::text from transactions where description = 'membership fallback'")).containsExactly(G_FAMILY);
        // untouched data and new column defaults
        assertThat(col("select amount::text from transactions order by amount")).containsExactly("5.00", "6.00", "7.00");
        assertThat(col("select count(*) from transactions where version = 0 and deleted_at is null and deleted_by is null and created_at is not null and updated_at is not null")).containsExactly("3");
        assertThat(col("select is_nullable from information_schema.columns where table_name='transactions' and column_name='group_id'")).containsExactly("NO");
        assertThat(col("select is_nullable from information_schema.columns where table_name='transactions' and column_name in ('version','created_at','updated_at') order by column_name")).containsExactly("NO", "NO", "NO");
        assertThat(col("select indexname from pg_indexes where tablename='transactions' and indexname like 'idx_transactions_group%' order by 1"))
                .containsExactly("idx_transactions_group_category", "idx_transactions_group_date_id", "idx_transactions_group_user");
        assertThat(col("select indexdef from pg_indexes where indexname='idx_transactions_group_date_id'").get(0))
                .contains("group_id, txn_date DESC, id DESC").contains("deleted_at IS NULL");
    }

    @Test
    void v6AppliesOnAnEmptyV5Database() throws SQLException {
        assertThat(flyway("6").migrate().migrationsExecuted).isEqualTo(6);
        assertThat(col("select count(*) from transactions")).containsExactly("0");
        assertThat(col("select column_name from information_schema.columns where table_name='transactions' and column_name in ('group_id','deleted_at','deleted_by','version','created_at','updated_at') order by 1"))
                .containsExactly("created_at", "deleted_at", "deleted_by", "group_id", "updated_at", "version");
        assertThat(flyway("6").migrate().migrationsExecuted).isZero(); // idempotent
    }

    @Test
    void aRowThatCannotGetAGroupMakesTheMigrationFailLoudlyAndRollsBack() throws SQLException {
        flyway("5").migrate();
        seedV5();
        exec("insert into transactions(amount,type,txn_date,description) values (9,'EXPENSE','2026-11-05','orphan')");
        assertThatThrownBy(() -> flyway("6").migrate()).isInstanceOf(FlywayException.class)
                .hasMessageContaining("1 transaction row(s) have no plan, user or group");
        // nothing was changed: still V5, no half-applied columns, no rows lost
        assertThat(col("select max(version::int)::text from flyway_schema_history where version is not null")).containsExactly("5");
        assertThat(col("select count(*) from information_schema.columns where table_name='transactions' and column_name='group_id'")).containsExactly("0");
        assertThat(col("select count(*) from transactions")).containsExactly("4");
    }

    @Test
    void databaseConstraintsAreTheSafetyNetOfTheServiceRules() throws SQLException {
        flyway("5").migrate();
        seedV5();
        flyway("6").migrate();

        expectFail("insert into transactions(user_id,amount,type,txn_date) values ('" + U1 + "',1,'EXPENSE','2026-11-05')", "group_id");
        expectFail("insert into transactions(group_id,amount,type,txn_date) values ('00000000-0000-0000-0000-0000000000ff',1,'EXPENSE','2026-11-05')", "foreign key");
        expectFail("insert into transactions(group_id,amount,type,txn_date) values ('" + G_FAMILY + "',0,'EXPENSE','2026-11-05')", "ck_transactions_amount_positive");
        expectFail("insert into transactions(group_id,amount,type,txn_date) values ('" + G_FAMILY + "',-5,'EXPENSE','2026-11-05')", "ck_transactions_amount_positive");
        expectFail("update transactions set amount = 0 where description = 'with plan'", "ck_transactions_amount_positive");
        expectFail("update transactions set deleted_by = '00000000-0000-0000-0000-0000000000ff' where description = 'with plan'", "foreign key");
        exec("insert into transactions(group_id,amount,type,txn_date) values ('" + G_FAMILY + "',1,'INCOME','2026-11-05')");
        exec("update transactions set deleted_at = now(), deleted_by = '" + U1 + "' where description = 'with plan'");
        assertThat(col("select count(*) from transactions where deleted_at is not null")).containsExactly("1");
    }
}
