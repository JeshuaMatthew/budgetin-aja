import 'dart:async';
import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/providers.dart';
import '../services/sync/android_notification_sync_service.dart';
import '../services/sync/notification_parser.dart';

class SyncSettings {
  const SyncSettings({this.enabled = true, this.autoSave = false});

  final bool enabled;
  final bool autoSave;

  SyncSettings copyWith({bool? enabled, bool? autoSave}) => SyncSettings(
        enabled: enabled ?? this.enabled,
        autoSave: autoSave ?? this.autoSave,
      );

  Map<String, dynamic> toJson() => {'enabled': enabled, 'autoSave': autoSave};

  factory SyncSettings.fromJson(Map<String, dynamic> m) => SyncSettings(
        enabled: m['enabled'] as bool? ?? true,
        autoSave: m['autoSave'] as bool? ?? false,
      );
}

class PendingTransactionItem {
  const PendingTransactionItem({
    required this.id,
    required this.source,
    required this.amount,
    required this.type,
    required this.description,
    required this.date,
    this.suggestedAccountId,
    this.suggestedCategoryId,
  });

  final String id;
  final String source;
  final int amount;
  final String type;
  final String description;
  final DateTime date;
  final int? suggestedAccountId;
  final int? suggestedCategoryId;

  Map<String, dynamic> toJson() => {
        'id': id,
        'source': source,
        'amount': amount,
        'type': type,
        'description': description,
        'date': date.toIso8601String(),
        'suggestedAccountId': suggestedAccountId,
        'suggestedCategoryId': suggestedCategoryId,
      };

  factory PendingTransactionItem.fromJson(Map<String, dynamic> m) => PendingTransactionItem(
        id: m['id'] as String,
        source: m['source'] as String,
        amount: (m['amount'] as num).toInt(),
        type: m['type'] as String,
        description: m['description'] as String,
        date: DateTime.tryParse(m['date'] as String? ?? '') ?? DateTime.now(),
        suggestedAccountId: (m['suggestedAccountId'] as num?)?.toInt(),
        suggestedCategoryId: (m['suggestedCategoryId'] as num?)?.toInt(),
      );
}

class SyncSettingsNotifier extends StateNotifier<SyncSettings> {
  SyncSettingsNotifier()
      : super(
          SyncSettings(
            enabled: !AndroidNotificationSyncService.isNotificationFeatureDisabledOnPlatform,
            autoSave: false,
          ),
        ) {
    _load();
  }

  static const String _key = 'budgetin_aja_sync_settings';
  static const String _legacyKey = 'mahasiswaku_sync_settings';

  Future<void> _load() async {
    if (AndroidNotificationSyncService.isNotificationFeatureDisabledOnPlatform) {
      state = const SyncSettings(enabled: false, autoSave: false);
      return;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key) ?? prefs.getString(_legacyKey);
      if (raw != null && raw.isNotEmpty) {
        state = SyncSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      }
      await AndroidNotificationSyncService.setListeningEnabled(state.enabled);
    } catch (_) {}
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, jsonEncode(state.toJson()));
    } catch (_) {}
  }

  Future<void> setEnabled(bool v) async {
    if (AndroidNotificationSyncService.isNotificationFeatureDisabledOnPlatform) {
      return;
    }
    state = state.copyWith(enabled: v);
    await AndroidNotificationSyncService.setListeningEnabled(v);
    await _save();
  }

  Future<void> setAutoSave(bool v) async {
    if (AndroidNotificationSyncService.isNotificationFeatureDisabledOnPlatform) {
      return;
    }
    state = state.copyWith(autoSave: v);
    await _save();
  }
}

class PendingTransactionsNotifier extends StateNotifier<List<PendingTransactionItem>> {
  PendingTransactionsNotifier(this._ref) : super(const []) {
    _load();
  }

  final Ref _ref;
  static const String _key = 'budgetin_aja_pending_transactions';
  static const String _legacyKey = 'mahasiswaku_pending_transactions';

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key) ?? prefs.getString(_legacyKey);
      if (raw != null && raw.isNotEmpty) {
        final list = jsonDecode(raw) as List;
        state = list
            .map((e) => PendingTransactionItem.fromJson(e as Map<String, dynamic>))
            .toList();
      }
    } catch (_) {}
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, jsonEncode(state.map((e) => e.toJson()).toList()));
    } catch (_) {}
  }

  void addFromParsed(ParsedNotification parsed) {
    final userId = _ref.read(currentUserIdProvider);
    if (userId == null) return;
    final accounts = _ref.read(accountsProvider);
    final categories = _ref.read(categoriesProvider);
    final settings = _ref.read(syncSettingsProvider);

    int? matchedAccountId;
    final sourceLower = parsed.sourceApp.toLowerCase();
    for (final a in accounts) {
      if (a.name.toLowerCase().contains(sourceLower)) {
        matchedAccountId = a.id;
        break;
      }
    }
    if (matchedAccountId == null) {
      for (final a in accounts) {
        if (a.type == parsed.suggestedAccountType.code) {
          matchedAccountId = a.id;
          break;
        }
      }
    }
    matchedAccountId ??= accounts.isNotEmpty ? accounts.first.id : null;

    int? matchedCategoryId;
    if (parsed.suggestedCategoryKeyword != null) {
      for (final c in categories) {
        if (c.name.toLowerCase().contains(parsed.suggestedCategoryKeyword!)) {
          matchedCategoryId = c.id;
          break;
        }
      }
    }
    matchedCategoryId ??= categories
        .where((c) => c.type == parsed.type)
        .map((c) => c.id)
        .firstOrNull;

    final item = PendingTransactionItem(
      id: '${DateTime.now().millisecondsSinceEpoch}_${parsed.amount}',
      source: parsed.sourceApp,
      amount: parsed.amount,
      type: parsed.type,
      description: parsed.description,
      date: parsed.timestamp,
      suggestedAccountId: matchedAccountId,
      suggestedCategoryId: matchedCategoryId,
    );

    if (settings.autoSave && matchedAccountId != null && matchedCategoryId != null) {
      _ref.read(financeRepoProvider).addTransaction(
            userId: userId,
            accountId: matchedAccountId,
            categoryId: matchedCategoryId,
            type: item.type,
            amount: item.amount,
            date: item.date,
            description: item.description,
          );
      return;
    }

    state = [item, ...state];
    _save();
  }

  void confirmItem(PendingTransactionItem item) {
    final userId = _ref.read(currentUserIdProvider);
    if (userId == null) return;
    final accounts = _ref.read(accountsProvider);
    final categories = _ref.read(categoriesProvider);

    final accId = item.suggestedAccountId ?? (accounts.isNotEmpty ? accounts.first.id : 0);
    final catId = item.suggestedCategoryId ??
        categories.where((c) => c.type == item.type).map((c) => c.id).firstOrNull ??
        0;
    if (accId == 0 || catId == 0) return;

    _ref.read(financeRepoProvider).addTransaction(
          userId: userId,
          accountId: accId,
          categoryId: catId,
          type: item.type,
          amount: item.amount,
          date: item.date,
          description: item.description,
        );

    state = state.where((t) => t.id != item.id).toList();
    _save();
  }

  void dismissItem(String id) {
    state = state.where((t) => t.id != id).toList();
    _save();
  }

  void clearAll() {
    state = const [];
    _save();
  }
}

class AndroidNotificationBridgeState {
  const AndroidNotificationBridgeState({
    this.isSupported = false,
    this.permissionGranted = false,
    this.initialized = false,
  });

  final bool isSupported;
  final bool permissionGranted;
  final bool initialized;

  AndroidNotificationBridgeState copyWith({
    bool? isSupported,
    bool? permissionGranted,
    bool? initialized,
  }) {
    return AndroidNotificationBridgeState(
      isSupported: isSupported ?? this.isSupported,
      permissionGranted: permissionGranted ?? this.permissionGranted,
      initialized: initialized ?? this.initialized,
    );
  }
}

class AndroidNotificationBridgeNotifier
    extends StateNotifier<AndroidNotificationBridgeState> {
  AndroidNotificationBridgeNotifier(this._ref)
      : super(
          AndroidNotificationBridgeState(
            isSupported: AndroidNotificationSyncService.isSupported,
          ),
        );

  final Ref _ref;
  StreamSubscription<RawSystemNotification>? _sub;
  final Set<String> _recentSignatures = <String>{};

  Future<void> initialize() async {
    if (!AndroidNotificationSyncService.isSupported) {
      state = state.copyWith(isSupported: false, permissionGranted: false, initialized: true);
      return;
    }
    try {
      if (!state.initialized) {
        _sub ??= AndroidNotificationSyncService.events().listen(
          _handleRawNotification,
          onError: (_, __) {},
        );
      }
      await refreshAndDrain();
    } catch (_) {
      if (mounted) {
        state = state.copyWith(initialized: true);
      }
    }
  }

  Future<void> refreshAndDrain() async {
    if (!AndroidNotificationSyncService.isSupported) return;
    final granted = await AndroidNotificationSyncService.isPermissionGranted();
    if (!mounted) return;
    state = state.copyWith(
      isSupported: true,
      permissionGranted: granted,
      initialized: true,
    );
    if (!granted) return;

    final userId = _ref.read(currentUserIdProvider);
    if (userId == null) return;

    final pending = await AndroidNotificationSyncService.drainPending();
    for (final raw in pending) {
      _handleRawNotification(raw);
    }
  }

  Future<void> openSettings() => AndroidNotificationSyncService.openSettings();

  void _handleRawNotification(RawSystemNotification raw) {
    final settings = _ref.read(syncSettingsProvider);
    if (!settings.enabled) return;
    final userId = _ref.read(currentUserIdProvider);
    if (userId == null) return;

    final sig = raw.dedupeSignature;
    if (_recentSignatures.contains(sig)) return;
    _recentSignatures.add(sig);
    if (_recentSignatures.length > 100) {
      _recentSignatures.remove(_recentSignatures.first);
    }

    final parsed = NotificationParser.parseSystemNotification(
      packageName: raw.packageName,
      appName: raw.appName,
      title: raw.title,
      body: raw.body,
      timestamp: raw.timestamp,
    );
    if (parsed == null) return;

    _ref.read(pendingTransactionsProvider.notifier).addFromParsed(parsed);
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}

final syncSettingsProvider = StateNotifierProvider<SyncSettingsNotifier, SyncSettings>(
  (ref) => SyncSettingsNotifier(),
);

final pendingTransactionsProvider =
    StateNotifierProvider<PendingTransactionsNotifier, List<PendingTransactionItem>>(
  (ref) => PendingTransactionsNotifier(ref),
);

final androidNotificationBridgeProvider = StateNotifierProvider<
    AndroidNotificationBridgeNotifier, AndroidNotificationBridgeState>(
  (ref) => AndroidNotificationBridgeNotifier(ref),
);
