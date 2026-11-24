import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/utils/format.dart';
import '../data/app_database.dart';
import '../data/finance_repository.dart';
import '../data/providers.dart';
import '../data/subscription_repository.dart';
import '../notifications/notification_service.dart';
import 'dashboard_providers.dart';
import 'sync_providers.dart';

enum AppNotificationType { risk, warning, info }

class AppNotificationItem {
  const AppNotificationItem({
    required this.id,
    required this.title,
    required this.message,
    required this.type,
    this.route,
    this.actionLabel,
  });

  final String id;
  final String title;
  final String message;
  final AppNotificationType type;
  final String? route;
  final String? actionLabel;
}

class NotificationController {
  NotificationController(this._ref);

  final Ref _ref;

  Future<void> syncForCurrentUser() async {
    final int? userId = _ref.read(currentUserProvider);
    if (userId == null) return;
    final user = await _ref.read(profileRepositoryProvider).userById(userId);
    await NotificationService.instance
        .setDailyReminder(enabled: user.dailyReminder);
  }

  Future<void> setDailyReminder(bool enabled) async {
    final int? userId = _ref.read(currentUserProvider);
    if (userId == null) return;
    await _ref.read(profileRepositoryProvider).setDailyReminder(userId, enabled);
    await NotificationService.instance.setDailyReminder(enabled: enabled);
  }

  void markAsRead(String id) {
    final Set<String> cur = _ref.read(readNotificationIdsProvider);
    _ref.read(readNotificationIdsProvider.notifier).state = <String>{...cur, id};
  }

  void markAllAsRead() {
    final List<AppNotificationItem> all = _ref.read(appNotificationsProvider);
    final Set<String> cur = _ref.read(readNotificationIdsProvider);
    _ref.read(readNotificationIdsProvider.notifier).state = <String>{
      ...cur,
      ...all.map((AppNotificationItem e) => e.id),
    };
  }
}

final Provider<NotificationController> notificationControllerProvider =
    Provider<NotificationController>((Ref ref) => NotificationController(ref));

final StateProvider<Set<String>> readNotificationIdsProvider =
    StateProvider<Set<String>>((Ref ref) => <String>{});

final Provider<List<AppNotificationItem>> appNotificationsProvider =
    Provider<List<AppNotificationItem>>((Ref ref) {
  final DashboardData? d = ref.watch(dashboardProvider).valueOrNull;
  if (d == null) return const <AppNotificationItem>[];
  final List<PendingTransaction> pending =
      ref.watch(pendingTransactionsProvider);

  final List<AppNotificationItem> list = <AppNotificationItem>[];

  if (pending.isNotEmpty) {
    final String sources =
        pending.map((PendingTransaction p) => p.source).toSet().join(', ');
    list.add(
      AppNotificationItem(
        id: 'pending_detected_${pending.first.id}',
        title: '${pending.length} Transaksi Terdeteksi Otomatis',
        message:
            'Ada transaksi dari $sources sebesar ${Format.rupiah(pending.first.amount)} yang siap ditinjau dan disimpan.',
        type: AppNotificationType.info,
        route: '/sync',
        actionLabel: 'Tinjau & Simpan',
      ),
    );
  }

  for (final AccountWithBalance a in d.lowBalanceAccounts) {
    if (a.isNegative) {
      list.add(
        AppNotificationItem(
          id: 'account_minus_${a.account.id}',
          title: 'Saldo ${a.account.name} Minus',
          message:
              'Saldo akun saat ini ${Format.rupiah(a.balance)}. Pengeluaran melebihi saldo akun. Segera sesuaikan pencatatan atau lakukan top-up.',
          type: AppNotificationType.risk,
          route: '/transactions/accounts',
          actionLabel: 'Kelola Akun',
        ),
      );
    } else if (a.isDepleted) {
      list.add(
        AppNotificationItem(
          id: 'account_depleted_${a.account.id}',
          title: 'Saldo ${a.account.name} Habis',
          message:
              'Saldo akun ${a.account.name} sudah Rp0. Isi saldo sebelum menggunakan akun ini untuk bertransaksi.',
          type: AppNotificationType.warning,
          route: '/transactions/accounts',
          actionLabel: 'Isi Saldo',
        ),
      );
    }
  }

  for (final BudgetProgress b in d.budgets) {
    if (b.budget <= 0) continue;
    if (b.isOver) {
      list.add(
        AppNotificationItem(
          id: 'budget_over_${b.category.id}',
          title: 'Budget ${b.category.name} Melebihi Batas',
          message:
              'Sudah terpakai ${Format.rupiah(b.actual)} dari budget ${Format.rupiah(b.budget)} (${Format.percent(b.percent)}).',
          type: AppNotificationType.risk,
          route: '/budget',
          actionLabel: 'Atur Budget',
        ),
      );
    } else if (b.percent >= 85) {
      list.add(
        AppNotificationItem(
          id: 'budget_near_${b.category.id}',
          title: 'Budget ${b.category.name} Hampir Habis',
          message:
              'Sudah terpakai ${Format.percent(b.percent)} (${Format.rupiah(b.actual)} / ${Format.rupiah(b.budget)}).',
          type: AppNotificationType.warning,
          route: '/budget',
          actionLabel: 'Lihat Budget',
        ),
      );
    }
  }

  if (d.forecast.dailyLimit > 0 && d.todayExpense > d.forecast.dailyLimit) {
    list.add(
      AppNotificationItem(
        id: 'daily_limit_exceeded',
        title: 'Pengeluaran Melebihi Batas Harian',
        message:
            'Pengeluaran hari ini (${Format.rupiah(d.todayExpense)}) melebihi batas harian (${Format.rupiah(d.forecast.dailyLimit)}).',
        type: AppNotificationType.warning,
        route: '/transactions',
        actionLabel: 'Lihat Transaksi',
      ),
    );
  }

  final SubscriptionTier tier = SubscriptionRepository.effectiveTier(d.user);
  if (tier == SubscriptionTier.rejected) {
    list.add(
      AppNotificationItem(
        id: 'sub_rejected_${d.user.id}',
        title: 'Bukti Pembayaran Ditolak',
        message: d.user.rejectionReason ??
            'Silakan unggah ulang bukti transfer yang lebih jelas di halaman Langganan.',
        type: AppNotificationType.risk,
        route: '/subscription',
        actionLabel: 'Unggah Ulang',
      ),
    );
  } else if (tier == SubscriptionTier.premium &&
      d.user.premiumExpiresAt != null) {
    list.add(
      AppNotificationItem(
        id: 'sub_premium_${d.user.id}',
        title: 'Langganan Premium Aktif',
        message:
            'Akses kuota AI 50/hari aktif hingga ${Format.date(d.user.premiumExpiresAt!)}.',
        type: AppNotificationType.info,
        route: '/subscription',
        actionLabel: 'Lihat Paket',
      ),
    );
  }

  final List<PaymentSubmission> allSubs =
      ref.watch(allPaymentSubmissionsProvider).valueOrNull ??
          const <PaymentSubmission>[];
  final int pendingAdminCount = allSubs
      .where((PaymentSubmission s) => s.status == PaymentStatus.pending.value)
      .length;
  if (pendingAdminCount > 0) {
    list.add(
      AppNotificationItem(
        id: 'admin_pending_queue_$pendingAdminCount',
        title: '$pendingAdminCount Bukti Bayar Menunggu Verifikasi Admin',
        message:
            'Ada pengajuan langganan di antrean Panel Verifikasi Admin lokal.',
        type: AppNotificationType.info,
        route: '/admin',
        actionLabel: 'Buka Panel Admin',
      ),
    );
  }

  return list;
});

final Provider<int> unreadNotificationCountProvider = Provider<int>((Ref ref) {
  final List<AppNotificationItem> all = ref.watch(appNotificationsProvider);
  final Set<String> read = ref.watch(readNotificationIdsProvider);
  return all.where((AppNotificationItem n) => !read.contains(n.id)).length;
});
