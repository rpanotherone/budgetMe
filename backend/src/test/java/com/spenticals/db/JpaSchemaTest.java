package com.spenticals.db;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.junit.jupiter.api.Assumptions.assumeTrue;

import jakarta.persistence.Entity;
import java.sql.Connection;
import java.sql.SQLException;
import java.sql.Statement;
import org.flywaydb.core.Flyway;
import org.hibernate.SessionFactory;
import org.hibernate.boot.MetadataSources;
import org.hibernate.boot.registry.StandardServiceRegistryBuilder;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.MethodOrderer;
import org.junit.jupiter.api.Order;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.TestMethodOrder;
import org.springframework.context.annotation.ClassPathScanningCandidateComponentProvider;
import org.springframework.core.type.filter.AnnotationTypeFilter;

/** Hibernate validate against the Flyway-migrated scratch DB; then proves drift is detected. */
@TestMethodOrder(MethodOrderer.OrderAnnotation.class)
class JpaSchemaTest {

    private static ScratchDb db;

    @BeforeAll
    static void init() throws SQLException {
        assumeTrue(ScratchDb.available(), "No reachable Postgres - skipping");
        db = ScratchDb.create();
        Flyway.configure().dataSource(db.url(), db.user(), db.password()).load().migrate();
    }

    @AfterAll
    static void done() throws SQLException {
        if (db != null) {
            db.close();
        }
    }

    private static void validate() throws Exception {
        var reg = new StandardServiceRegistryBuilder()
                .applySetting("hibernate.connection.url", db.url())
                .applySetting("hibernate.connection.username", db.user())
                .applySetting("hibernate.connection.password", db.password())
                .applySetting("hibernate.hbm2ddl.auto", "validate")
                .applySetting("hibernate.default_schema", "public")
                .build();
        try {
            var sources = new MetadataSources(reg);
            var scanner = new ClassPathScanningCandidateComponentProvider(false);
            scanner.addIncludeFilter(new AnnotationTypeFilter(Entity.class));
            for (var bd : scanner.findCandidateComponents("com.spenticals")) {
                sources.addAnnotatedClass(Class.forName(bd.getBeanClassName()));
            }
            try (SessionFactory sf = sources.buildMetadata().buildSessionFactory()) {
                assertThat(sf).isNotNull();
            }
        } finally {
            StandardServiceRegistryBuilder.destroy(reg);
        }
    }

    @Test
    @Order(1)
    void migratedSchemaPassesHibernateValidate() throws Exception {
        validate();
    }

    @Test
    @Order(2)
    void droppedColumnFailsValidate() throws Exception {
        try (Connection c = db.connect(); Statement s = c.createStatement()) {
            s.execute("alter table transactions drop column txn_date");
        }
        assertThatThrownBy(JpaSchemaTest::validate).hasStackTraceContaining("txn_date");
    }
}
