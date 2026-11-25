import 'package:shared_preferences/shared_preferences.dart';

class NotificationService {
  NotificationService._();

  static const String _budgetWarningKey = 'budgetin_aja_budget_warning_enabled';
  static const String _legacyBudgetWarningKey = 'mahasiswaku_budget_warning_enabled';
  static const String _reminderHourKey = 'budgetin_aja_reminder_hour';
  static const String _reminderMinuteKey = 'budgetin_aja_reminder_minute';
  static const String _dismissedDateKey = 'budgetin_aja_reminder_dismissed_date';

  static Future<bool> isBudgetWarningEnabled() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_budgetWarningKey) ??
          prefs.getBool(_legacyBudgetWarningKey) ??
          true;
    } catch (_) {
      return true;
    }
  }

  static Future<void> setBudgetWarningEnabled(bool enabled) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_budgetWarningKey, enabled);
    } catch (_) {}
  }

  static Future<(int, int)> getReminderTime() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final hour = prefs.getInt(_reminderHourKey) ?? 20;
      final minute = prefs.getInt(_reminderMinuteKey) ?? 0;
      return (hour.clamp(0, 23), minute.clamp(0, 59));
    } catch (_) {
      return (20, 0);
    }
  }

  static Future<void> setReminderTime(int hour, int minute) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_reminderHourKey, hour.clamp(0, 23));
      await prefs.setInt(_reminderMinuteKey, minute.clamp(0, 59));
    } catch (_) {}
  }

  static String _todayKey(DateTime dt) =>
      '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

  static Future<bool> isReminderDismissedToday([DateTime? now]) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_dismissedDateKey) == _todayKey(now ?? DateTime.now());
    } catch (_) {
      return false;
    }
  }

  static Future<void> dismissReminderToday([DateTime? now]) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_dismissedDateKey, _todayKey(now ?? DateTime.now()));
    } catch (_) {}
  }
}
