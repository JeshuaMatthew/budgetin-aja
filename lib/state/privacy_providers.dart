import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

class HideBalanceNotifier extends StateNotifier<bool> {
  HideBalanceNotifier() : super(false) {
    _load();
  }

  static const String _key = 'mahasiswaku_balance_hidden';

  Future<void> _load() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      state = prefs.getBool(_key) ?? false;
    } catch (_) {
      // ignore
    }
  }

  Future<void> toggle() async {
    state = !state;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_key, state);
    } catch (_) {
      // ignore
    }
  }
}

final StateNotifierProvider<HideBalanceNotifier, bool> hideBalanceProvider =
    StateNotifierProvider<HideBalanceNotifier, bool>(
  (Ref ref) => HideBalanceNotifier(),
);
