// GENERATED from backend V4__categories_type_overrides_system_defaults.sql (the 72-row default tree). Keep in step
// with the backend: the ids are md5('budgetme.category.<key>') as a UUID, so they are identical on every device and
// in the Postgres seed (needed by the future sync module).
// ignore_for_file: lines_longer_than_80_chars

/// One row of the shared default category tree.
class SeedCategory {
  const SeedCategory(this.key, this.parentKey, this.type, this.name, this.icon, this.color, this.sortOrder);

  final String key;
  final String? parentKey;
  final String type; // EXPENSE or INCOME
  final String name;
  final String icon;
  final String color;
  final int sortOrder;
}

/// Which part of the default tree a new database starts with.
enum SeedProfile {
  /// What users get on the phone: ONE example category; they create the rest themselves.
  starter,

  /// The whole 72-row tree (tests, and parity with the backend seed).
  full,
}

/// The single example every new profile starts with (a top-level expense category, no sub-categories).
const Set<String> starterSeedKeys = <String>{'expense.groceries'};

const List<SeedCategory> seedCategories = <SeedCategory>[
  SeedCategory('expense.housing', null, 'EXPENSE', 'Housing & rent', 'home', '#8B5CF6', 10),
  SeedCategory('expense.housing.rent', 'expense.housing', 'EXPENSE', 'Rent', 'home', '#8B5CF6', 10),
  SeedCategory('expense.housing.maintenance_repairs', 'expense.housing', 'EXPENSE', 'Maintenance & repairs', 'home', '#8B5CF6', 20),
  SeedCategory('expense.housing.furniture_appliances', 'expense.housing', 'EXPENSE', 'Furniture & appliances', 'home', '#8B5CF6', 30),
  SeedCategory('expense.groceries', null, 'EXPENSE', 'Groceries', 'shopping_cart', '#10B981', 20),
  SeedCategory('expense.groceries.vegetables_fruits', 'expense.groceries', 'EXPENSE', 'Vegetables & fruits', 'shopping_cart', '#10B981', 10),
  SeedCategory('expense.groceries.milk_dairy', 'expense.groceries', 'EXPENSE', 'Milk & dairy', 'shopping_cart', '#10B981', 20),
  SeedCategory('expense.groceries.kirana_staples', 'expense.groceries', 'EXPENSE', 'Kirana & staples', 'shopping_cart', '#10B981', 30),
  SeedCategory('expense.dining', null, 'EXPENSE', 'Dining out', 'restaurant', '#EF4444', 30),
  SeedCategory('expense.dining.restaurants', 'expense.dining', 'EXPENSE', 'Restaurants', 'restaurant', '#EF4444', 10),
  SeedCategory('expense.dining.cafes_chai', 'expense.dining', 'EXPENSE', 'Cafes & chai', 'local_cafe', '#EF4444', 20),
  SeedCategory('expense.dining.food_delivery', 'expense.dining', 'EXPENSE', 'Food delivery', 'delivery_dining', '#EF4444', 30),
  SeedCategory('expense.transport', null, 'EXPENSE', 'Transport', 'directions_car', '#3B82F6', 40),
  SeedCategory('expense.transport.fuel', 'expense.transport', 'EXPENSE', 'Fuel', 'local_gas_station', '#3B82F6', 10),
  SeedCategory('expense.transport.public_transport', 'expense.transport', 'EXPENSE', 'Public transport', 'directions_car', '#3B82F6', 20),
  SeedCategory('expense.transport.cab_auto', 'expense.transport', 'EXPENSE', 'Cab & auto', 'directions_car', '#3B82F6', 30),
  SeedCategory('expense.transport.vehicle_service', 'expense.transport', 'EXPENSE', 'Vehicle service', 'directions_car', '#3B82F6', 40),
  SeedCategory('expense.utilities', null, 'EXPENSE', 'Utilities & bills', 'bolt', '#06B6D4', 50),
  SeedCategory('expense.utilities.electricity', 'expense.utilities', 'EXPENSE', 'Electricity', 'bolt', '#06B6D4', 10),
  SeedCategory('expense.utilities.mobile_internet', 'expense.utilities', 'EXPENSE', 'Mobile & internet', 'bolt', '#06B6D4', 20),
  SeedCategory('expense.utilities.water', 'expense.utilities', 'EXPENSE', 'Water', 'bolt', '#06B6D4', 30),
  SeedCategory('expense.utilities.cooking_gas', 'expense.utilities', 'EXPENSE', 'Cooking gas', 'bolt', '#06B6D4', 40),
  SeedCategory('expense.utilities.dth_cable', 'expense.utilities', 'EXPENSE', 'DTH & cable', 'bolt', '#06B6D4', 50),
  SeedCategory('expense.health', null, 'EXPENSE', 'Health', 'local_hospital', '#EC4899', 60),
  SeedCategory('expense.health.doctor_hospital', 'expense.health', 'EXPENSE', 'Doctor & hospital', 'local_hospital', '#EC4899', 10),
  SeedCategory('expense.health.medicines', 'expense.health', 'EXPENSE', 'Medicines', 'local_hospital', '#EC4899', 20),
  SeedCategory('expense.health.fitness', 'expense.health', 'EXPENSE', 'Fitness', 'sports_soccer', '#EC4899', 30),
  SeedCategory('expense.education', null, 'EXPENSE', 'Education', 'menu_book', '#6C2EFA', 70),
  SeedCategory('expense.education.school_college_fees', 'expense.education', 'EXPENSE', 'School & college fees', 'menu_book', '#6C2EFA', 10),
  SeedCategory('expense.education.books_stationery', 'expense.education', 'EXPENSE', 'Books & stationery', 'menu_book', '#6C2EFA', 20),
  SeedCategory('expense.education.courses', 'expense.education', 'EXPENSE', 'Courses', 'menu_book', '#6C2EFA', 30),
  SeedCategory('expense.shopping', null, 'EXPENSE', 'Shopping', 'shopping_cart', '#F59E0B', 80),
  SeedCategory('expense.shopping.clothing', 'expense.shopping', 'EXPENSE', 'Clothing', 'shopping_cart', '#F59E0B', 10),
  SeedCategory('expense.shopping.electronics', 'expense.shopping', 'EXPENSE', 'Electronics', 'shopping_cart', '#F59E0B', 20),
  SeedCategory('expense.shopping.home_kitchen', 'expense.shopping', 'EXPENSE', 'Home & kitchen', 'home', '#F59E0B', 30),
  SeedCategory('expense.entertainment', null, 'EXPENSE', 'Entertainment', 'tv', '#8B5CF6', 90),
  SeedCategory('expense.entertainment.movies_ott', 'expense.entertainment', 'EXPENSE', 'Movies & OTT', 'tv', '#8B5CF6', 10),
  SeedCategory('expense.entertainment.music', 'expense.entertainment', 'EXPENSE', 'Music', 'music_note', '#8B5CF6', 20),
  SeedCategory('expense.entertainment.games_sports', 'expense.entertainment', 'EXPENSE', 'Games & sports', 'sports_soccer', '#8B5CF6', 30),
  SeedCategory('expense.travel', null, 'EXPENSE', 'Travel', 'flight', '#06B6D4', 100),
  SeedCategory('expense.travel.tickets_fares', 'expense.travel', 'EXPENSE', 'Tickets & fares', 'flight', '#06B6D4', 10),
  SeedCategory('expense.travel.hotels_stays', 'expense.travel', 'EXPENSE', 'Hotels & stays', 'home', '#06B6D4', 20),
  SeedCategory('expense.emi', null, 'EXPENSE', 'EMI & loans', 'paid', '#64748B', 110),
  SeedCategory('expense.emi.home_loan_emi', 'expense.emi', 'EXPENSE', 'Home loan EMI', 'paid', '#64748B', 10),
  SeedCategory('expense.emi.vehicle_loan_emi', 'expense.emi', 'EXPENSE', 'Vehicle loan EMI', 'paid', '#64748B', 20),
  SeedCategory('expense.emi.personal_loan_emi', 'expense.emi', 'EXPENSE', 'Personal loan EMI', 'paid', '#64748B', 30),
  SeedCategory('expense.emi.credit_card_bill', 'expense.emi', 'EXPENSE', 'Credit card bill', 'paid', '#64748B', 40),
  SeedCategory('expense.insurance', null, 'EXPENSE', 'Insurance', 'business', '#3B82F6', 120),
  SeedCategory('expense.insurance.health_insurance', 'expense.insurance', 'EXPENSE', 'Health insurance', 'business', '#3B82F6', 10),
  SeedCategory('expense.insurance.life_insurance', 'expense.insurance', 'EXPENSE', 'Life insurance', 'business', '#3B82F6', 20),
  SeedCategory('expense.insurance.vehicle_insurance', 'expense.insurance', 'EXPENSE', 'Vehicle insurance', 'business', '#3B82F6', 30),
  SeedCategory('expense.gifts', null, 'EXPENSE', 'Gifts & donations', 'card_giftcard', '#EC4899', 130),
  SeedCategory('expense.gifts.gifts', 'expense.gifts', 'EXPENSE', 'Gifts', 'card_giftcard', '#EC4899', 10),
  SeedCategory('expense.gifts.charity_donations', 'expense.gifts', 'EXPENSE', 'Charity & donations', 'card_giftcard', '#EC4899', 20),
  SeedCategory('expense.personal', null, 'EXPENSE', 'Personal care', 'monitor_heart', '#10B981', 140),
  SeedCategory('expense.personal.salon_grooming', 'expense.personal', 'EXPENSE', 'Salon & grooming', 'monitor_heart', '#10B981', 10),
  SeedCategory('expense.personal.cosmetics_toiletries', 'expense.personal', 'EXPENSE', 'Cosmetics & toiletries', 'monitor_heart', '#10B981', 20),
  SeedCategory('expense.other', null, 'EXPENSE', 'Other', 'paid', '#64748B', 150),
  SeedCategory('income.salary', null, 'INCOME', 'Salary', 'paid', '#10B981', 10),
  SeedCategory('income.salary.monthly_salary', 'income.salary', 'INCOME', 'Monthly salary', 'paid', '#10B981', 10),
  SeedCategory('income.salary.bonus_incentives', 'income.salary', 'INCOME', 'Bonus & incentives', 'paid', '#10B981', 20),
  SeedCategory('income.salary.overtime', 'income.salary', 'INCOME', 'Overtime', 'paid', '#10B981', 30),
  SeedCategory('income.business', null, 'INCOME', 'Business', 'business', '#3B82F6', 20),
  SeedCategory('income.business.sales', 'income.business', 'INCOME', 'Sales', 'business', '#3B82F6', 10),
  SeedCategory('income.business.freelance_consulting', 'income.business', 'INCOME', 'Freelance & consulting', 'business', '#3B82F6', 20),
  SeedCategory('income.interest', null, 'INCOME', 'Interest & dividends', 'paid', '#F59E0B', 30),
  SeedCategory('income.interest.bank_interest', 'income.interest', 'INCOME', 'Bank interest', 'paid', '#F59E0B', 10),
  SeedCategory('income.interest.fd_interest', 'income.interest', 'INCOME', 'FD interest', 'paid', '#F59E0B', 20),
  SeedCategory('income.interest.dividends', 'income.interest', 'INCOME', 'Dividends', 'paid', '#F59E0B', 30),
  SeedCategory('income.gifts_received', null, 'INCOME', 'Gifts received', 'card_giftcard', '#EC4899', 40),
  SeedCategory('income.refunds', null, 'INCOME', 'Refunds', 'paid', '#06B6D4', 50),
  SeedCategory('income.other_income', null, 'INCOME', 'Other income', 'paid', '#64748B', 60),
];
