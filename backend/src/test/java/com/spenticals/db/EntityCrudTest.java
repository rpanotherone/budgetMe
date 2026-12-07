package com.spenticals.db;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.junit.jupiter.api.Assumptions.assumeTrue;

import com.spenticals.categories.entity.Category;
import com.spenticals.groups.entity.Group;
import com.spenticals.groups.entity.GroupMember;
import com.spenticals.common.enums.GroupType;
import com.spenticals.common.enums.MemberRole;
import com.spenticals.common.enums.PeriodType;
import com.spenticals.plans.entity.Plan;
import com.spenticals.transactions.entity.Transaction;
import com.spenticals.common.enums.TransactionType;
import com.spenticals.users.entity.User;
import com.spenticals.common.enums.UserStatus;
import com.spenticals.users.repository.UserRepository;
import java.math.BigDecimal;
import java.sql.SQLException;
import java.time.LocalDate;
import java.util.Map;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.condition.EnabledIf;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.jdbc.AutoConfigureTestDatabase;
import org.springframework.boot.test.autoconfigure.orm.jpa.DataJpaTest;
import org.springframework.boot.test.autoconfigure.orm.jpa.TestEntityManager;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.TestPropertySource;

/**
 * JPA slice with ddl-auto=validate and Flyway (auto-configured) against a scratch DB. Context startup passing
 * proves validate; the tests then save through real JPA. Skipped as a whole (before the context is built)
 * when Postgres is unreachable.
 */
@EnabledIf("pgUp")
@DataJpaTest
@AutoConfigureTestDatabase(replace = AutoConfigureTestDatabase.Replace.NONE)
@TestPropertySource(properties = {"spring.jpa.hibernate.ddl-auto=validate", "spring.flyway.enabled=true"})
class EntityCrudTest {

    private static ScratchDb db;

    static boolean pgUp() {
        return ScratchDb.available();
    }

    static {
        if (ScratchDb.available()) {
            try {
                db = ScratchDb.create();
            } catch (SQLException e) {
                throw new IllegalStateException(e);
            }
        }
    }

    @DynamicPropertySource
    static void props(DynamicPropertyRegistry r) {
        // Never the owner's DB: either the scratch DB or a dead port when no Postgres exists.
        r.add("spring.datasource.url", () -> db != null ? db.url() : "jdbc:postgresql://localhost:1/none");
        r.add("spring.datasource.username", () -> db != null ? db.user() : "x");
        r.add("spring.datasource.password", () -> db != null ? db.password() : "x");
        r.add("spring.flyway.baseline-on-migrate", () -> "false");
    }

    @AfterAll
    static void drop() throws SQLException {
        if (db != null) {
            db.close();
        }
    }

    @Autowired
    TestEntityManager em;

    @Autowired
    UserRepository users;

    private User user(String email, String phone) {
        User u = new User();
        u.setEmail(email);
        u.setPhone(phone);
        u.setPasswordHash("hash");
        u.setFullName("Test " + email);
        return u;
    }

    @Test
    void userCrudAndUniqueness() {
        assumeTrue(db != null, "No Postgres");
        User u = users.saveAndFlush(user("crud@x.com", "999"));
        em.clear();
        User loaded = users.findById(u.getId()).orElseThrow();
        assertThat(loaded.getStatus()).isEqualTo(UserStatus.ACTIVE);
        assertThat(users.findByPhone("999")).isPresent();
        loaded.setStatus(UserStatus.BANNED);
        users.saveAndFlush(loaded);
        em.clear();
        assertThat(users.findById(u.getId()).orElseThrow().getStatus()).isEqualTo(UserStatus.BANNED);
        users.saveAndFlush(user("n1@x.com", null));
        users.saveAndFlush(user("n2@x.com", null));
        assertThatThrownBy(() -> users.saveAndFlush(user("crud@x.com", null)))
                .isInstanceOf(DataIntegrityViolationException.class);
    }

    @Test
    void groupAndMember() {
        assumeTrue(db != null, "No Postgres");
        User owner = em.persistFlushFind(user("owner@x.com", null));
        Group g = new Group();
        g.setName("Home");
        g.setType(GroupType.FAMILY);
        g.setInviteCode("CODE1");
        g.setOwner(owner);
        g.setSettingsJson(Map.of("k", "v"));
        em.persistAndFlush(g);
        GroupMember m = new GroupMember();
        m.setGroup(g);
        m.setUser(owner);
        m.setRole(MemberRole.ADMIN);
        em.persistAndFlush(m);
        em.clear();
        GroupMember lm = em.find(GroupMember.class, m.getId());
        assertThat(lm.getRole()).isEqualTo(MemberRole.ADMIN);
        assertThat(lm.getJoinedAt()).isNotNull();
        Group lg = em.find(Group.class, g.getId());
        assertThat(lg.getPlanType()).isNotNull();
        assertThat(lg.getSettingsJson()).containsEntry("k", "v");

        GroupMember dup = new GroupMember();
        dup.setGroup(lg);
        dup.setUser(em.find(User.class, owner.getId()));
        dup.setRole(MemberRole.VIEWER);
        assertThatThrownBy(() -> em.persistAndFlush(dup)).isInstanceOf(Exception.class);
    }

    @Test
    void categoryParentChildPlanAndTransaction() {
        assumeTrue(db != null, "No Postgres");
        User u = em.persistFlushFind(user("txn@x.com", null));
        Group g = new Group();
        g.setName("G");
        g.setType(GroupType.PERSONAL);
        g.setInviteCode("CODE2");
        em.persist(g);
        Category parent = new Category();
        parent.setGroup(g);
        parent.setName("Food");
        Category child = new Category();
        child.setGroup(g);
        child.setParent(parent);
        child.setName("Groceries");
        child.setSystem(true);
        em.persist(parent);
        em.persist(child);
        Plan p = new Plan();
        p.setGroup(g);
        p.setName("2026");
        p.setCategory(parent);
        p.setCurrency("INR");
        p.setPeriodType(PeriodType.MONTHLY);
        p.setStartDate(LocalDate.of(2026, 1, 1));
        p.setDashboardConfig(Map.of("a", 1));
        em.persist(p);
        Transaction t = new Transaction();
        t.setGroup(g);
        t.setPlan(p);
        t.setCategory(child);
        t.setUser(u);
        t.setAmount(new BigDecimal("123.45"));
        t.setType(TransactionType.EXPENSE);
        t.setTxnDate(LocalDate.of(2026, 2, 3));
        t.setRecurring(true);
        em.persistAndFlush(t);
        em.clear();
        Transaction lt = em.find(Transaction.class, t.getId());
        assertThat(lt.getAmount()).isEqualByComparingTo("123.45");
        assertThat(lt.getType()).isEqualTo(TransactionType.EXPENSE);
        assertThat(lt.isRecurring()).isTrue();
        assertThat(lt.getCategory().getParent().getName()).isEqualTo("Food");
        assertThat(lt.getCategory().isSystem()).isTrue();
        assertThat(lt.getPlan().getPeriodType()).isEqualTo(PeriodType.MONTHLY);
        assertThat(lt.getPlan().getDashboardConfig()).containsKey("a");
    }
}
