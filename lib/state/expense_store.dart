
import 'dart:async';

import 'package:flutter/foundation.dart' hide Category;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/category.dart';
import '../models/txn.dart';

enum Period {
  today('Today'),
  yesterday('Yesterday'),
  week('This week'),
  month('This month');

  final String label;
  const Period(this.label);
}

/// The severity of a category budget reminder.
enum BudgetAlertLevel {
  approaching,
  reached,
  exceeded,
}

/// Information displayed in the notification center.
class BudgetAlert {
  const BudgetAlert({
    required this.category,
    required this.spent,
    required this.limit,
    required this.percentage,
    required this.level,
  });

  final Category category;
  final double spent;
  final double limit;
  final int percentage;
  final BudgetAlertLevel level;

  String get key => '${category.name}_${level.name}';

  String get title => switch (level) {
        BudgetAlertLevel.approaching =>
          '${category.label} budget approaching',
        BudgetAlertLevel.reached =>
          '${category.label} budget reached',
        BudgetAlertLevel.exceeded =>
          '${category.label} budget exceeded',
      };

  String get message => switch (level) {
        BudgetAlertLevel.approaching =>
          'You have used $percentage% of your monthly budget.',
        BudgetAlertLevel.reached =>
          'You have used 100% of your monthly budget.',
        BudgetAlertLevel.exceeded =>
          'You have exceeded your monthly budget by ₱${(spent - limit).toStringAsFixed(2)}.',
      };
}

class ExpenseStore extends ChangeNotifier {
  ExpenseStore() {
    _calendarTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => refreshCalendarDate(),
    );
  }

  final List<Txn> _all = [];

  bool isLoading = false;
  int _nextId = 1;

  Period _period = Period.month;
  Category? _filter;
  bool _hideAmounts = false;

  DateTime _currentDate = DateTime.now();
  DateTime? _selectedDate;
  Timer? _calendarTimer;

  Period? get period => _selectedDate == null ? _period : null;
  DateTime? get selectedDate => _selectedDate;

  Category? get filter => _filter;
  bool get hideAmounts => _hideAmounts;

  // ---------------------------------------------------------------
  // AUTOMATIC CALENDAR REFRESH

  /// Checks whether the actual local calendar date has changed.
  void refreshCalendarDate() {
    final now = DateTime.now();

    final oldDate = DateTime(
      _currentDate.year,
      _currentDate.month,
      _currentDate.day,
    );

    final newDate = DateTime(
      now.year,
      now.month,
      now.day,
    );

    if (oldDate != newDate) {
      _currentDate = now;
      notifyListeners();
    }
  }

  /// Refreshes the date when the app becomes active again.
  void onAppResumed() {
    refreshCalendarDate();
  }

  // ---------------------------------------------------------------
  // DATE RANGE CALCULATIONS

  DateTime _startOf(Period p) {
    final now = _currentDate;

    return switch (p) {
      Period.today => DateTime(
          now.year,
          now.month,
          now.day,
        ),
      Period.yesterday => DateTime(
          now.year,
          now.month,
          now.day - 1,
        ),
      Period.week => DateTime(
          now.year,
          now.month,
          now.day - (now.weekday - 1),
        ),
      Period.month => DateTime(
          now.year,
          now.month,
          1,
        ),
    };
  }

  /// Exclusive ending date of the selected period.
  DateTime _endOf(Period p) {
    final start = _startOf(p);

    return switch (p) {
      Period.today => start.add(const Duration(days: 1)),
      Period.yesterday => start.add(const Duration(days: 1)),
      Period.week => start.add(const Duration(days: 7)),
      Period.month => DateTime(
          start.year,
          start.month + 1,
          1,
        ),
    };
  }

  bool _isWithinPeriod(DateTime date, Period p) {
    final start = _startOf(p);
    final end = _endOf(p);

    return !date.isBefore(start) && date.isBefore(end);
  }

  // ---------------------------------------------------------------
  // BUDGET NOTIFICATION READ STATUS

  final Set<String> _readBudgetAlertKeys = {};

  /// All categories currently at or above 80% of their monthly limit.
  List<BudgetAlert> get budgetAlerts {
    final alerts = <BudgetAlert>[];

    for (final category in Category.expenseOptions) {
      final limit = categoryLimitFor(category);

      if (limit == null || limit <= 0) continue;

      final spent = spentThisMonth(category);
      final ratio = spent / limit;

      if (ratio < 0.8) continue;

      final level = ratio > 1
          ? BudgetAlertLevel.exceeded
          : ratio >= 1
              ? BudgetAlertLevel.reached
              : BudgetAlertLevel.approaching;

      alerts.add(
        BudgetAlert(
          category: category,
          spent: spent,
          limit: limit,
          percentage: (ratio * 100).round(),
          level: level,
        ),
      );
    }

    alerts.sort((a, b) {
      return b.percentage.compareTo(a.percentage);
    });

    return alerts;
  }

  List<BudgetAlert> get unreadBudgetAlerts {
    return budgetAlerts
        .where((alert) => !_readBudgetAlertKeys.contains(alert.key))
        .toList();
  }

  int get unreadBudgetAlertCount => unreadBudgetAlerts.length;

  void markBudgetAlertsRead() {
    for (final alert in budgetAlerts) {
      _readBudgetAlertKeys.add(alert.key);
    }

    notifyListeners();
  }

  // ---------------------------------------------------------------
  // FIRESTORE REFERENCES

  DocumentReference<Map<String, dynamic>>? get _userRef {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;

    return FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid);
  }

  // ---------------------------------------------------------------
  // TRANSACTIONS

  Future<void> loadTransactions() async {
    isLoading = true;
    notifyListeners();

    try {
      final userRef = _userRef;

      if (userRef == null) {
        throw Exception('No authenticated user found.');
      }

      final transactionSnapshot =
          await userRef.collection('transactions').get();

      final budgetSnapshot =
          await userRef.collection('categoryBudgets').get();

      _all.clear();
      _nextId = 1;
      _categoryLimits.clear();
      _readBudgetAlertKeys.clear();

      for (final doc in transactionSnapshot.docs) {
        final data = doc.data();
        final categoryName = data['category'] as String;

        _all.add(
          Txn(
            id: _nextId++,
            firestoreId: doc.id,
            title: data['title'] as String,
            category: Category.values.byName(categoryName),
            amount: (data['amount'] as num).toDouble(),
            date: (data['date'] as Timestamp).toDate(),
            isIncome: data['isIncome'] as bool,
          ),
        );
      }

      for (final doc in budgetSnapshot.docs) {
        final category = Category.values.byName(doc.id);
        final amount = doc.data()['monthlyLimit'];

        if (amount is num) {
          _categoryLimits[category] = amount.toDouble();
        }
      }

      debugPrint('TRANSACTIONS FOUND: ${_all.length}');
      debugPrint('CATEGORY BUDGETS LOADED: ${_categoryLimits.length}');
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  // ---------------------------------------------------------------
  // OVERALL SPENDING LIMITS

  final Map<Period, double> _limits = {};

  double? limitFor(Period p) => _limits[p];

  double spentIn(Period p) {
    return _all
        .where((t) => !t.isIncome && _isWithinPeriod(t.date, p))
        .fold(0.0, (sum, t) => sum + t.amount);
  }

  List<Period> get exceededLimits => Period.values.where((p) {
        final limit = _limits[p];
        return limit != null && spentIn(p) > limit;
      }).toList();

  void setLimit(Period p, double? amount) {
    if (amount == null) {
      _limits.remove(p);
    } else {
      _limits[p] = amount;
    }

    notifyListeners();
  }

  // ---------------------------------------------------------------
  // CATEGORY MONTHLY BUDGETS

  final Map<Category, double> _categoryLimits = {};

  double? categoryLimitFor(Category category) {
    return _categoryLimits[category] ?? category.monthlyLimit;
  }

  Future<void> setCategoryLimit(
    Category category,
    double amount,
  ) async {
    if (amount <= 0) {
      throw Exception('Budget limit must be greater than zero.');
    }

    final userRef = _userRef;

    if (userRef == null) {
      throw Exception('No authenticated user found.');
    }

    await userRef
        .collection('categoryBudgets')
        .doc(category.name)
        .set({
      'monthlyLimit': amount,
      'updatedAt': FieldValue.serverTimestamp(),
    });

    _categoryLimits[category] = amount;
    notifyListeners();
  }

  double spentThisMonth(Category category) {
    final now = _currentDate;
    final start = DateTime(now.year, now.month, 1);
    final end = DateTime(now.year, now.month + 1, 1);

    return _all
        .where(
          (t) =>
              !t.isIncome &&
              t.category == category &&
              !t.date.isBefore(start) &&
              t.date.isBefore(end),
        )
        .fold(0.0, (sum, t) => sum + t.amount);
  }

  // ---------------------------------------------------------------
  // SORTING AND DISPLAY

  List<Txn> _sorted(Iterable<Txn> items) {
    final list = items.toList();

    list.sort((a, b) {
      final byDate = b.date.compareTo(a.date);
      return byDate != 0 ? byDate : b.id.compareTo(a.id);
    });

    return list;
  }

  List<Txn> get allTxns => _sorted(_all);

  List<Txn> get periodTxns {
    if (_selectedDate != null) {
      final start = _selectedDate!;
      final end = start.add(const Duration(days: 1));

      return _sorted(
        _all.where(
          (t) => !t.date.isBefore(start) && t.date.isBefore(end),
        ),
      );
    }

    return _sorted(
      _all.where((t) => _isWithinPeriod(t.date, _period)),
    );
  }

  List<Txn> get visibleTxns {
    final list = periodTxns;

    if (_filter == null) return list;

    return list.where((t) => t.category == _filter).toList();
  }

  double get income => periodTxns
      .where((t) => t.isIncome)
      .fold(0.0, (sum, t) => sum + t.amount);

  double get expense => periodTxns
      .where((t) => !t.isIncome)
      .fold(0.0, (sum, t) => sum + t.amount);

  double get balance => income - expense;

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

  // ---------------------------------------------------------------
  // CHANGING FILTERS AND SETTINGS

  void setPeriod(Period p) {
    _period = p;
    _selectedDate = null;
    _filter = null;
    notifyListeners();
  }

  void setSelectedDate(DateTime date) {
    _selectedDate = DateTime(
      date.year,
      date.month,
      date.day,
    );

    _filter = null;
    notifyListeners();
  }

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

  // ---------------------------------------------------------------
  // ADD TRANSACTION

  Future<void> add({
    required String title,
    required Category category,
    required double amount,
    required bool isIncome,
  }) async {
    final userRef = _userRef;

    if (userRef == null) {
      throw Exception('No authenticated user found.');
    }

    final date = DateTime.now();

    final transactionRef =
        userRef.collection('transactions').doc();

    await transactionRef.set({
      'title': title,
      'category': category.name,
      'amount': amount,
      'date': Timestamp.fromDate(date),
      'isIncome': isIncome,
    });

    _all.add(
      Txn(
        id: _nextId++,
        firestoreId: transactionRef.id,
        title: title,
        category: category,
        amount: amount,
        date: date,
        isIncome: isIncome,
      ),
    );

    notifyListeners();
  }

  // ---------------------------------------------------------------
  // REMOVE TRANSACTION

  Future<Txn?> remove(int id) async {
    final index = _all.indexWhere((t) => t.id == id);

    if (index == -1) return null;

    final txn = _all[index];
    final userRef = _userRef;

    if (userRef == null || txn.firestoreId == null) {
      throw Exception('Transaction or user not found.');
    }

    await userRef
        .collection('transactions')
        .doc(txn.firestoreId)
        .delete();

    final removed = _all.removeAt(index);
    notifyListeners();

    return removed;
  }

  // ---------------------------------------------------------------
  // RESTORE TRANSACTION

  Future<void> restore(Txn txn) async {
    final userRef = _userRef;

    if (userRef == null || txn.firestoreId == null) {
      throw Exception('Transaction or user not found.');
    }

    await userRef
        .collection('transactions')
        .doc(txn.firestoreId)
        .set({
      'title': txn.title,
      'category': txn.category.name,
      'amount': txn.amount,
      'date': Timestamp.fromDate(txn.date),
      'isIncome': txn.isIncome,
    });

    _all.add(txn);
    notifyListeners();
  }

  @override
  void dispose() {
    _calendarTimer?.cancel();
    super.dispose();
  }
}

/// One shared store for the whole app.
final ExpenseStore store = ExpenseStore();
