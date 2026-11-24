import 'app_database.dart';

class ProfileRepository {
  ProfileRepository(this._db);

  final AppDatabase _db;

  Future<User> userById(int userId) async {
    await _db.ensureInitialized();
    final User? u = _db.users.where((User e) => e.id == userId).firstOrNull;
    if (u == null) {
      throw StateError('User $userId not found');
    }
    return u;
  }

  Stream<User> watchUser(int userId) {
    return _db.watch(() {
      final User? u = _db.users.where((User e) => e.id == userId).firstOrNull;
      if (u == null) {
        throw StateError('User $userId not found');
      }
      return u;
    });
  }

  Future<void> saveOnboarding(
    int userId, {
    required String status,
    required int monthlyIncome,
    required List<String> moneySources,
    required List<String> financialGoals,
  }) async {
    await _db.ensureInitialized();
    final int idx = _db.users.indexWhere((User u) => u.id == userId);
    if (idx == -1) return;
    _db.users[idx] = _db.users[idx].copyWith(
      onboarded: true,
      status: status,
      monthlyIncome: monthlyIncome,
      moneySources: moneySources,
      financialGoals: financialGoals,
    );
    await _db.persist();
  }

  Future<void> setMonthlyIncome(int userId, int amount) async {
    await _db.ensureInitialized();
    final int idx = _db.users.indexWhere((User u) => u.id == userId);
    if (idx == -1) return;
    _db.users[idx] = _db.users[idx].copyWith(monthlyIncome: amount);
    await _db.persist();
  }

  Future<void> setDailyReminder(int userId, bool enabled) async {
    await _db.ensureInitialized();
    final int idx = _db.users.indexWhere((User u) => u.id == userId);
    if (idx == -1) return;
    _db.users[idx] = _db.users[idx].copyWith(dailyReminder: enabled);
    await _db.persist();
  }
}
