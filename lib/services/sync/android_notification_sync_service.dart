import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class RawSystemNotification {
  const RawSystemNotification({
    required this.packageName,
    required this.appName,
    required this.title,
    required this.body,
    required this.timestamp,
  });

  final String packageName;
  final String appName;
  final String title;
  final String body;
  final DateTime timestamp;

  String get dedupeSignature =>
      '$packageName|$title|$body|${timestamp.millisecondsSinceEpoch ~/ 2000}';

  factory RawSystemNotification.fromMap(Map<dynamic, dynamic> map) {
    final postTime = (map['postTime'] as num?)?.toInt();
    return RawSystemNotification(
      packageName: (map['packageName'] as String? ?? '').trim(),
      appName: (map['appName'] as String? ?? '').trim(),
      title: (map['title'] as String? ?? '').trim(),
      body: (map['body'] as String? ?? '').trim(),
      timestamp: postTime != null && postTime > 0
          ? DateTime.fromMillisecondsSinceEpoch(postTime)
          : DateTime.now(),
    );
  }
}

class AndroidNotificationSyncService {
  AndroidNotificationSyncService._();

  static const MethodChannel _method =
      MethodChannel('budgetin_aja/notification_listener');
  static const EventChannel _events =
      EventChannel('budgetin_aja/notification_listener_events');

  /// Native OS notification listener is supported only on Android.
  static bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Notification detection feature is explicitly turned off on iOS.
  static bool get isNotificationFeatureDisabledOnPlatform =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  static Future<bool> isPermissionGranted() async {
    if (!isSupported) return false;
    try {
      final granted = await _method.invokeMethod<bool>('isPermissionGranted');
      return granted ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> openSettings() async {
    if (!isSupported) return;
    try {
      await _method.invokeMethod<bool>('openSettings');
    } catch (_) {}
  }

  static Future<void> setListeningEnabled(bool enabled) async {
    if (!isSupported) return;
    try {
      await _method.invokeMethod<bool>('setListeningEnabled', {'enabled': enabled});
    } catch (_) {}
  }

  static Future<List<RawSystemNotification>> drainPending() async {
    if (!isSupported) return const [];
    try {
      final list = await _method.invokeListMethod<dynamic>('drainPending');
      if (list == null) return const [];
      return list
          .whereType<Map<dynamic, dynamic>>()
          .map(RawSystemNotification.fromMap)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  static Stream<RawSystemNotification> events() {
    if (!isSupported) return const Stream.empty();
    return _events
        .receiveBroadcastStream()
        .where((event) => event is Map)
        .map((event) => RawSystemNotification.fromMap(event as Map));
  }
}
