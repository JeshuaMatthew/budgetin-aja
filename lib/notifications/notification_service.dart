import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import '../core/utils/web_file_helper.dart';

class NotificationService {
  NotificationService._();

  static const String _budgetWarningKey = 'budgetin_aja_budget_warning_enabled';
  static const String _legacyBudgetWarningKey = 'mahasiswaku_budget_warning_enabled';
  static const String _reminderHourKey = 'budgetin_aja_reminder_hour';
  static const String _reminderMinuteKey = 'budgetin_aja_reminder_minute';
  static const String _incomeReminderEnabledKey = 'budgetin_aja_income_reminder_enabled';
  static const String _incomeReminderHourKey = 'budgetin_aja_income_reminder_hour';
  static const String _incomeReminderMinuteKey = 'budgetin_aja_income_reminder_minute';
  static const String _dismissedDateKey = 'budgetin_aja_reminder_dismissed_date';

  static const int _dailyExpenseNotifId = 101;
  static const int _dailyIncomeNotifId = 102;

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _initialized = false;

  static Future<void> initialize() async {
    if (_initialized || kIsWeb) return;
    try {
      tz_data.initializeTimeZones();
      const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
      const darwinSettings = DarwinInitializationSettings();
      const initSettings = InitializationSettings(
        android: androidSettings,
        iOS: darwinSettings,
        macOS: darwinSettings,
      );
      await _plugin.initialize(settings: initSettings);
      await _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
      _initialized = true;
    } catch (_) {
      // Ignore in unit tests or unsupported platforms.
    }
  }

  static NotificationDetails _defaultDetails({
    required String channelId,
    required String channelName,
    required String channelDesc,
  }) {
    return NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        channelName,
        channelDescription: channelDesc,
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: const DarwinNotificationDetails(),
    );
  }

  static Future<void> showPhoneNotification({
    required int id,
    required String title,
    required String body,
  }) async {
    if (kIsWeb) {
      WebFileHelper.showBrowserNotification(title: title, body: body);
      return;
    }
    try {
      await initialize();
      await _plugin.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: _defaultDetails(
          channelId: 'budgetin_alerts',
          channelName: 'Pengingat & Info Budgetin Aja',
          channelDesc: 'Notifikasi pengingat pencatatan keuangan dan budget',
        ),
      );
    } catch (_) {}
  }

  static tz.TZDateTime _nextInstanceOfTime(int hour, int minute) {
    final now = tz.TZDateTime.now(tz.local);
    var scheduled = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour.clamp(0, 23),
      minute.clamp(0, 59),
    );
    if (scheduled.isBefore(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    return scheduled;
  }

  static Future<void> syncScheduledReminders({
    required bool dailyEnabled,
    required int dailyHour,
    required int dailyMinute,
    bool? incomeEnabled,
    int? incomeHour,
    int? incomeMinute,
  }) async {
    if (kIsWeb) return;
    try {
      await initialize();
      final incEnabled = incomeEnabled ?? await isIncomeReminderEnabled();
      final incTime = (incomeHour != null && incomeMinute != null)
          ? (incomeHour, incomeMinute)
          : await getIncomeReminderTime();

      if (dailyEnabled) {
        await _plugin.zonedSchedule(
          id: _dailyExpenseNotifId,
          title: 'Waktunya catat pengeluaran harian',
          body: 'Yuk catat jajan & pengeluaranmu hari ini biar saldo akhir bulan tetap aman.',
          scheduledDate: _nextInstanceOfTime(dailyHour, dailyMinute),
          notificationDetails: _defaultDetails(
            channelId: 'budgetin_daily_expense',
            channelName: 'Pengingat Catat Harian',
            channelDesc: 'Pengingat harian untuk mencatat pengeluaran',
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          matchDateTimeComponents: DateTimeComponents.time,
        );
      } else {
        await _plugin.cancel(id: _dailyExpenseNotifId);
      }

      if (incEnabled) {
        await _plugin.zonedSchedule(
          id: _dailyIncomeNotifId,
          title: 'Pengingat catat pemasukan',
          body: 'Ada kiriman, gaji, atau pemasukan hari ini? Catat sekarang di Budgetin Aja.',
          scheduledDate: _nextInstanceOfTime(incTime.$1, incTime.$2),
          notificationDetails: _defaultDetails(
            channelId: 'budgetin_daily_income',
            channelName: 'Pengingat Catat Pemasukan',
            channelDesc: 'Pengingat terjadwal untuk mencatat pemasukan',
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          matchDateTimeComponents: DateTimeComponents.time,
        );
      } else {
        await _plugin.cancel(id: _dailyIncomeNotifId);
      }
    } catch (_) {
      // Ignore in unit tests or unsupported platforms.
    }
  }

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

  static Future<bool> isIncomeReminderEnabled() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_incomeReminderEnabledKey) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> setIncomeReminderEnabled(bool enabled) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_incomeReminderEnabledKey, enabled);
    } catch (_) {}
  }

  static Future<(int, int)> getIncomeReminderTime() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final hour = prefs.getInt(_incomeReminderHourKey) ?? 9;
      final minute = prefs.getInt(_incomeReminderMinuteKey) ?? 0;
      return (hour.clamp(0, 23), minute.clamp(0, 59));
    } catch (_) {
      return (9, 0);
    }
  }

  static Future<void> setIncomeReminderTime(int hour, int minute) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_incomeReminderHourKey, hour.clamp(0, 23));
      await prefs.setInt(_incomeReminderMinuteKey, minute.clamp(0, 59));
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
