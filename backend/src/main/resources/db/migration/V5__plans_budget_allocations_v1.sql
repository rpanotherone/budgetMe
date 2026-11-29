-- V5: Plans and Budget allocations v1 (modules 3 and 4).
--  * plans get a total envelope amount (total_amount, default 0) and a soft archive marker (archived_at)
--  * at most ONE active (not archived) MONTHLY plan per group and start_date (the first day of the month):
--    archiving a plan frees its month. The service checks first; the partial unique index is the safety net.
--  * at most one allocation per (plan, category)
--  * check constraints for amounts and alert thresholds (NOT VALID: new or changed rows only)
-- Legacy rows (the application never created plans or allocations before this module) are repaired so the indexes
-- can be built: older duplicate active plans of one group and start date are archived, duplicate allocations of one
-- plan and category are merged into one row (amounts added up).

ALTER TABLE plans ADD COLUMN total_amount numeric(15,2) NOT NULL DEFAULT 0;
ALTER TABLE plans ADD COLUMN archived_at  timestamptz;
ALTER TABLE plans ADD CONSTRAINT ck_plans_total_amount_non_negative CHECK (total_amount >= 0);
ALTER TABLE plans ADD CONSTRAINT ck_plans_dates_ordered CHECK (end_date IS NULL OR end_date >= start_date) NOT VALID;

UPDATE plans p SET archived_at = now()
WHERE p.archived_at IS NULL AND p.period_type = 'MONTHLY' AND p.group_id IS NOT NULL
  AND EXISTS (SELECT 1 FROM plans q
              WHERE q.group_id = p.group_id AND q.start_date = p.start_date AND q.period_type = 'MONTHLY'
                AND q.archived_at IS NULL AND q.id < p.id);

CREATE UNIQUE INDEX uq_plans_group_month_active ON plans (group_id, start_date)
    WHERE period_type = 'MONTHLY' AND archived_at IS NULL;
CREATE INDEX idx_plans_group_start ON plans (group_id, start_date DESC);

WITH dup AS (
    SELECT plan_id, category_id, min(id::text)::uuid AS keep_id, sum(allocated_amount) AS total
    FROM budget_allocations
    WHERE plan_id IS NOT NULL AND category_id IS NOT NULL
    GROUP BY plan_id, category_id HAVING count(*) > 1
), upd AS (
    UPDATE budget_allocations a SET allocated_amount = d.total
    FROM dup d WHERE a.id = d.keep_id RETURNING a.id
)
DELETE FROM budget_allocations a USING dup d
WHERE a.plan_id = d.plan_id AND a.category_id = d.category_id AND a.id <> d.keep_id;

CREATE UNIQUE INDEX uq_budget_allocations_plan_category ON budget_allocations (plan_id, category_id);
ALTER TABLE budget_allocations ADD CONSTRAINT ck_budget_allocations_amount_positive CHECK (allocated_amount > 0) NOT VALID;
ALTER TABLE budget_allocations ADD CONSTRAINT ck_budget_allocations_threshold
    CHECK (alert_threshold_pct IS NULL OR alert_threshold_pct IN (75, 80, 90)) NOT VALID;
