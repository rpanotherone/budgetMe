-- V4: Categories v1.
--  * categories get a type (INCOME / EXPENSE; income and expense share one model), a stable sort_order for the system
--    defaults and archived_at (soft archive of custom categories)
--  * per-group overrides of the shared system categories (display name, icon, colour, hidden): category_group_settings
--  * uniqueness of sibling names (case-insensitive) as a database safety net; the service checks first and also
--    compares custom names with the (overridden) system names, which no single index can do
--  * the system default tree (group_id NULL, is_system true), shared by all groups. Ids are derived from a stable key
--    (md5), so they are identical in every environment and tests/docs can name them.
-- Existing rows (none are created by the application before this module) become EXPENSE categories.

ALTER TABLE categories ADD COLUMN type        txn_type    NOT NULL DEFAULT 'EXPENSE';
ALTER TABLE categories ADD COLUMN sort_order  integer     NOT NULL DEFAULT 0;
ALTER TABLE categories ADD COLUMN archived_at timestamptz;

-- A category without a group is a shared system category (queries treat group_id IS NULL as the system marker).
-- Repair rows that break that pairing; the service never creates a group-less custom category.
UPDATE categories SET is_system = true WHERE group_id IS NULL AND NOT is_system;
ALTER TABLE categories ADD CONSTRAINT ck_categories_not_own_parent CHECK (parent_id IS NULL OR parent_id <> id);
-- NOT VALID: checked for every new or changed row, existing rows are not scanned.
ALTER TABLE categories ADD CONSTRAINT ck_categories_color_hex CHECK (color IS NULL OR color ~ '^#[0-9A-Fa-f]{6}$') NOT VALID;

-- Sibling names: custom categories of one group under one parent (or at the top), per type, case-insensitive,
-- archived rows excluded (a name can be reused after archiving).
CREATE UNIQUE INDEX uq_categories_custom_sibling_name ON categories
    (group_id, COALESCE(parent_id, '00000000-0000-0000-0000-000000000000'::uuid), type, lower(name))
    WHERE group_id IS NOT NULL AND archived_at IS NULL;
-- Same for the shared system categories.
CREATE UNIQUE INDEX uq_categories_system_sibling_name ON categories
    (COALESCE(parent_id, '00000000-0000-0000-0000-000000000000'::uuid), type, lower(name))
    WHERE group_id IS NULL;
CREATE INDEX idx_categories_group_type ON categories (group_id, type);

CREATE TABLE category_group_settings (
    id           uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    group_id     uuid         NOT NULL REFERENCES groups (id) ON DELETE CASCADE,
    category_id  uuid         NOT NULL REFERENCES categories (id) ON DELETE CASCADE,
    display_name varchar(100),
    icon         varchar(50),
    color        varchar(7),
    hidden       boolean      NOT NULL DEFAULT false,
    CONSTRAINT uq_category_group_settings UNIQUE (group_id, category_id),
    CONSTRAINT ck_category_group_settings_color_hex CHECK (color IS NULL OR color ~ '^#[0-9A-Fa-f]{6}$')
);
CREATE INDEX idx_category_group_settings_category_id ON category_group_settings (category_id);

-- System default tree. Palette colours and icon keys are the ones of the Flutter icon manager / chart palette.
INSERT INTO categories (id, group_id, parent_id, name, icon, color, is_system, type, sort_order)
SELECT md5('budgetme.category.' || v.key)::uuid,
       NULL,
       CASE WHEN v.parent_key IS NULL THEN NULL ELSE md5('budgetme.category.' || v.parent_key)::uuid END,
       v.name, v.icon, v.color, true, v.type::txn_type, v.sort_order
FROM (VALUES
    ('expense.housing', NULL, 'EXPENSE', 'Housing & rent', 'home', '#8B5CF6', 10),
    ('expense.housing.rent', 'expense.housing', 'EXPENSE', 'Rent', 'home', '#8B5CF6', 10),
    ('expense.housing.maintenance_repairs', 'expense.housing', 'EXPENSE', 'Maintenance & repairs', 'home', '#8B5CF6', 20),
    ('expense.housing.furniture_appliances', 'expense.housing', 'EXPENSE', 'Furniture & appliances', 'home', '#8B5CF6', 30),
    ('expense.groceries', NULL, 'EXPENSE', 'Groceries', 'shopping_cart', '#10B981', 20),
    ('expense.groceries.vegetables_fruits', 'expense.groceries', 'EXPENSE', 'Vegetables & fruits', 'shopping_cart', '#10B981', 10),
    ('expense.groceries.milk_dairy', 'expense.groceries', 'EXPENSE', 'Milk & dairy', 'shopping_cart', '#10B981', 20),
    ('expense.groceries.kirana_staples', 'expense.groceries', 'EXPENSE', 'Kirana & staples', 'shopping_cart', '#10B981', 30),
    ('expense.dining', NULL, 'EXPENSE', 'Dining out', 'restaurant', '#EF4444', 30),
    ('expense.dining.restaurants', 'expense.dining', 'EXPENSE', 'Restaurants', 'restaurant', '#EF4444', 10),
    ('expense.dining.cafes_chai', 'expense.dining', 'EXPENSE', 'Cafes & chai', 'local_cafe', '#EF4444', 20),
    ('expense.dining.food_delivery', 'expense.dining', 'EXPENSE', 'Food delivery', 'delivery_dining', '#EF4444', 30),
    ('expense.transport', NULL, 'EXPENSE', 'Transport', 'directions_car', '#3B82F6', 40),
    ('expense.transport.fuel', 'expense.transport', 'EXPENSE', 'Fuel', 'local_gas_station', '#3B82F6', 10),
    ('expense.transport.public_transport', 'expense.transport', 'EXPENSE', 'Public transport', 'directions_car', '#3B82F6', 20),
    ('expense.transport.cab_auto', 'expense.transport', 'EXPENSE', 'Cab & auto', 'directions_car', '#3B82F6', 30),
    ('expense.transport.vehicle_service', 'expense.transport', 'EXPENSE', 'Vehicle service', 'directions_car', '#3B82F6', 40),
    ('expense.utilities', NULL, 'EXPENSE', 'Utilities & bills', 'bolt', '#06B6D4', 50),
    ('expense.utilities.electricity', 'expense.utilities', 'EXPENSE', 'Electricity', 'bolt', '#06B6D4', 10),
    ('expense.utilities.mobile_internet', 'expense.utilities', 'EXPENSE', 'Mobile & internet', 'bolt', '#06B6D4', 20),
    ('expense.utilities.water', 'expense.utilities', 'EXPENSE', 'Water', 'bolt', '#06B6D4', 30),
    ('expense.utilities.cooking_gas', 'expense.utilities', 'EXPENSE', 'Cooking gas', 'bolt', '#06B6D4', 40),
    ('expense.utilities.dth_cable', 'expense.utilities', 'EXPENSE', 'DTH & cable', 'bolt', '#06B6D4', 50),
    ('expense.health', NULL, 'EXPENSE', 'Health', 'local_hospital', '#EC4899', 60),
    ('expense.health.doctor_hospital', 'expense.health', 'EXPENSE', 'Doctor & hospital', 'local_hospital', '#EC4899', 10),
    ('expense.health.medicines', 'expense.health', 'EXPENSE', 'Medicines', 'local_hospital', '#EC4899', 20),
    ('expense.health.fitness', 'expense.health', 'EXPENSE', 'Fitness', 'sports_soccer', '#EC4899', 30),
    ('expense.education', NULL, 'EXPENSE', 'Education', 'menu_book', '#6C2EFA', 70),
    ('expense.education.school_college_fees', 'expense.education', 'EXPENSE', 'School & college fees', 'menu_book', '#6C2EFA', 10),
    ('expense.education.books_stationery', 'expense.education', 'EXPENSE', 'Books & stationery', 'menu_book', '#6C2EFA', 20),
    ('expense.education.courses', 'expense.education', 'EXPENSE', 'Courses', 'menu_book', '#6C2EFA', 30),
    ('expense.shopping', NULL, 'EXPENSE', 'Shopping', 'shopping_cart', '#F59E0B', 80),
    ('expense.shopping.clothing', 'expense.shopping', 'EXPENSE', 'Clothing', 'shopping_cart', '#F59E0B', 10),
    ('expense.shopping.electronics', 'expense.shopping', 'EXPENSE', 'Electronics', 'shopping_cart', '#F59E0B', 20),
    ('expense.shopping.home_kitchen', 'expense.shopping', 'EXPENSE', 'Home & kitchen', 'home', '#F59E0B', 30),
    ('expense.entertainment', NULL, 'EXPENSE', 'Entertainment', 'tv', '#8B5CF6', 90),
    ('expense.entertainment.movies_ott', 'expense.entertainment', 'EXPENSE', 'Movies & OTT', 'tv', '#8B5CF6', 10),
    ('expense.entertainment.music', 'expense.entertainment', 'EXPENSE', 'Music', 'music_note', '#8B5CF6', 20),
    ('expense.entertainment.games_sports', 'expense.entertainment', 'EXPENSE', 'Games & sports', 'sports_soccer', '#8B5CF6', 30),
    ('expense.travel', NULL, 'EXPENSE', 'Travel', 'flight', '#06B6D4', 100),
    ('expense.travel.tickets_fares', 'expense.travel', 'EXPENSE', 'Tickets & fares', 'flight', '#06B6D4', 10),
    ('expense.travel.hotels_stays', 'expense.travel', 'EXPENSE', 'Hotels & stays', 'home', '#06B6D4', 20),
    ('expense.emi', NULL, 'EXPENSE', 'EMI & loans', 'paid', '#64748B', 110),
    ('expense.emi.home_loan_emi', 'expense.emi', 'EXPENSE', 'Home loan EMI', 'paid', '#64748B', 10),
    ('expense.emi.vehicle_loan_emi', 'expense.emi', 'EXPENSE', 'Vehicle loan EMI', 'paid', '#64748B', 20),
    ('expense.emi.personal_loan_emi', 'expense.emi', 'EXPENSE', 'Personal loan EMI', 'paid', '#64748B', 30),
    ('expense.emi.credit_card_bill', 'expense.emi', 'EXPENSE', 'Credit card bill', 'paid', '#64748B', 40),
    ('expense.insurance', NULL, 'EXPENSE', 'Insurance', 'business', '#3B82F6', 120),
    ('expense.insurance.health_insurance', 'expense.insurance', 'EXPENSE', 'Health insurance', 'business', '#3B82F6', 10),
    ('expense.insurance.life_insurance', 'expense.insurance', 'EXPENSE', 'Life insurance', 'business', '#3B82F6', 20),
    ('expense.insurance.vehicle_insurance', 'expense.insurance', 'EXPENSE', 'Vehicle insurance', 'business', '#3B82F6', 30),
    ('expense.gifts', NULL, 'EXPENSE', 'Gifts & donations', 'card_giftcard', '#EC4899', 130),
    ('expense.gifts.gifts', 'expense.gifts', 'EXPENSE', 'Gifts', 'card_giftcard', '#EC4899', 10),
    ('expense.gifts.charity_donations', 'expense.gifts', 'EXPENSE', 'Charity & donations', 'card_giftcard', '#EC4899', 20),
    ('expense.personal', NULL, 'EXPENSE', 'Personal care', 'monitor_heart', '#10B981', 140),
    ('expense.personal.salon_grooming', 'expense.personal', 'EXPENSE', 'Salon & grooming', 'monitor_heart', '#10B981', 10),
    ('expense.personal.cosmetics_toiletries', 'expense.personal', 'EXPENSE', 'Cosmetics & toiletries', 'monitor_heart', '#10B981', 20),
    ('expense.other', NULL, 'EXPENSE', 'Other', 'paid', '#64748B', 150),
    ('income.salary', NULL, 'INCOME', 'Salary', 'paid', '#10B981', 10),
    ('income.salary.monthly_salary', 'income.salary', 'INCOME', 'Monthly salary', 'paid', '#10B981', 10),
    ('income.salary.bonus_incentives', 'income.salary', 'INCOME', 'Bonus & incentives', 'paid', '#10B981', 20),
    ('income.salary.overtime', 'income.salary', 'INCOME', 'Overtime', 'paid', '#10B981', 30),
    ('income.business', NULL, 'INCOME', 'Business', 'business', '#3B82F6', 20),
    ('income.business.sales', 'income.business', 'INCOME', 'Sales', 'business', '#3B82F6', 10),
    ('income.business.freelance_consulting', 'income.business', 'INCOME', 'Freelance & consulting', 'business', '#3B82F6', 20),
    ('income.interest', NULL, 'INCOME', 'Interest & dividends', 'paid', '#F59E0B', 30),
    ('income.interest.bank_interest', 'income.interest', 'INCOME', 'Bank interest', 'paid', '#F59E0B', 10),
    ('income.interest.fd_interest', 'income.interest', 'INCOME', 'FD interest', 'paid', '#F59E0B', 20),
    ('income.interest.dividends', 'income.interest', 'INCOME', 'Dividends', 'paid', '#F59E0B', 30),
    ('income.gifts_received', NULL, 'INCOME', 'Gifts received', 'card_giftcard', '#EC4899', 40),
    ('income.refunds', NULL, 'INCOME', 'Refunds', 'paid', '#06B6D4', 50),
    ('income.other_income', NULL, 'INCOME', 'Other income', 'paid', '#64748B', 60)

) AS v(key, parent_key, type, name, icon, color, sort_order)
ORDER BY (v.parent_key IS NOT NULL);
