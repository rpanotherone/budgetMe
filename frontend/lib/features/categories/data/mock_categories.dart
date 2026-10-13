import 'package:budgetme/core/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// Income and expense live in ONE Expense table with a `type` (owner decision). This enum is the client side of it.
enum MoneyEntryType {
  income,
  expense;

  /// Backend wire value (INCOME / EXPENSE).
  String get wire => name.toUpperCase();
  String get label => this == income ? 'Income' : 'Expense';
}

/// MOCK category (until the categories module exists, see UI_PLACEHOLDERS.md).
class MockCategory {
  const MockCategory({
    required this.id,
    required this.name,
    required this.icon,
    required this.color,
    required this.type,
    this.spent = 0,
    this.budget = 0,
  });

  final String id;
  final String name;
  final IconData icon;
  final Color color;
  final MoneyEntryType type;

  /// Mock month-to-date spend and budget (expense categories only).
  final double spent;
  final double budget;
}

const List<MockCategory> mockCategories = <MockCategory>[
  MockCategory(
    id: 'dining',
    name: 'Dining',
    icon: Icons.restaurant_rounded,
    color: AppColors.danger,
    type: MoneyEntryType.expense,
    spent: 9200,
    budget: 10000,
  ),
  MockCategory(
    id: 'groceries',
    name: 'Groceries',
    icon: Icons.shopping_cart_rounded,
    color: AppColors.success,
    type: MoneyEntryType.expense,
    spent: 6500,
    budget: 10000,
  ),
  MockCategory(
    id: 'transport',
    name: 'Transport',
    icon: Icons.directions_car_rounded,
    color: AppColors.lavender,
    type: MoneyEntryType.expense,
    spent: 4800,
    budget: 10000,
  ),
  MockCategory(
    id: 'utilities',
    name: 'Utilities',
    icon: Icons.lightbulb_rounded,
    color: Color(0xFF93C5FD),
    type: MoneyEntryType.expense,
    spent: 1800,
    budget: 10000,
  ),
  MockCategory(
    id: 'shopping',
    name: 'Shopping',
    icon: Icons.shopping_bag_rounded,
    color: AppColors.amber,
    type: MoneyEntryType.expense,
    spent: 1200,
    budget: 5000,
  ),
  MockCategory(
    id: 'salary',
    name: 'Salary',
    icon: Icons.work_rounded,
    color: AppColors.success,
    type: MoneyEntryType.income,
  ),
  MockCategory(
    id: 'freelance',
    name: 'Freelance',
    icon: Icons.laptop_mac_rounded,
    color: AppColors.lavender,
    type: MoneyEntryType.income,
  ),
  MockCategory(
    id: 'other-income',
    name: 'Other income',
    icon: Icons.savings_rounded,
    color: AppColors.amber,
    type: MoneyEntryType.income,
  ),
];

List<MockCategory> mockCategoriesFor(MoneyEntryType type) =>
    mockCategories.where((c) => c.type == type).toList(growable: false);

/// MOCK budget plan (until the plans module exists).
class MockPlan {
  const MockPlan({required this.id, required this.name});

  final String id;
  final String name;
}

List<MockPlan> mockPlansFor(DateTime now, String monthLabel) => <MockPlan>[
      MockPlan(id: 'monthly', name: '$monthLabel | Monthly'),
      const MockPlan(id: 'trip', name: 'Weekend trip'),
      const MockPlan(id: 'none', name: 'No plan'),
    ];
