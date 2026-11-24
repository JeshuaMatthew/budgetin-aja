import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_database.dart';
import 'default_categories.dart';

class AuthRepository {
  AuthRepository(this._db);

  final AppDatabase _db;
  static const String _sessionKey = 'mahasiswaku_session_user_id';

  String _hash(String password) =>
      sha256.convert(utf8.encode(password)).toString();

  Future<int?> restoreSession() async {
    await _db.ensureInitialized();
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final int? id = prefs.getInt(_sessionKey);
      if (id == null) return null;
      final bool exists = _db.users.any((User u) => u.id == id);
      return exists ? id : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> _saveSession(int userId) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_sessionKey, userId);
    } catch (_) {
      // ignore
    }
  }

  Future<void> clearSession() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.remove(_sessionKey);
    } catch (_) {
      // ignore
    }
  }

  Future<User> register({
    required String name,
    required String email,
    required String password,
  }) async {
    await _db.ensureInitialized();
    final String normalizedEmail = email.trim().toLowerCase();
    final bool duplicate = _db.users
        .any((User u) => u.email.toLowerCase() == normalizedEmail);
    if (duplicate) {
      throw 'Email sudah terdaftar. Silakan masuk.';
    }

    final DateTime now = DateTime.now();
    final User user = User(
      id: _db.nextId('users'),
      name: name.trim(),
      email: normalizedEmail,
      passwordHash: _hash(password),
      onboarded: false,
      createdAt: now,
    );
    _db.users.add(user);

    // Create default Tunai account
    _db.accounts.add(
      Account(
        id: _db.nextId('accounts'),
        userId: user.id,
        name: 'Tunai',
        type: AccountType.cash.value,
        openingBalance: 0,
        createdAt: now,
      ),
    );

    // Seed default categories for user
    for (final DefaultCategorySpec spec in kDefaultCategories) {
      _db.categories.add(
        Category(
          id: _db.nextId('categories'),
          userId: user.id,
          name: spec.name,
          type: spec.type.value,
          icon: spec.icon,
          colorIndex: spec.colorIndex,
        ),
      );
    }

    await _db.persist();
    await _saveSession(user.id);
    return user;
  }

  Future<User> login({
    required String email,
    required String password,
  }) async {
    await _db.ensureInitialized();
    final String normalizedEmail = email.trim().toLowerCase();
    final String hash = _hash(password);
    final User? user = _db.users
        .where((User u) => u.email.toLowerCase() == normalizedEmail)
        .firstOrNull;
    if (user == null || user.passwordHash != hash) {
      throw 'Email atau password salah.';
    }
    await _saveSession(user.id);
    return user;
  }

  Future<void> changePassword({
    required int userId,
    required String oldPassword,
    required String newPassword,
  }) async {
    await _db.ensureInitialized();
    if (newPassword.length < 6) {
      throw 'Password baru minimal 6 karakter.';
    }
    final int idx = _db.users.indexWhere((User u) => u.id == userId);
    if (idx == -1) throw 'Akun tidak ditemukan.';
    final User current = _db.users[idx];
    if (current.passwordHash != _hash(oldPassword)) {
      throw 'Password lama tidak sesuai.';
    }
    _db.users[idx] = current.copyWith(passwordHash: _hash(newPassword));
    await _db.persist();
  }
}
