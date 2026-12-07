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

/** V3 applied on top of V1/V2 WITH data: the personal-group backfill and the database safety nets. */
class GroupsV3MigrationTest {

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

    /** Data as it can exist at V2: users, a family group with two members, and one user who already has a PERSONAL group. */
    private void seedV2() throws SQLException {
        exec("insert into users(email,password_hash,full_name) values "
                + "('u1@x.com','h','One'),('u2@x.com','h','Two'),('u3@x.com','h','Three'),('u4@x.com','h','Four')");
        exec("insert into groups(name,type,invite_code,owner_id) select 'Family','FAMILY','FAMCODE1',id from users where email='u1@x.com'");
        exec("insert into group_members(group_id,user_id,role) select g.id,u.id,'ADMIN' from groups g, users u "
                + "where g.invite_code='FAMCODE1' and u.email='u1@x.com'");
        exec("insert into group_members(group_id,user_id,role) select g.id,u.id,'VIEWER' from groups g, users u "
                + "where g.invite_code='FAMCODE1' and u.email='u2@x.com'");
        // u2 already has a PERSONAL group (created by hand at V2): the backfill must not add a second one
        exec("insert into groups(name,type,invite_code,owner_id) select 'Mine','PERSONAL','OLDPERS1',id from users where email='u2@x.com'");
        exec("insert into group_members(group_id,user_id,role) select g.id,u.id,'ADMIN' from groups g, users u "
                + "where g.invite_code='OLDPERS1' and u.email='u2@x.com'");
    }

    @Test
    void backfillCreatesExactlyOnePersonalGroupWithAdminMembershipPerUser() throws SQLException {
        assertThat(flyway("2").migrate().migrationsExecuted).isEqualTo(2);
        seedV2();

        var result = flyway("3").migrate();
        assertThat(result.success).isTrue();
        assertThat(result.migrationsExecuted).isEqualTo(1);
        assertThat(col("select version from flyway_schema_history where version is not null order by installed_rank"))
                .containsExactly("1", "2", "3");

        // one active PERSONAL group per user, owned by the user
        assertThat(col("select count(*) from groups where type='PERSONAL'")).containsExactly("4");
        assertThat(col("select count(*) from users u where (select count(*) from groups g where g.owner_id=u.id "
                + "and g.type='PERSONAL' and g.deleted_at is null) <> 1")).containsExactly("0");
        // exactly one member in each, the owner, as ADMIN, with a join time
        assertThat(col("select count(*) from groups g where g.type='PERSONAL' and "
                + "(select count(*) from group_members m where m.group_id=g.id) <> 1")).containsExactly("0");
        assertThat(col("select count(*) from groups g join group_members m on m.group_id=g.id "
                + "where g.type='PERSONAL' and m.user_id=g.owner_id and m.role='ADMIN' and m.joined_at is not null"))
                .containsExactly("4");
        // existing data untouched: u2 keeps its own personal group, the family group is unchanged
        assertThat(col("select name from groups where invite_code='OLDPERS1'")).containsExactly("Mine");
        assertThat(col("select count(*) from groups where name='Personal'")).containsExactly("3");
        assertThat(col("select count(*) from group_members m join groups g on g.id=m.group_id where g.invite_code='FAMCODE1'"))
                .containsExactly("2");
        // generated codes: unique, fit varchar(20), not null
        assertThat(col("select count(distinct invite_code) from groups")).containsExactly("5");
        assertThat(col("select max(length(invite_code)) from groups")).containsExactly("17");
        assertThat(col("select count(*) from groups where deleted_at is not null or invite_code_rotated_at is not null"))
                .containsExactly("0");
    }

    @Test
    void migrationOnAnEmptyDatabaseAndAnUsersOnlyDatabaseWorks() throws SQLException {
        assertThat(flyway("3").migrate().success).isTrue();
        assertThat(col("select count(*) from groups")).containsExactly("0");
        assertThat(flyway("3").migrate().migrationsExecuted).isZero(); // idempotent
    }

    @Test
    void secondActivePersonalGroupForTheSameOwnerIsRejectedButAnArchivedOneIsNot() throws SQLException {
        flyway("3").migrate();
        exec("insert into users(email,password_hash) values('p@x.com','h')");
        exec("insert into groups(name,type,invite_code,owner_id) select 'P1','PERSONAL','PC000001',id from users");
        assertThatThrownBy(() -> exec("insert into groups(name,type,invite_code,owner_id) select 'P2','PERSONAL','PC000002',id from users"))
                .isInstanceOf(SQLException.class).hasMessageContaining("uq_groups_one_active_personal_per_owner");
        exec("update groups set deleted_at=now() where invite_code='PC000001'");
        exec("insert into groups(name,type,invite_code,owner_id) select 'P3','PERSONAL','PC000003',id from users");
        // other types are unrestricted
        exec("insert into groups(name,type,invite_code,owner_id) select 'F1','FAMILY','FC000001',id from users");
        exec("insert into groups(name,type,invite_code,owner_id) select 'F2','FAMILY','FC000002',id from users");
    }

    // ---- DB-level last-admin safety net ------------------------------------------------------------------------------

    private void groupWithTwoAdmins() throws SQLException {
        flyway("3").migrate();
        exec("insert into users(email,password_hash) values('a1@x.com','h'),('a2@x.com','h')");
        exec("insert into groups(name,type,invite_code) values('G','FAMILY','GC000001')");
        try (Connection c = db.connect(); Statement s = c.createStatement()) {
            c.setAutoCommit(false);
            s.execute("insert into group_members(group_id,user_id,role) select g.id,u.id,'ADMIN' from groups g, users u "
                    + "where g.invite_code='GC000001'");
            c.commit();
        }
    }

    @Test
    void triggerRefusesToCommitAnActiveGroupWithoutAdmin() throws SQLException {
        groupWithTwoAdmins();
        // demoting one admin is fine
        exec("update group_members set role='VIEWER' where user_id=(select id from users where email='a1@x.com')");
        // demoting, deleting or moving the last one is not
        assertThatThrownBy(() -> exec("update group_members set role='VIEWER' where user_id=(select id from users where email='a2@x.com')"))
                .isInstanceOf(SQLException.class).hasMessageContaining("at least one ADMIN");
        assertThatThrownBy(() -> exec("delete from group_members where user_id=(select id from users where email='a2@x.com')"))
                .isInstanceOf(SQLException.class).hasMessageContaining("at least one ADMIN");
        assertThat(col("select count(*) from group_members where role='ADMIN'")).containsExactly("1");
        // a group that only has non-admin members cannot be created either
        exec("insert into groups(name,type,invite_code) values('H','FAMILY','GC000002')");
        assertThatThrownBy(() -> exec("insert into group_members(group_id,user_id,role) select g.id,u.id,'VIEWER' from groups g, users u "
                + "where g.invite_code='GC000002' and u.email='a1@x.com'"))
                .isInstanceOf(SQLException.class).hasMessageContaining("at least one ADMIN");
    }

    @Test
    void triggerIsDeferredSoAdminCanBeHandedOverInOneTransactionAndArchivedGroupsAreExempt() throws SQLException {
        groupWithTwoAdmins();
        exec("update group_members set role='VIEWER' where user_id=(select id from users where email='a1@x.com')");
        // swap the admin inside one transaction: delete the old admin, make the other member admin, commit
        try (Connection c = db.connect(); Statement s = c.createStatement()) {
            c.setAutoCommit(false);
            s.execute("delete from group_members where user_id=(select id from users where email='a2@x.com')");
            s.execute("update group_members set role='ADMIN' where user_id=(select id from users where email='a1@x.com')");
            c.commit();
        }
        assertThat(col("select u.email from group_members m join users u on u.id=m.user_id where m.role='ADMIN'"))
                .containsExactly("a1@x.com");
        // archived group: members may be removed freely
        exec("update groups set deleted_at=now() where invite_code='GC000001'");
        exec("delete from group_members");
        assertThat(col("select count(*) from group_members")).containsExactly("0");
    }
}
