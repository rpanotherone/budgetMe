# Database migrations (Flyway)

The schema is owned by Flyway. Hibernate only validates it (`spring.jpa.hibernate.ddl-auto=validate`), so the app
refuses to start if an entity and the migrated schema drift apart.

## Layout and naming
- Scripts live in `src/main/resources/db/migration/`.
- Name: `V<n>__<snake_case_description>.sql` (two underscores), e.g. `V2__add_expense_table.sql`. Versions are
  consecutive integers; never reuse or renumber.
- **Never edit an applied migration** (checksum validation will fail on every environment that ran it). Fix forward
  with a new `V<n+1>` script.
- `V1__baseline_schema.sql` creates the 12 entity tables plus native PostgreSQL enum types (the entities map enums
  with `PostgreSQLEnumJdbcType`, so enum columns are real PG enums, not varchar).

## Adding V2+
1. Change the entity and add `V<n>__...sql` in the same commit (use `ALTER TABLE`, `ALTER TYPE ... ADD VALUE`, etc.).
2. Run the app against a scratch DB (below). Flyway applies the script, then Hibernate `validate` checks the entities.

## Existing hand-created databases (local profile only)
`application-local.yml` sets `baseline-on-migrate: true` and `baseline-version: 1`. Flyway baselines only when the
schema is non-empty and has no `flyway_schema_history`; it then records V1 as already applied and skips it
(the tables already exist). On an **empty** database no baseline happens and V1 runs normally. (`baseline-version: 0`
would make V1 run against a non-empty DB and fail with "already exists", so 1 is used.) Hibernate `validate` then
reports any difference between the hand-made tables and the entities. Outside local, baselining is off.

## Verifying
```
createdb budgetme_flyway_test
DB_URL=jdbc:postgresql://localhost:5432/budgetme_flyway_test DB_USERNAME=postgres DB_PASSWORD=... \
  mvn spring-boot:run          # look for "Successfully applied 1 migration" and a clean startup
dropdb budgetme_flyway_test
```
Tests: `mvn -q test -DforkCount=0`.
