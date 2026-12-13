import 'package:flutter/foundation.dart' hide Category;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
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
  ExpenseStore();
   
  final List<Txn> _all = [];
  bool isLoading = false;

  int _nextId = 1;

  Period _period = Period.month;
  Category? _filter;
  bool _hideAmounts = false;

  Period get period => _period;
  Category? get filter => _filter;
  bool get hideAmounts => _hideAmounts;

  // ---------------------------------------------------------------- reading

  Future<void> loadTransactions() async {
  isLoading = true;
  notifyListeners();

  try {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception('No authenticated user found.');
    }

    final snapshot = await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('transactions')
        .get();

        debugPrint('LOADING USER: ${user.uid}');
        debugPrint('TRANSACTIONS FOUND: ${snapshot.docs.length}');

    _all.clear();

    for (final doc in snapshot.docs) {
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

    debugPrint('TOTAL LOADED: ${_all.length}');
    debugPrint('CURRENT PERIOD: $_period');
    debugPrint('PERIOD START: $_periodStart');
    debugPrint('VISIBLE TRANSACTIONS: ${visibleTxns.length}');
    debugPrint('CALCULATED BALANCE: $balance');

for (final txn in _all) {
  debugPrint(
    'TRANSACTION: ${txn.title} | '
    'DATE: ${txn.date} | '
    'AMOUNT: ${txn.amount} | '
    'INCOME: ${txn.isIncome}',
  );
}


  } finally {
    isLoading = false;
    notifyListeners();
  }
}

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

 Future<void> add({
  required String title,
  required Category category,
  required double amount,
  required bool isIncome,
}) async {
  final user = FirebaseAuth.instance.currentUser;

  if (user == null) {
    throw Exception('No authenticated user found.');
  }

  final date = DateTime.now();

  final transactionRef = FirebaseFirestore.instance
      .collection('users')
      .doc(user.uid)
      .collection('transactions')
      .doc();

  debugPrint('USER UID: ${user.uid}');
debugPrint('FIRESTORE PATH: ${transactionRef.path}');

await transactionRef.set({
  'title': title,
  'category': category.name,
  'amount': amount,
  'date': Timestamp.fromDate(date),
  'isIncome': isIncome,
});

debugPrint('FIRESTORE SAVE SUCCESSFUL');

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

  /// Removes a transaction and returns it (so it can be restored by "Undo").
  Future<Txn?> remove(int id) async {
  final index = _all.indexWhere((t) => t.id == id);
  if (index == -1) return null;

  final txn = _all[index];
  final user = FirebaseAuth.instance.currentUser;

  if (user == null || txn.firestoreId == null) {
    throw Exception('Transaction or user not found.');
  }

  await FirebaseFirestore.instance
      .collection('users')
      .doc(user.uid)
      .collection('transactions')
      .doc(txn.firestoreId)
      .delete();

  final removed = _all.removeAt(index);
  notifyListeners();

  return removed;
}

 Future<void> restore(Txn txn) async {
  final user = FirebaseAuth.instance.currentUser;

  if (user == null || txn.firestoreId == null) {
    throw Exception('Transaction or user not found.');
  }

  await FirebaseFirestore.instance
      .collection('users')
      .doc(user.uid)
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

}

/// One shared store for the whole app.
final ExpenseStore store = ExpenseStore();
