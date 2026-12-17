
import 'dart:async';

import 'package:flutter/foundation.dart' hide Category;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:sqflite/sqflite.dart';

import '../database/local_database.dart';
import '../models/category.dart';
import '../models/txn.dart';

enum Period {
  today('Today'),
  week('This week'),
  month('This month');

  final String label;
  const Period(this.label);
}

enum BudgetAlertLevel {
  approaching,
  reached,
  exceeded,
}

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

    _syncTimer = Timer.periodic(
      const Duration(seconds: 15),
      (_) {
        final uid = _activeUid;
        if (uid == null) return;

        if (!_cloudImportComplete) {
          unawaited(_refreshFromCloud(uid));
        } else {
          unawaited(syncPendingChanges());
        }
      },
    );
  }

  final List<Txn> _all = [];

  bool isLoading = false;
  int _nextId = 1;

  String? _activeUid;
  bool _cloudImportComplete = false;
  bool _isSyncing = false;

  Timer? _calendarTimer;
  Timer? _syncTimer;

  Period _period = Period.month;
  Category? _filter;
  bool _hideAmounts = false;

  DateTime _currentDate = DateTime.now();
  DateTime? _selectedDate;

  Period? get period => _selectedDate == null ? _period : null;
  DateTime? get selectedDate => _selectedDate;

  Category? get filter => _filter;
  bool get hideAmounts => _hideAmounts;

  Future<Database> get _db async {
    return LocalDatabase.instance.database;
  }

  DocumentReference<Map<String, dynamic>> _userDocument(String uid) {
    return FirebaseFirestore.instance.collection('users').doc(uid);
  }

  String? get _currentUid => FirebaseAuth.instance.currentUser?.uid;

  // ---------------------------------------------------------------
  // CALENDAR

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

  void onAppResumed() {
    refreshCalendarDate();

    if (_activeUid != null) {
      unawaited(syncPendingChanges());
    }
  }

  // ---------------------------------------------------------------
  // DATE CALCULATIONS

  DateTime _startOf(Period p) {
    final now = _currentDate;

    return switch (p) {
      Period.today => DateTime(now.year, now.month, now.day),
      Period.week => DateTime(
          now.year,
          now.month,
          now.day - (now.weekday - 1),
        ),
      Period.month => DateTime(now.year, now.month, 1),
    };
  }

  DateTime _endOf(Period p) {
    final start = _startOf(p);

    return switch (p) {
      Period.today => start.add(const Duration(days: 1)),
      Period.week => start.add(const Duration(days: 7)),
      Period.month => DateTime(start.year, start.month + 1, 1),
    };
  }

  bool _isWithinPeriod(DateTime date, Period p) {
    return !date.isBefore(_startOf(p)) && date.isBefore(_endOf(p));
  }

  // ---------------------------------------------------------------
  // BUDGET NOTIFICATIONS

  final Set<String> _readBudgetAlertKeys = {};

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

    alerts.sort((a, b) => b.percentage.compareTo(a.percentage));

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
  // LOAD LOCAL DATA FIRST

  Future<void> loadTransactions() async {
    final uid = _currentUid;

    if (uid == null) {
      throw Exception('No authenticated user found.');
    }

    isLoading = true;
    notifyListeners();

    _activeUid = uid;
    _cloudImportComplete = false;
    _isSyncing = false;

    _all.clear();
    _categoryLimits.clear();
    _limits.clear();
    _readBudgetAlertKeys.clear();
    _nextId = 1;

    try {
      final db = await _db;

      final transactions = await db.query(
        'transactions',
        where: 'userId = ? AND isDeleted = 0',
        whereArgs: [uid],
        orderBy: 'date DESC, id DESC',
      );

      for (final row in transactions) {
        _addLocalTransaction(row);
      }

      final budgets = await db.query(
        'category_budgets',
        where: 'userId = ?',
        whereArgs: [uid],
      );

      for (final row in budgets) {
        final category = Category.values.byName(
          row['category'] as String,
        );

        _categoryLimits[category] =
            (row['monthlyLimit'] as num).toDouble();
      }

      final limits = await db.query(
        'spending_limits',
        where: 'userId = ? AND amount > 0',
        whereArgs: [uid],
      );

      for (final row in limits) {
        final periodName = row['period'] as String;

        // Ignore old saved periods that no longer exist.
        if (!Period.values.any((p) => p.name == periodName)) {
          continue;
        }

        final period = Period.values.byName(periodName);

        _limits[period] = (row['amount'] as num).toDouble();
      }

      debugPrint('LOCAL TRANSACTIONS: ${_all.length}');
      debugPrint('LOCAL CATEGORY BUDGETS: ${_categoryLimits.length}');
      debugPrint('LOCAL SPENDING LIMITS: ${_limits.length}');
    } finally {
      isLoading = false;
      notifyListeners();
    }

    // Do not make the dashboard wait for the internet.
    unawaited(_refreshFromCloud(uid));
  }

  void _addLocalTransaction(Map<String, Object?> row) {
    final id = row['id'] as int;

    _all.add(
      Txn(
        id: id,
        firestoreId: row['firestoreId'] as String?,
        title: row['title'] as String,
        category: Category.values.byName(
          row['category'] as String,
        ),
        amount: (row['amount'] as num).toDouble(),
        date: DateTime.parse(row['date'] as String),
        isIncome: (row['isIncome'] as int) == 1,
      ),
    );

    if (id >= _nextId) {
      _nextId = id + 1;
    }
  }

  // ---------------------------------------------------------------
  // IMPORT CLOUD DATA WITHOUT OVERWRITING LOCAL CHANGES

  Future<void> _refreshFromCloud(String uid) async {
    if (_activeUid != uid || _currentUid != uid) return;

    try {
      final userRef = _userDocument(uid);

      final transactionSnapshot = await userRef
          .collection('transactions')
          .get(const GetOptions(source: Source.server));

      final budgetSnapshot = await userRef
          .collection('categoryBudgets')
          .get(const GetOptions(source: Source.server));

      final limitSnapshot = await userRef
          .collection('spendingLimits')
          .get(const GetOptions(source: Source.server));

      final db = await _db;

      // Import existing cloud transactions only when their IDs
      // are not already present locally.
      for (final doc in transactionSnapshot.docs) {
        final data = doc.data();

        final existing = await db.query(
          'transactions',
          columns: ['id'],
          where: 'userId = ? AND firestoreId = ?',
          whereArgs: [uid, doc.id],
          limit: 1,
        );

        if (existing.isNotEmpty) continue;

        final dateValue = data['date'];

        DateTime? transactionDate;

        if (dateValue is Timestamp) {
          transactionDate = dateValue.toDate();
        } else if (dateValue is DateTime) {
          transactionDate = dateValue;
        }

        if (transactionDate == null) continue;

        final categoryName = data['category'] as String?;

        if (categoryName == null ||
            !Category.values.any((c) => c.name == categoryName)) {
          continue;
        }

        final amount = data['amount'];

        if (amount is! num) continue;

        await db.insert(
          'transactions',
          {
            'userId': uid,
            'firestoreId': doc.id,
            'title': data['title'] as String? ?? 'Transaction',
            'category': categoryName,
            'amount': amount.toDouble(),
            'date': transactionDate.toIso8601String(),
            'isIncome': data['isIncome'] == true ? 1 : 0,
            'syncStatus': 'synced',
            'updatedAt': DateTime.now().toIso8601String(),
            'isDeleted': 0,
          },
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }

      // Cloud category budgets are imported only when there is
      // no local version for that user and category.
      for (final doc in budgetSnapshot.docs) {
        final amount = doc.data()['monthlyLimit'];

        if (amount is! num) continue;

        await db.insert(
          'category_budgets',
          {
            'userId': uid,
            'category': doc.id,
            'monthlyLimit': amount.toDouble(),
            'syncStatus': 'synced',
            'updatedAt': DateTime.now().toIso8601String(),
          },
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }

      // Import overall spending limits.
      for (final doc in limitSnapshot.docs) {
        final amount = doc.data()['amount'];

        if (amount is! num ||
            !Period.values.any((p) => p.name == doc.id)) {
          continue;
        }

        await db.insert(
          'spending_limits',
          {
            'userId': uid,
            'period': doc.id,
            'amount': amount.toDouble(),
            'syncStatus': 'synced',
            'updatedAt': DateTime.now().toIso8601String(),
          },
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }

      if (_activeUid != uid || _currentUid != uid) return;

      _cloudImportComplete = true;

      await _reloadLocalData(uid);

      debugPrint('CLOUD IMPORT COMPLETED');

      await syncPendingChanges();
    } catch (e) {
      // No internet or Firestore unavailable.
      // Local data remains available.
      debugPrint('CLOUD IMPORT DEFERRED: $e');
    }
  }

  Future<void> _reloadLocalData(String uid) async {
    final db = await _db;

    final transactions = await db.query(
      'transactions',
      where: 'userId = ? AND isDeleted = 0',
      whereArgs: [uid],
    );

    _all.clear();
    _nextId = 1;

    for (final row in transactions) {
      _addLocalTransaction(row);
    }

    final budgets = await db.query(
      'category_budgets',
      where: 'userId = ?',
      whereArgs: [uid],
    );

    _categoryLimits.clear();

    for (final row in budgets) {
      final categoryName = row['category'] as String;

      if (!Category.values.any((c) => c.name == categoryName)) {
        continue;
      }

      _categoryLimits[Category.values.byName(categoryName)] =
          (row['monthlyLimit'] as num).toDouble();
    }

    final limits = await db.query(
      'spending_limits',
      where: 'userId = ? AND amount > 0',
      whereArgs: [uid],
    );

    _limits.clear();

    for (final row in limits) {
      final periodName = row['period'] as String;

      if (!Period.values.any((p) => p.name == periodName)) {
        continue;
      }

      _limits[Period.values.byName(periodName)] =
          (row['amount'] as num).toDouble();
    }

    notifyListeners();
  }

  // ---------------------------------------------------------------
  // SYNCHRONIZATION

  Future<void> syncPendingChanges() async {
    final uid = _activeUid;

    if (uid == null ||
        uid != _currentUid ||
        !_cloudImportComplete ||
        _isSyncing) {
      return;
    }

    _isSyncing = true;

    try {
      final db = await _db;
      final userRef = _userDocument(uid);

      // Sync transactions.
      final pendingTransactions = await db.query(
        'transactions',
        where: "userId = ? AND syncStatus != 'synced'",
        whereArgs: [uid],
      );

      for (final row in pendingTransactions) {
        if (_currentUid != uid) return;

        final localId = row['id'] as int;
        final firestoreId = row['firestoreId'] as String?;
        final isDeleted = (row['isDeleted'] as int) == 1;

        if (firestoreId == null) {
          continue;
        }

        final docRef = userRef
            .collection('transactions')
            .doc(firestoreId);

        if (isDeleted) {
          await docRef.delete();

          await db.delete(
            'transactions',
            where: 'id = ? AND userId = ?',
            whereArgs: [localId, uid],
          );
        } else {
          await docRef.set({
            'title': row['title'],
            'category': row['category'],
            'amount': row['amount'],
            'date': Timestamp.fromDate(
              DateTime.parse(row['date'] as String),
            ),
            'isIncome': (row['isIncome'] as int) == 1,
          });

          await db.update(
            'transactions',
            {'syncStatus': 'synced'},
            where: 'id = ? AND userId = ?',
            whereArgs: [localId, uid],
          );
        }
      }

      // Sync category budgets.
      final pendingBudgets = await db.query(
        'category_budgets',
        where: "userId = ? AND syncStatus != 'synced'",
        whereArgs: [uid],
      );

      for (final row in pendingBudgets) {
        if (_currentUid != uid) return;

        await userRef
            .collection('categoryBudgets')
            .doc(row['category'] as String)
            .set({
          'monthlyLimit': row['monthlyLimit'],
          'updatedAt': FieldValue.serverTimestamp(),
        });

        await db.update(
          'category_budgets',
          {'syncStatus': 'synced'},
          where: 'userId = ? AND category = ?',
          whereArgs: [uid, row['category']],
        );
      }

      // Sync overall spending limits.
      final pendingLimits = await db.query(
        'spending_limits',
        where: "userId = ? AND syncStatus != 'synced'",
        whereArgs: [uid],
      );

      for (final row in pendingLimits) {
        if (_currentUid != uid) return;

        final period = row['period'] as String;
        final amount = (row['amount'] as num).toDouble();

        final docRef = userRef
            .collection('spendingLimits')
            .doc(period);

        if (amount <= 0) {
          await docRef.delete();

          await db.delete(
            'spending_limits',
            where: 'userId = ? AND period = ?',
            whereArgs: [uid, period],
          );
        } else {
          await docRef.set({
            'amount': amount,
            'updatedAt': FieldValue.serverTimestamp(),
          });

          await db.update(
            'spending_limits',
            {'syncStatus': 'synced'},
            where: 'userId = ? AND period = ?',
            whereArgs: [uid, period],
          );
        }
      }

      debugPrint('PENDING CHANGES SYNCHRONIZED');
    } catch (e) {
      debugPrint('SYNC DEFERRED: $e');
    } finally {
      _isSyncing = false;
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

    unawaited(_saveLimit(p, amount));
  }

  Future<void> _saveLimit(Period p, double? amount) async {
    final uid = _activeUid;
    if (uid == null) return;

    try {
      final db = await _db;

      await db.insert(
        'spending_limits',
        {
          'userId': uid,
          'period': p.name,
          'amount': amount ?? 0,
          'syncStatus': 'pending',
          'updatedAt': DateTime.now().toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

      unawaited(syncPendingChanges());
    } catch (e) {
      debugPrint('LOCAL LIMIT SAVE FAILED: $e');
    }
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
    if (!amount.isFinite || amount <= 0) {
      throw Exception('Budget limit must be greater than zero.');
    }

    final uid = _activeUid;

    if (uid == null || uid != _currentUid) {
      throw Exception('No authenticated user found.');
    }

    final db = await _db;

    await db.insert(
      'category_budgets',
      {
        'userId': uid,
        'category': category.name,
        'monthlyLimit': amount,
        'syncStatus': 'pending',
        'updatedAt': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );

    _categoryLimits[category] = amount;
    notifyListeners();

    unawaited(syncPendingChanges());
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

  // Calendar-based income totals.
  double get incomeToday => _incomeWithin(Period.today);

  double get incomeThisWeek => _incomeWithin(Period.week);

  double get incomeThisMonth => _incomeWithin(Period.month);

  double _incomeWithin(Period period) {
    return _all
        .where(
          (t) => t.isIncome && _isWithinPeriod(t.date, period),
        )
        .fold(0.0, (sum, t) => sum + t.amount);
  }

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
  // FILTERS AND SETTINGS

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
  // ADD TRANSACTION: SAVE LOCALLY FIRST

  Future<void> add({
    required String title,
    required Category category,
    required double amount,
    required bool isIncome,
    DateTime? date,
  }) async {
    final uid = _activeUid;

    if (uid == null || uid != _currentUid) {
      throw Exception('No authenticated user found.');
    }

    if (!amount.isFinite || amount <= 0) {
      throw Exception('Amount must be greater than zero.');
    }

    final transactionDate = date ?? DateTime.now();

    // Generate the Firestore ID locally. This same ID is used
    // when the transaction is eventually uploaded.
    final firestoreId = FirebaseFirestore.instance
        .collection('_generated_ids')
        .doc()
        .id;

    final db = await _db;

    final localId = await db.insert(
      'transactions',
      {
        'userId': uid,
        'firestoreId': firestoreId,
        'title': title,
        'category': category.name,
        'amount': amount,
        'date': transactionDate.toIso8601String(),
        'isIncome': isIncome ? 1 : 0,
        'syncStatus': 'pending',
        'updatedAt': DateTime.now().toIso8601String(),
        'isDeleted': 0,
      },
    );

    _all.add(
      Txn(
        id: localId,
        firestoreId: firestoreId,
        title: title,
        category: category,
        amount: amount,
        date: transactionDate,
        isIncome: isIncome,
      ),
    );

    notifyListeners();

    unawaited(syncPendingChanges());
  }

  // ---------------------------------------------------------------
  // REMOVE TRANSACTION: KEEP A LOCAL DELETION MARKER

  Future<Txn?> remove(int id) async {
    final index = _all.indexWhere((t) => t.id == id);

    if (index == -1) return null;

    final uid = _activeUid;

    if (uid == null || uid != _currentUid) {
      throw Exception('No authenticated user found.');
    }

    final txn = _all[index];
    final db = await _db;

    await db.update(
      'transactions',
      {
        'isDeleted': 1,
        'syncStatus': 'pending_delete',
        'updatedAt': DateTime.now().toIso8601String(),
      },
      where: 'id = ? AND userId = ?',
      whereArgs: [id, uid],
    );

    _all.removeAt(index);
    notifyListeners();

    unawaited(syncPendingChanges());

    return txn;
  }

  // ---------------------------------------------------------------
  // RESTORE TRANSACTION

  Future<void> restore(Txn txn) async {
    final uid = _activeUid;

    if (uid == null || uid != _currentUid) {
      throw Exception('No authenticated user found.');
    }

    if (txn.firestoreId == null) {
      throw Exception('Transaction ID not found.');
    }

    final db = await _db;

    final existing = await db.query(
      'transactions',
      where: 'id = ? AND userId = ?',
      whereArgs: [txn.id, uid],
      limit: 1,
    );

    final values = {
      'userId': uid,
      'firestoreId': txn.firestoreId,
      'title': txn.title,
      'category': txn.category.name,
      'amount': txn.amount,
      'date': txn.date.toIso8601String(),
      'isIncome': txn.isIncome ? 1 : 0,
      'syncStatus': 'pending',
      'updatedAt': DateTime.now().toIso8601String(),
      'isDeleted': 0,
    };

    if (existing.isNotEmpty) {
      await db.update(
        'transactions',
        values,
        where: 'id = ? AND userId = ?',
        whereArgs: [txn.id, uid],
      );
    } else {
      await db.insert(
        'transactions',
        {
          'id': txn.id,
          ...values,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }

    _all.removeWhere((t) => t.id == txn.id);
    _all.add(txn);

    notifyListeners();

    unawaited(syncPendingChanges());
  }

  @override
  void dispose() {
    _calendarTimer?.cancel();
    _syncTimer?.cancel();
    super.dispose();
  }
}

final ExpenseStore store = ExpenseStore();
