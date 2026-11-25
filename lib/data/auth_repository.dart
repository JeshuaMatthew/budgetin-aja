import 'package:shared_preferences/shared_preferences.dart';
import '../services/firebase/firebase_bridge.dart';
import 'app_database.dart';
import 'default_categories.dart';

class AuthRepository {
  AuthRepository(this._db);

  final AppDatabase _db;
  static const String _sessionKey = 'budgetin_aja_session_user_id';
  static const String _legacySessionKey = 'mahasiswaku_session_user_id';

  Future<int?> restoreSession() async {
    await _db.ensureInitialized();
    try {
      final prefs = await SharedPreferences.getInstance();
      final id = prefs.getInt(_sessionKey) ?? prefs.getInt(_legacySessionKey);
      if (id == null) return null;
      return _db.users.any((u) => u.id == id) ? id : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> saveSession(int userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_sessionKey, userId);
    } catch (_) {}
  }

  Future<void> clearSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_sessionKey);
      await prefs.remove(_legacySessionKey);
    } catch (_) {}
    try {
      await FirebaseBridge.signOut();
    } catch (_) {}
  }

  void _ensureDefaultAccountAndCategories(int userId, DateTime now) {
    final hasAcc = _db.accounts.any((a) => a.userId == userId);
    if (!hasAcc) {
      _db.accounts.add(
        AccountModel(
          id: _db.nextId('accounts'),
          userId: userId,
          name: 'Tunai',
          type: AccountType.cash.code,
          openingBalance: 0,
          createdAt: now,
        ),
      );
    }
    final hasCat = _db.categories.any((c) => c.userId == userId);
    if (!hasCat) {
      for (final spec in kDefaultCategories) {
        _db.categories.add(
          CategoryModel(
            id: _db.nextId('categories'),
            userId: userId,
            name: spec.name,
            type: spec.type,
            icon: spec.icon,
            colorIndex: spec.colorIndex,
          ),
        );
      }
    }
  }

  Future<AppUser> signInOrLinkFirebaseUser(FirebaseAuthUserInfo fbUser) async {
    await _db.ensureInitialized();
    final normalizedEmail = fbUser.email.trim().toLowerCase();
    var idx = _db.users.indexWhere((u) => u.firebaseUid == fbUser.uid);
    if (idx == -1 && normalizedEmail.isNotEmpty) {
      idx = _db.users.indexWhere((u) => u.email.toLowerCase() == normalizedEmail);
    }

    final now = DateTime.now();
    late AppUser user;
    if (idx != -1) {
      user = _db.users[idx].copyWith(
        firebaseUid: fbUser.uid,
        name: fbUser.displayName.isNotEmpty ? fbUser.displayName : _db.users[idx].name,
      );
      _db.users[idx] = user;
    } else {
      user = AppUser(
        id: _db.nextId('users'),
        firebaseUid: fbUser.uid,
        name: fbUser.displayName.isNotEmpty ? fbUser.displayName : 'Mahasiswa Budgetin Aja',
        email: normalizedEmail.isNotEmpty ? normalizedEmail : '${fbUser.uid}@firebase.local',
        passwordHash: '',
        onboarded: false,
        monthlyIncome: 0,
        moneySources: const [],
        financialGoals: const [],
        dailyReminder: true,
        reminderHour: 20,
        reminderMinute: 0,
        privacyConsentAccepted: false,
        subscriptionTier: SubscriptionTier.free.code,
        trialUsed: false,
        aiQuotaUsedToday: 0,
        createdAt: now,
      );
      _db.users.add(user);
      _ensureDefaultAccountAndCategories(user.id, now);
    }

    _db.persist(triggerCloudSync: false);
    await saveSession(user.id);
    return user;
  }

  Future<AppUser> register({
    required String name,
    required String email,
    required String password,
  }) async {
    await _db.ensureInitialized();
    final normalizedEmail = email.trim().toLowerCase();
    if (_db.users.any((u) => u.email.toLowerCase() == normalizedEmail)) {
      throw Exception('Email sudah terdaftar. Silakan masuk.');
    }

    final now = DateTime.now();
    final user = AppUser(
      id: _db.nextId('users'),
      name: name.trim(),
      email: normalizedEmail,
      passwordHash: hashPasswordSync(password),
      onboarded: false,
      monthlyIncome: 0,
      moneySources: const [],
      financialGoals: const [],
      dailyReminder: true,
      reminderHour: 20,
      reminderMinute: 0,
      privacyConsentAccepted: false,
      subscriptionTier: SubscriptionTier.free.code,
      trialUsed: false,
      aiQuotaUsedToday: 0,
      createdAt: now,
    );
    _db.users.add(user);
    _ensureDefaultAccountAndCategories(user.id, now);

    _db.persist();
    await saveSession(user.id);
    return user;
  }

  Future<AppUser> login({
    required String email,
    required String password,
  }) async {
    await _db.ensureInitialized();
    final normalizedEmail = email.trim().toLowerCase();
    final hash = hashPasswordSync(password);
    final idx = _db.users.indexWhere((u) => u.email.toLowerCase() == normalizedEmail);
    if (idx == -1 || _db.users[idx].passwordHash != hash) {
      throw Exception('Email atau password salah.');
    }
    final user = _db.users[idx];
    await saveSession(user.id);
    return user;
  }

  Future<void> changePassword({
    required int userId,
    required String oldPassword,
    required String newPassword,
  }) async {
    await _db.ensureInitialized();
    if (newPassword.length < 6) {
      throw Exception('Password baru minimal 6 karakter.');
    }
    final idx = _db.users.indexWhere((u) => u.id == userId);
    if (idx == -1) throw Exception('Akun tidak ditemukan.');
    final current = _db.users[idx];
    if (current.isFirebaseBacked) {
      throw Exception('Akun Google Sign-In dikelola langsung melalui akun Google.');
    }
    if (current.passwordHash != hashPasswordSync(oldPassword)) {
      throw Exception('Password lama tidak sesuai.');
    }
    _db.users[idx] = current.copyWith(passwordHash: hashPasswordSync(newPassword));
    _db.persist();
  }
}
