import 'app_database.dart';

class BudgetRecommendation {
  const BudgetRecommendation({
    required this.label,
    required this.ratio,
    required this.amount,
  });

  final String label;
  final double ratio;
  final int amount;
}

class BudgetRepository {
  BudgetRepository(this._db);

  final AppDatabase _db;

  static List<BudgetRecommendation> recommend(int monthlyIncome) {
    const blueprint = <(String, double)>[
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
          (item) => BudgetRecommendation(
            label: item.$1,
            ratio: item.$2,
            amount: ((monthlyIncome * item.$2) / 1000).round() * 1000,
          ),
        )
        .toList();
  }

  void upsert({
    required int userId,
    required int categoryId,
    required int monthKey,
    required int amount,
  }) {
    final idx = _db.budgets.indexWhere(
      (b) => b.userId == userId && b.categoryId == categoryId && b.monthKey == monthKey,
    );
    if (idx != -1) {
      _db.budgets[idx] = _db.budgets[idx].copyWith(amount: amount);
    } else {
      _db.budgets.add(
        BudgetModel(
          id: _db.nextId('budgets'),
          userId: userId,
          categoryId: categoryId,
          monthKey: monthKey,
          amount: amount,
        ),
      );
    }
    _db.persist();
  }

  void delete(int id) {
    _db.budgets.removeWhere((b) => b.id == id);
    _db.persist();
  }
}
