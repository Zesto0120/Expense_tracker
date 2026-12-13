import 'package:flutter/foundation.dart' hide Category;

import '../models/category.dart';
import '../models/txn.dart';

enum Period {
  today('Today'),
  week('This week'),
  month('This month');

  final String label;
  const Period(this.label);
}

/// The "brain" of the app. It holds all transactions and does the math.
/// Screens listen to it, so when something changes (add / delete / filter)
/// every screen refreshes automatically.
class ExpenseStore extends ChangeNotifier {
  ExpenseStore() {
    _seedSampleData();
  }

  final List<Txn> _all = [];
  int _nextId = 1;

  Period _period = Period.month;
  Category? _filter;
  bool _hideAmounts = false;

  Period get period => _period;
  Category? get filter => _filter;
  bool get hideAmounts => _hideAmounts;

  // ---------------------------------------------------------------- reading

  /// First moment of today, this week (Monday) or this month.
  DateTime _startOf(Period p) {
    final now = DateTime.now();
    return switch (p) {
      Period.today => DateTime(now.year, now.month, now.day),
      Period.week => DateTime(now.year, now.month, now.day - (now.weekday - 1)),
      Period.month => DateTime(now.year, now.month, 1),
    };
  }

  DateTime get _periodStart => _startOf(_period);

  // ---------------------------------------------------------------- limits

  /// Spending limits set by the user. No entry means no limit.
  final Map<Period, double> _limits = {};

  double? limitFor(Period p) => _limits[p];

  /// Total expenses today, this week or this month.
  double spentIn(Period p) {
    final start = _startOf(p);
    return _all
        .where((t) => !t.isIncome && !t.date.isBefore(start))
        .fold(0.0, (sum, t) => sum + t.amount);
  }

  /// Limits that have been passed.
  List<Period> get exceededLimits => Period.values.where((p) {
    final limit = _limits[p];
    return limit != null && spentIn(p) > limit;
  }).toList();

  /// Pass null to remove the limit.
  void setLimit(Period p, double? amount) {
    if (amount == null) {
      _limits.remove(p);
    } else {
      _limits[p] = amount;
    }
    notifyListeners();
  }

  List<Txn> _sorted(Iterable<Txn> items) {
    final list = items.toList();
    list.sort((a, b) {
      final byDate = b.date.compareTo(a.date);
      return byDate != 0 ? byDate : b.id.compareTo(a.id);
    });
    return list;
  }

  /// Every transaction, newest first (History screen).
  List<Txn> get allTxns => _sorted(_all);

  /// Transactions inside the selected period (Today / Week / Month).
  List<Txn> get periodTxns =>
      _sorted(_all.where((t) => !t.date.isBefore(_periodStart)));

  /// Period transactions, narrowed by the tapped category (if any).
  List<Txn> get visibleTxns {
    final list = periodTxns;
    if (_filter == null) return list;
    return list.where((t) => t.category == _filter).toList();
  }

  double get income =>
      periodTxns.where((t) => t.isIncome).fold(0.0, (sum, t) => sum + t.amount);

  double get expense => periodTxns
      .where((t) => !t.isIncome)
      .fold(0.0, (sum, t) => sum + t.amount);

  double get balance => income - expense;

  /// Expense totals per category, biggest first (for the donut chart).
  List<MapEntry<Category, double>> get expenseByCategory {
    final totals = <Category, double>{};
    for (final t in periodTxns) {
      if (!t.isIncome) {
        totals[t.category] = (totals[t.category] ?? 0) + t.amount;
      }
    }
    final entries = totals.entries.toList();
    entries.sort((a, b) => b.value.compareTo(a.value));
    return entries;
  }

  /// How much was spent on [category] this calendar month (Budget screen).
  double spentThisMonth(Category category) {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, 1);
    return _all
        .where(
          (t) =>
              !t.isIncome && t.category == category && !t.date.isBefore(start),
        )
        .fold(0.0, (sum, t) => sum + t.amount);
  }

  // ---------------------------------------------------------------- changing

  void setPeriod(Period p) {
    _period = p;
    _filter = null;
    notifyListeners();
  }

  /// Tap a category to filter; tap the same one again to clear.
  void toggleFilter(Category c) {
    _filter = _filter == c ? null : c;
    notifyListeners();
  }

  void clearFilter() {
    _filter = null;
    notifyListeners();
  }

  void toggleHideAmounts() {
    _hideAmounts = !_hideAmounts;
    notifyListeners();
  }

  void add({
    required String title,
    required Category category,
    required double amount,
    required bool isIncome,
  }) {
    _all.add(
      Txn(
        id: _nextId++,
        title: title,
        category: category,
        amount: amount,
        date: DateTime.now(),
        isIncome: isIncome,
      ),
    );
    notifyListeners();
  }

  /// Removes a transaction and returns it (so it can be restored by "Undo").
  Txn? remove(int id) {
    final index = _all.indexWhere((t) => t.id == id);
    if (index == -1) return null;
    final removed = _all.removeAt(index);
    notifyListeners();
    return removed;
  }

  void restore(Txn txn) {
    _all.add(txn);
    notifyListeners();
  }

  // ------------------------------------------------------------ sample data

  void _seed(
    String title,
    Category category,
    double amount,
    int daysAgo, {
    bool income = false,
  }) {
    _all.add(
      Txn(
        id: _nextId++,
        title: title,
        category: category,
        amount: amount,
        date: DateTime.now().subtract(Duration(days: daysAgo)),
        isIncome: income,
      ),
    );
  }

  /// Fake data so the app looks alive. Delete these lines to start empty.
  void _seedSampleData() {
    _seed('Monthly salary', Category.salary, 25000, 8, income: true);
    _seed('Lunch - Jollibee', Category.food, 185, 0);
    _seed('Jeepney fare', Category.transport, 40, 0);
    _seed('Groceries', Category.food, 1250, 1);
    _seed('Electric bill', Category.bills, 1800, 2);
    _seed('Shirt', Category.shopping, 650, 3);
    _seed('Movie night', Category.fun, 420, 4);
    _seed('Vitamins', Category.health, 380, 5);
    _seed('Freelance job', Category.other, 3000, 6, income: true);
    _seed('Grab ride', Category.transport, 210, 12);
    _seed('Internet bill', Category.bills, 1299, 15);
  }
}

/// One shared store for the whole app.
final ExpenseStore store = ExpenseStore();
