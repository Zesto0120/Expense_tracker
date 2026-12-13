import 'package:flutter/material.dart';

/// Every spending / income category: name, icon, color and monthly budget.
/// monthlyLimit = null means "no budget" (used for income categories).
enum Category {
  food('Food', Icons.restaurant_rounded, Color(0xFFFF8A4C), 4000.0),
  transport(
    'Transport',
    Icons.directions_bus_rounded,
    Color(0xFF4C8DFF),
    1500.0,
  ),
  shopping('Shopping', Icons.shopping_bag_rounded, Color(0xFFB36BFF), 2000.0),
  bills('Bills', Icons.receipt_long_rounded, Color(0xFFF2545B), 4000.0),
  health('Health', Icons.favorite_rounded, Color(0xFFFF6B9A), 1000.0),
  fun('Fun', Icons.sports_esports_rounded, Color(0xFFFFB020), 1500.0),
  salary(
    'Salary',
    Icons.account_balance_wallet_rounded,
    Color(0xFF2E9E6B),
    null,
  ),
  other('Other', Icons.category_rounded, Color(0xFF7A8C8A), null);

  final String label;
  final IconData icon;
  final Color color;
  final double? monthlyLimit;

  const Category(this.label, this.icon, this.color, this.monthlyLimit);

  /// Categories shown when adding an expense.
  static List<Category> get expenseOptions => [
    Category.food,
    Category.transport,
    Category.shopping,
    Category.bills,
    Category.health,
    Category.fun,
    Category.other,
  ];

  /// Categories shown when adding income.
  static List<Category> get incomeOptions => [Category.salary, Category.other];
}
