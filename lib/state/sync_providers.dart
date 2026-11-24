import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/app_database.dart';
import '../data/providers.dart';
import '../services/sync/notification_parser.dart';

class SyncSettings {
  const SyncSettings({
    this.enabled = true,
    this.autoSave = false,
  });

  final bool enabled;
  final bool autoSave;

  SyncSettings copyWith({bool? enabled, bool? autoSave}) => SyncSettings(
        enabled: enabled ?? this.enabled,
        autoSave: autoSave ?? this.autoSave,
      );
}

class SyncSettingsNotifier extends StateNotifier<SyncSettings> {
  SyncSettingsNotifier() : super(const SyncSettings()) {
    _load();
  }

  static const String _key = 'mahasiswaku_sync_settings';

  Future<void> _load() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? raw = prefs.getString(_key);
      if (raw == null) return;
      final Map<String, dynamic> j = jsonDecode(raw) as Map<String, dynamic>;
      state = SyncSettings(
        enabled: j['enabled'] as bool? ?? true,
        autoSave: j['autoSave'] as bool? ?? false,
      );
    } catch (_) {
      // ignore
    }
  }

  Future<void> setEnabled(bool v) async {
    state = state.copyWith(enabled: v);
    await _save();
  }

  Future<void> setAutoSave(bool v) async {
    state = state.copyWith(autoSave: v);
    await _save();
  }

  Future<void> _save() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _key,
        jsonEncode(<String, dynamic>{
          'enabled': state.enabled,
          'autoSave': state.autoSave,
        }),
      );
    } catch (_) {
      // ignore
    }
  }
}

final StateNotifierProvider<SyncSettingsNotifier, SyncSettings>
    syncSettingsProvider =
    StateNotifierProvider<SyncSettingsNotifier, SyncSettings>(
  (Ref ref) => SyncSettingsNotifier(),
);

class PendingTransaction {
  const PendingTransaction({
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
  final TxType type;
  final String description;
  final DateTime date;
  final int? suggestedAccountId;
  final int? suggestedCategoryId;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'source': source,
        'amount': amount,
        'type': type.value,
        'description': description,
        'date': date.toIso8601String(),
        'suggestedAccountId': suggestedAccountId,
        'suggestedCategoryId': suggestedCategoryId,
      };

  factory PendingTransaction.fromJson(Map<String, dynamic> j) =>
      PendingTransaction(
        id: j['id'] as String,
        source: j['source'] as String,
        amount: j['amount'] as int,
        type: TxType.fromValue(j['type'] as String),
        description: j['description'] as String,
        date: DateTime.parse(j['date'] as String),
        suggestedAccountId: j['suggestedAccountId'] as int?,
        suggestedCategoryId: j['suggestedCategoryId'] as int?,
      );
}

class PendingTransactionsNotifier
    extends StateNotifier<List<PendingTransaction>> {
  PendingTransactionsNotifier(this._ref) : super(const <PendingTransaction>[]) {
    _load();
  }

  final Ref _ref;
  static const String _key = 'mahasiswaku_pending_transactions';

  Future<void> _load() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? raw = prefs.getString(_key);
      if (raw == null) return;
      final List<dynamic> list = jsonDecode(raw) as List<dynamic>;
      state = list
          .map((e) => PendingTransaction.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      // ignore
    }
  }

  Future<void> _persist() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _key,
        jsonEncode(state.map((PendingTransaction e) => e.toJson()).toList()),
      );
    } catch (_) {
      // ignore
    }
  }

  Future<void> addParsedNotification(ParsedNotification parsed) async {
    final List<Account> accounts =
        _ref.read(accountsProvider).valueOrNull ?? const <Account>[];
    final List<Category> categories =
        _ref.read(categoriesProvider).valueOrNull ?? const <Category>[];

    int? matchedAccountId;
    for (final Account a in accounts) {
      if (a.type == parsed.suggestedAccountType.value) {
        matchedAccountId = a.id;
        break;
      }
    }
    matchedAccountId ??= accounts.isNotEmpty ? accounts.first.id : null;

    int? matchedCategoryId;
    if (parsed.suggestedCategoryKeyword != null) {
      for (final Category c in categories) {
        if (c.name.toLowerCase().contains(parsed.suggestedCategoryKeyword!)) {
          matchedCategoryId = c.id;
          break;
        }
      }
    }
    matchedCategoryId ??= categories
        .where((Category c) => c.type == parsed.type.value)
        .firstOrNull
        ?.id;

    final PendingTransaction item = PendingTransaction(
      id: '${DateTime.now().millisecondsSinceEpoch}_${parsed.amount}',
      source: parsed.sourceApp,
      amount: parsed.amount,
      type: parsed.type,
      description: parsed.description,
      date: parsed.timestamp,
      suggestedAccountId: matchedAccountId,
      suggestedCategoryId: matchedCategoryId,
    );

    final SyncSettings settings = _ref.read(syncSettingsProvider);
    final int? userId = _ref.read(currentUserProvider);
    if (settings.autoSave &&
        userId != null &&
        matchedAccountId != null &&
        matchedCategoryId != null) {
      await _ref.read(financeRepositoryProvider).addTransaction(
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

    state = <PendingTransaction>[item, ...state];
    await _persist();
  }

  Future<void> confirmAndSave(
    PendingTransaction item, {
    int? accountId,
    int? categoryId,
    String? note,
  }) async {
    final int? userId = _ref.read(currentUserProvider);
    if (userId == null) return;

    final List<Account> accounts =
        _ref.read(accountsProvider).valueOrNull ?? const <Account>[];
    final List<Category> categories =
        _ref.read(categoriesProvider).valueOrNull ?? const <Category>[];

    final int accId = accountId ??
        item.suggestedAccountId ??
        (accounts.isNotEmpty ? accounts.first.id : 0);
    final int catId = categoryId ??
        item.suggestedCategoryId ??
        categories
            .where((Category c) => c.type == item.type.value)
            .firstOrNull
            ?.id ??
        0;
    if (accId == 0 || catId == 0) return;

    await _ref.read(financeRepositoryProvider).addTransaction(
          userId: userId,
          accountId: accId,
          categoryId: catId,
          type: item.type,
          amount: item.amount,
          date: item.date,
          description: note ?? item.description,
        );

    state = state.where((PendingTransaction t) => t.id != item.id).toList();
    await _persist();
  }

  Future<void> dismiss(String id) async {
    state = state.where((PendingTransaction t) => t.id != id).toList();
    await _persist();
  }

  Future<void> clearAll() async {
    state = const <PendingTransaction>[];
    await _persist();
  }
}

final StateNotifierProvider<PendingTransactionsNotifier,
    List<PendingTransaction>> pendingTransactionsProvider =
    StateNotifierProvider<PendingTransactionsNotifier,
        List<PendingTransaction>>(
  (Ref ref) => PendingTransactionsNotifier(ref),
);
