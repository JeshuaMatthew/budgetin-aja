import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/utils/format.dart';
import '../data/app_database.dart';
import '../data/providers.dart';
import '../data/subscription_repository.dart';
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

final readNotificationIdsProvider = StateProvider<Set<String>>((ref) => <String>{});
final budgetWarningEnabledProvider = StateProvider<bool>((ref) => true);

final appNotificationsProvider = Provider<List<AppNotificationItem>>((ref) {
  final dashboard = ref.watch(dashboardProvider);
  if (dashboard == null) return const [];
  final pendingTx = ref.watch(pendingTransactionsProvider);
  final allSubmissions = ref.watch(allSubmissionsProvider);
  final transactions = ref.watch(transactionsProvider);
  final cloud = ref.watch(firebaseSyncProvider);
  final budgetWarningEnabled = ref.watch(budgetWarningEnabledProvider);

  final list = <AppNotificationItem>[];
  final now = DateTime.now();

  if (dashboard.user.dailyReminder) {
    final nowMinutes = now.hour * 60 + now.minute;
    final scheduledMinutes =
        dashboard.user.reminderHour * 60 + dashboard.user.reminderMinute;
    final hasTxToday = transactions.any(
      (t) =>
          t.transactionDate.year == now.year &&
          t.transactionDate.month == now.month &&
          t.transactionDate.day == now.day,
    );
    if (nowMinutes >= scheduledMinutes && !hasTxToday) {
      final hh = dashboard.user.reminderHour.toString().padLeft(2, '0');
      final mm = dashboard.user.reminderMinute.toString().padLeft(2, '0');
      list.add(
        AppNotificationItem(
          id: 'daily_reminder_${now.year}_${now.month}_${now.day}',
          title: 'Sudah catat jajan hari ini?',
          message:
              'Pengingat jam $hh:$mm — kamu belum catat transaksi hari ini. Yuk catat sebentar biar hitungan harianmu pas!',
          type: AppNotificationType.info,
          route: '/transactions',
          actionLabel: 'Catat Sekarang',
        ),
      );
    }
  }

  if (pendingTx.isNotEmpty) {
    final sources = pendingTx.map((p) => p.source).toSet().join(', ');
    list.add(
      AppNotificationItem(
        id: 'pending_detected_${pendingTx.first.id}',
        title: '${pendingTx.length} Transaksi Siap Disimpan',
        message:
            'Ada catatan dari $sources sebesar ${Format.rupiah(pendingTx.first.amount)} yang bisa langsung kamu cek.',
        type: AppNotificationType.info,
        route: '/sync',
        actionLabel: 'Cek Sekarang',
      ),
    );
  }

  for (final a in dashboard.lowBalanceAccounts) {
    if (a.isNegative) {
      list.add(
        AppNotificationItem(
          id: 'account_minus_${a.account.id}',
          title: 'Saldo ${a.account.name} Minus',
          message:
              'Saldo sekarang ${Format.rupiah(a.balance)}. Pengeluaranmu kelewat batas saldo. Cek lagi catatannya atau isi saldo ya.',
          type: AppNotificationType.risk,
          route: '/transactions/accounts',
          actionLabel: 'Cek Dompet',
        ),
      );
    } else if (a.isDepleted) {
      list.add(
        AppNotificationItem(
          id: 'account_depleted_${a.account.id}',
          title: 'Saldo ${a.account.name} Kosong',
          message:
              'Saldo ${a.account.name} sekarang Rp0. Isi saldo dulu kalau mau dipakai transaksi lagi.',
          type: AppNotificationType.warning,
          route: '/transactions/accounts',
          actionLabel: 'Isi Saldo',
        ),
      );
    }
  }

  if (budgetWarningEnabled) {
    for (final b in dashboard.budgets) {
      if (b.budget <= 0) continue;
      if (b.isOver) {
        list.add(
          AppNotificationItem(
            id: 'budget_over_${b.category.id}',
            title: 'Budget ${b.category.name} Sudah Kelewat',
            message:
                'Udah kepakai ${Format.rupiah(b.actual)} dari jatah ${Format.rupiah(b.budget)} (${Format.percent(b.percent)}).',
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
                'Udah kepakai ${Format.percent(b.percent)} (${Format.rupiah(b.actual)} / ${Format.rupiah(b.budget)}).',
            type: AppNotificationType.warning,
            route: '/budget',
            actionLabel: 'Lihat Budget',
          ),
        );
      }
    }
  }

  if (dashboard.forecast.dailyLimit > 0 &&
      dashboard.todayExpense > dashboard.forecast.dailyLimit) {
    list.add(
      AppNotificationItem(
        id: 'daily_limit_exceeded',
        title: 'Belanja Hari Ini Lewat Batas Aman',
        message:
            'Hari ini kamu keluar ${Format.rupiah(dashboard.todayExpense)}, melebihi batas aman ${Format.rupiah(dashboard.forecast.dailyLimit)}.',
        type: AppNotificationType.warning,
        route: '/transactions',
        actionLabel: 'Lihat Catatan',
      ),
    );
  }

  final tier = SubscriptionRepository.effectiveTier(dashboard.user);
  if (tier == SubscriptionTier.pending) {
    list.add(
      AppNotificationItem(
        id: 'sub_pending_${dashboard.user.id}',
        title: 'Bukti Bayarmu Lagi Dicek',
        message: 'Admin lagi memeriksa bukti transfermu, tunggu sebentar ya.',
        type: AppNotificationType.info,
        route: '/subscription',
        actionLabel: 'Lihat Status',
      ),
    );
  } else if (tier == SubscriptionTier.rejected) {
    list.add(
      AppNotificationItem(
        id: 'sub_rejected_${dashboard.user.id}',
        title: 'Bukti Pembayaran Belum Cocok',
        message: dashboard.user.rejectionReason ??
            'Yuk kirim ulang foto bukti transfer yang lebih jelas di halaman Paket.',
        type: AppNotificationType.risk,
        route: '/subscription',
        actionLabel: 'Kirim Ulang',
      ),
    );
  } else if (tier == SubscriptionTier.premium && dashboard.user.premiumExpiresAt != null) {
    list.add(
      AppNotificationItem(
        id: 'sub_premium_${dashboard.user.id}',
        title: 'Paket Premiummu Aktif',
        message:
            'Nikmati batas catat struk & suara 50 kali/hari sampai ${Format.date(dashboard.user.premiumExpiresAt!)}.',
        type: AppNotificationType.info,
        route: '/subscription',
        actionLabel: 'Lihat Paket',
      ),
    );
  }

  final canSeeAdminQueue = !cloud.isSignedIn || cloud.isFirebaseAdmin;
  final pendingAdminCount =
      allSubmissions.where((s) => s.status == PaymentStatus.pending.code).length;
  if (canSeeAdminQueue && pendingAdminCount > 0) {
    list.add(
      AppNotificationItem(
        id: 'admin_pending_queue_$pendingAdminCount',
        title: '$pendingAdminCount Bukti Bayar Menunggu Dicek',
        message: 'Ada bukti transfer baru yang menunggu dicek di halaman verifikasi admin.',
        type: AppNotificationType.info,
        route: '/admin',
        actionLabel: 'Buka Verifikasi',
      ),
    );
  }

  return list;
});

final unreadNotificationCountProvider = Provider<int>((ref) {
  final items = ref.watch(appNotificationsProvider);
  final readIds = ref.watch(readNotificationIdsProvider);
  return items.where((n) => !readIds.contains(n.id)).length;
});
