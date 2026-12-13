import 'category.dart';

/// One transaction (an expense or an income).
class Txn {
  final int id;
  final String title;
  final Category category;
  final double amount; // always positive; isIncome tells the direction
  final DateTime date;
  final bool isIncome;

  const Txn({
    required this.id,
    required this.title,
    required this.category,
    required this.amount,
    required this.date,
    this.isIncome = false,
  });
}
