package com.spenticals.db;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.junit.jupiter.api.Assumptions.assumeTrue;

import com.spenticals.categories.validator.CategoryIcons;
import com.spenticals.categories.validator.CategoryValidator;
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

/** V4 applied on top of V1-V3 WITH data, the seeded default tree, and the database safety nets of the module. */
class CategoriesV4MigrationTest {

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

    /** Data as it can exist at V3: a group with custom categories (parent/child), a plan, a transaction and a budget row. */
    private void seedV3() throws SQLException {
        exec("insert into users(email,password_hash,full_name) values ('u1@x.com','h','One')");
        exec("insert into groups(name,type,invite_code,owner_id) select 'Family','FAMILY','FAMCODE1',id from users");
        exec("insert into categories(id,group_id,name,icon,color) select '00000000-0000-0000-0000-0000000000a1', g.id, 'Old parent', 'home', '#112233' from groups g where g.invite_code='FAMCODE1'");
        exec("insert into categories(id,group_id,parent_id,name) select '00000000-0000-0000-0000-0000000000a2', g.id, '00000000-0000-0000-0000-0000000000a1', 'Old child' from groups g where g.invite_code='FAMCODE1'");
        // a group-less row that is not marked system (legacy): becomes a shared system row
        exec("insert into categories(id,name,is_system) values ('00000000-0000-0000-0000-0000000000a3', 'Legacy global', false)");
        exec("insert into plans(id,group_id,name,plan_category_id,currency,period_type,start_date) select '00000000-0000-0000-0000-0000000000b1', g.id, 'P', "
                + "'00000000-0000-0000-0000-0000000000a1', 'INR', 'MONTHLY', current_date from groups g where g.invite_code='FAMCODE1'");
        exec("insert into transactions(plan_id,category_id,amount,type,txn_date) values ('00000000-0000-0000-0000-0000000000b1', "
                + "'00000000-0000-0000-0000-0000000000a2', 5, 'INCOME', current_date)");
        exec("insert into budget_allocations(plan_id,category_id,period_start,period_end,allocated_amount) values "
                + "('00000000-0000-0000-0000-0000000000b1', '00000000-0000-0000-0000-0000000000a2', current_date, current_date, 50)");
    }

    @Test
    void v4AppliesOnTopOfV1ToV3WithExistingDataAndKeepsIt() throws SQLException {
        assertThat(flyway("3").migrate().migrationsExecuted).isEqualTo(3);
        seedV3();

        var result = flyway("4").migrate();
        assertThat(result.success).isTrue();
        assertThat(result.migrationsExecuted).isEqualTo(1);
        assertThat(col("select version from flyway_schema_history where version is not null order by installed_rank"))
                .containsExactly("1", "2", "3", "4");

        // existing rows: EXPENSE by default, order 0, not archived, content untouched, tree intact
        assertThat(col("select type::text || sort_order || coalesce(archived_at::text,'-') from categories "
                + "where id in ('00000000-0000-0000-0000-0000000000a1','00000000-0000-0000-0000-0000000000a2')"))
                .containsExactly("EXPENSE0-", "EXPENSE0-");
        assertThat(col("select name || icon || color from categories where id='00000000-0000-0000-0000-0000000000a1'"))
                .containsExactly("Old parenthome#112233");
        assertThat(col("select parent_id::text from categories where id='00000000-0000-0000-0000-0000000000a2'"))
                .containsExactly("00000000-0000-0000-0000-0000000000a1");
        assertThat(col("select is_system::text from categories where id='00000000-0000-0000-0000-0000000000a3'")).containsExactly("true");
        assertThat(col("select (group_id is not null)::text from categories where id='00000000-0000-0000-0000-0000000000a1'")).containsExactly("true");
        // data that points at the old categories still does
        assertThat(col("select count(*) from transactions where category_id='00000000-0000-0000-0000-0000000000a2'")).containsExactly("1");
        assertThat(col("select count(*) from budget_allocations where category_id='00000000-0000-0000-0000-0000000000a2'")).containsExactly("1");
        assertThat(col("select count(*) from plans where plan_category_id='00000000-0000-0000-0000-0000000000a1'")).containsExactly("1");
        // seed added on top of them
        assertThat(col("select count(*) from categories where group_id is null and id::text not like '00000000-%'")).containsExactly("72");
        assertThat(col("select count(*) from category_group_settings")).containsExactly("0");
    }

    @Test
    void migrationOnAnEmptyDatabaseAndASecondRunWork() throws SQLException {
        assertThat(flyway("4").migrate().success).isTrue();
        assertThat(col("select count(*) from categories")).containsExactly("72");
        assertThat(flyway("4").migrate().migrationsExecuted).isZero();
    }

    @Test
    void seededTreeHasTheExpectedNamesAndShape() throws SQLException {
        flyway("4").migrate();
        assertThat(col("select name from categories where group_id is null and parent_id is null and type='EXPENSE' order by sort_order"))
                .containsExactly("Housing & rent", "Groceries", "Dining out", "Transport", "Utilities & bills", "Health",
                        "Education", "Shopping", "Entertainment", "Travel", "EMI & loans", "Insurance",
                        "Gifts & donations", "Personal care", "Other");
        assertThat(col("select name from categories where group_id is null and parent_id is null and type='INCOME' order by sort_order"))
                .containsExactly("Salary", "Business", "Interest & dividends", "Gifts received", "Refunds", "Other income");
        assertThat(col("select c.name from categories c join categories p on p.id=c.parent_id where p.name='Groceries' order by c.sort_order"))
                .containsExactly("Vegetables & fruits", "Milk & dairy", "Kirana & staples");
        assertThat(col("select c.name from categories c join categories p on p.id=c.parent_id where p.name='Salary' order by c.sort_order"))
                .containsExactly("Monthly salary", "Bonus & incentives", "Overtime");

        // all shared rows: no group, system flag, never archived
        assertThat(col("select count(*) from categories where group_id is null and (not is_system or archived_at is not null)")).containsExactly("0");
        // exactly two levels: no child of a child, every child has its parent's type
        assertThat(col("select count(*) from categories c join categories p on p.id=c.parent_id where p.parent_id is not null")).containsExactly("0");
        assertThat(col("select count(*) from categories c join categories p on p.id=c.parent_id where c.type <> p.type")).containsExactly("0");
        assertThat(col("select count(*) from categories where parent_id is null")).containsExactly("21");
        // stable order values: unique per level and type
        assertThat(col("select count(*) from (select coalesce(parent_id::text,'-'), type, sort_order from categories group by 1,2,3 having count(*) > 1) d"))
                .containsExactly("0");
        assertThat(col("select count(*) from categories where sort_order <= 0")).containsExactly("0");
        // deterministic ids derived from a key
        assertThat(col("select id::text from categories where name='Groceries' and parent_id is null"))
                .containsExactly(expectedId("budgetme.category.expense.groceries"));
    }

    private static String expectedId(String key) {
        try {
            byte[] d = java.security.MessageDigest.getInstance("MD5").digest(key.getBytes(java.nio.charset.StandardCharsets.UTF_8));
            StringBuilder hex = new StringBuilder();
            for (byte b : d) {
                hex.append(String.format("%02x", b));
            }
            String h = hex.toString();
            return h.substring(0, 8) + "-" + h.substring(8, 12) + "-" + h.substring(12, 16) + "-" + h.substring(16, 20) + "-" + h.substring(20);
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
    }

    @Test
    void everySeededIconAndColourPassesTheValidatorAndOnlyUsesTheApprovedLists() throws SQLException {
        flyway("4").migrate();
        CategoryValidator validator = new CategoryValidator();
        List<String> icons = col("select distinct icon from categories where group_id is null");
        List<String> colors = col("select distinct color from categories where group_id is null");
        assertThat(icons).isNotEmpty().allSatisfy(i -> assertThat(validator.validateIcon(i)).isEqualTo(i));
        assertThat(CategoryIcons.KEYS).containsAll(icons);
        assertThat(colors).isNotEmpty().allSatisfy(c -> assertThat(validator.validateColor(c)).isEqualTo(c));
        assertThat(com.spenticals.categories.validator.CategoryColors.PALETTE).containsAll(colors);
        // every seeded name passes the name rules unchanged
        for (String name : col("select name from categories where group_id is null")) {
            assertThat(validator.normalizeName(name)).isEqualTo(name);
        }
        assertThat(col("select count(*) from categories where group_id is null and (icon is null or color is null)")).containsExactly("0");
    }

    @Test
    void siblingNameUniquenessIsEnforcedByTheDatabaseCaseInsensitively() throws SQLException {
        flyway("4").migrate();
        exec("insert into users(email,password_hash) values ('d@x.com','h')");
        exec("insert into groups(name,type,invite_code,owner_id) select 'G1','FAMILY','DUPG1',id from users");
        exec("insert into groups(name,type,invite_code,owner_id) select 'G2','FAMILY','DUPG2',id from users");
        exec("insert into categories(group_id,name,type) select id,'Pets','EXPENSE' from groups where invite_code='DUPG1'");
        expectFail("insert into categories(group_id,name,type) select id,'PETS','EXPENSE' from groups where invite_code='DUPG1'",
                "uq_categories_custom_sibling_name");
        // other type, other group, other parent: fine
        exec("insert into categories(group_id,name,type) select id,'Pets','INCOME' from groups where invite_code='DUPG1'");
        exec("insert into categories(group_id,name,type) select id,'Pets','EXPENSE' from groups where invite_code='DUPG2'");
        exec("insert into categories(group_id,parent_id,name,type) select g.id, c.id, 'Pets','EXPENSE' from groups g, categories c "
                + "where g.invite_code='DUPG1' and c.name='Groceries' and c.group_id is null");
        // an archived sibling does not block the name
        exec("update categories set archived_at=now() where name='Pets' and type='EXPENSE' and group_id=(select id from groups where invite_code='DUPG1')");
        exec("insert into categories(group_id,name,type) select id,'pets','EXPENSE' from groups where invite_code='DUPG1'");
        // system rows are unique among their siblings too
        expectFail("insert into categories(name,type,is_system) values ('GROCERIES','EXPENSE',true)", "uq_categories_system_sibling_name");
        expectFail("insert into categories(parent_id,name,type,is_system) select id,'milk & dairy','EXPENSE',true from categories where name='Groceries'",
                "uq_categories_system_sibling_name");
    }

    @Test
    void overrideTableConstraints() throws SQLException {
        flyway("4").migrate();
        exec("insert into users(email,password_hash) values ('o@x.com','h')");
        exec("insert into groups(name,type,invite_code,owner_id) select 'G1','FAMILY','OVG1',id from users");
        exec("insert into category_group_settings(group_id,category_id,display_name,hidden) select g.id,c.id,'Food',true from groups g, categories c "
                + "where g.invite_code='OVG1' and c.name='Groceries' and c.parent_id is null");
        // unique per (group, category)
        expectFail("insert into category_group_settings(group_id,category_id) select g.id,c.id from groups g, categories c "
                + "where g.invite_code='OVG1' and c.name='Groceries' and c.parent_id is null", "uq_category_group_settings");
        // foreign keys
        expectFail("insert into category_group_settings(group_id,category_id) values ('00000000-0000-0000-0000-000000000001', "
                + "(select id from categories limit 1))", "foreign key");
        expectFail("insert into category_group_settings(group_id,category_id) select id,'00000000-0000-0000-0000-000000000001' from groups", "foreign key");
        // colour check and defaults
        expectFail("insert into category_group_settings(group_id,category_id,color) select g.id,c.id,'red' from groups g, categories c "
                + "where g.invite_code='OVG1' and c.name='Travel'", "ck_category_group_settings_color_hex");
        assertThat(col("select hidden::text from category_group_settings")).containsExactly("true");
        exec("insert into category_group_settings(group_id,category_id) select g.id,c.id from groups g, categories c "
                + "where g.invite_code='OVG1' and c.name='Travel'");
        assertThat(col("select hidden::text from category_group_settings where display_name is null")).containsExactly("false");
        // deleting a category removes its override rows
        exec("insert into categories(group_id,name,type) select id,'Temp','EXPENSE' from groups where invite_code='OVG1'");
        exec("insert into category_group_settings(group_id,category_id,hidden) select g.id,c.id,true from groups g, categories c "
                + "where g.invite_code='OVG1' and c.name='Temp'");
        exec("delete from categories where name='Temp'");
        assertThat(col("select count(*) from category_group_settings")).containsExactly("2");
    }

    @Test
    void typeColourAndParentConstraintsOnCategories() throws SQLException {
        flyway("4").migrate();
        expectFail("insert into categories(name,type,is_system) values ('X','SAVINGS',true)", "invalid input value for enum");
        expectFail("insert into categories(name,color,is_system) values ('X','blue',true)", "ck_categories_color_hex");
        expectFail("insert into categories(name,color,is_system) values ('X','#12345',true)", "ck_categories_color_hex");
        exec("insert into categories(name,color,is_system) values ('Okay','#aBcDeF',true)");
        expectFail("update categories set parent_id = id where name='Okay'", "ck_categories_not_own_parent");
        // the type has a safe default
        exec("insert into categories(name,is_system) values ('Defaulted',true)");
        assertThat(col("select type::text from categories where name='Defaulted'")).containsExactly("EXPENSE");
    }
}
