import 'app_database.dart';

class ProfileRepository {
  ProfileRepository(this._db);

  final AppDatabase _db;

  void saveOnboarding(
    int userId, {
    required String status,
    required int monthlyIncome,
    required List<String> moneySources,
    required List<String> financialGoals,
  }) {
    final idx = _db.users.indexWhere((u) => u.id == userId);
    if (idx == -1) return;
    _db.users[idx] = _db.users[idx].copyWith(
      onboarded: true,
      status: status,
      monthlyIncome: monthlyIncome,
      moneySources: moneySources,
      financialGoals: financialGoals,
    );
    _db.persist();
  }

  void setMonthlyIncome(int userId, int amount) {
    final idx = _db.users.indexWhere((u) => u.id == userId);
    if (idx == -1) return;
    _db.users[idx] = _db.users[idx].copyWith(monthlyIncome: amount);
    _db.persist();
  }

  void setDailyReminder(
    int userId,
    bool enabled, {
    int? reminderHour,
    int? reminderMinute,
  }) {
    final idx = _db.users.indexWhere((u) => u.id == userId);
    if (idx == -1) return;
    _db.users[idx] = _db.users[idx].copyWith(
      dailyReminder: enabled,
      reminderHour: reminderHour,
      reminderMinute: reminderMinute,
    );
    _db.persist();
  }
}
