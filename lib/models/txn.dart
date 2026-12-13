/// One transaction (an expense or an income).
import 'package:expense_tracker/models/category.dart';

class Txn {
  final int id;
  final String? firestoreId;
  final String title;
  final Category category;
  final double amount;
  final DateTime date;
  final bool isIncome;

  const Txn({
    required this.id,
    this.firestoreId,
    required this.title,
    required this.category,
    required this.amount,
    required this.date,
    this.isIncome = false,
  });
}