import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

class HideBalanceNotifier extends StateNotifier<bool> {
  HideBalanceNotifier() : super(false) {
    _load();
  }

  static const String _key = 'budgetin_aja_balance_hidden';
  static const String _legacyKey = 'mahasiswaku_balance_hidden';

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      state = prefs.getBool(_key) ?? prefs.getBool(_legacyKey) ?? false;
    } catch (_) {}
  }

  Future<void> toggle() async {
    state = !state;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_key, state);
    } catch (_) {}
  }
}

final hideBalanceProvider = StateNotifierProvider<HideBalanceNotifier, bool>(
  (ref) => HideBalanceNotifier(),
);
