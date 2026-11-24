import 'app_database.dart';

class BudgetRepository {
  BudgetRepository(this._db);

  final AppDatabase _db;

  static List<({String label, double ratio, int amount})> recommend(
    int monthlyIncome,
  ) {
    const List<(String, double)> blueprint = <(String, double)>[
      ('Food', 0.30),
      ('Housing', 0.25),
      ('Transportation', 0.10),
      ('Education', 0.10),
      ('Bills', 0.08),
      ('Lifestyle', 0.10),
      ('Others', 0.07),
    ];

    return blueprint
        .map(
          ((String, double) item) => (
            label: item.$1,
            ratio: item.$2,
            amount: ((monthlyIncome * item.$2) / 1000).round() * 1000,
          ),
        )
        .toList();
  }

  Stream<List<Budget>> watchMonthBudgets(int userId, int monthKey) {
    return _db.watch(
      () => _db.budgets
          .where((Budget b) => b.userId == userId && b.monthKey == monthKey)
          .toList()
        ..sort((Budget a, Budget b) => a.categoryId.compareTo(b.categoryId)),
    );
  }

  Future<void> upsert({
    required int userId,
    required int categoryId,
    required int monthKey,
    required int amount,
  }) async {
    await _db.ensureInitialized();
    final int idx = _db.budgets.indexWhere(
      (Budget b) =>
          b.userId == userId &&
          b.categoryId == categoryId &&
          b.monthKey == monthKey,
    );
    if (idx != -1) {
      _db.budgets[idx] = _db.budgets[idx].copyWith(amount: amount);
    } else {
      _db.budgets.add(
        Budget(
          id: _db.nextId('budgets'),
          userId: userId,
          categoryId: categoryId,
          monthKey: monthKey,
          amount: amount,
        ),
      );
    }
    await _db.persist();
  }

  Future<void> delete(int id) async {
    await _db.ensureInitialized();
    _db.budgets.removeWhere((Budget b) => b.id == id);
    await _db.persist();
  }
}
