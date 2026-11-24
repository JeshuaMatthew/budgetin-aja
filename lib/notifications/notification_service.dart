import 'package:shared_preferences/shared_preferences.dart';

class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  static const String _reminderKey = 'mahasiswaku_daily_reminder';
  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
  }

  Future<void> setDailyReminder({required bool enabled}) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_reminderKey, enabled);
    } catch (_) {
      // ignore storage errors on restricted web contexts
    }
  }
}
