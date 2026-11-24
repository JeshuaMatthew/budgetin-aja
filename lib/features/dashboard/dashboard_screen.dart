import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/charts.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/transaction_tiles.dart';
import '../../data/app_database.dart';
import '../../data/providers.dart';
import '../../data/subscription_repository.dart';
import '../../domain/forecast.dart';
import '../../domain/insight.dart';
import '../../state/dashboard_providers.dart';
import '../../state/notification_providers.dart';
import '../../state/privacy_providers.dart';
import '../../state/sync_providers.dart';
import '../accounts/accounts_screen.dart';
import '../ai_entry/receipt_scan_sheet.dart';
import '../ai_entry/voice_entry_sheet.dart';
import '../transactions/transaction_sheet.dart';
import 'notification_sheet.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  int? _selectedCategoryId;

  @override
  Widget build(BuildContext context) {
    final AsyncValue<DashboardData?> dash = ref.watch(dashboardProvider);

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showTransactionSheet(context),
        icon: const Icon(Icons.add),
        label: const Text('Catat'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        child: dash.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (Object e, StackTrace _) => Padding(
            padding: const EdgeInsets.all(20),
            child: EmptyState(
              title: 'Dashboard belum bisa dimuat',
              message: 'Terjadi kesalahan saat membaca data.',
              actionLabel: 'Coba lagi',
              onAction: () => ref.invalidate(dashboardProvider),
            ),
          ),
          data: (DashboardData? d) {
            if (d == null) return const SizedBox.shrink();
            return _buildBody(context, d);
          },
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, DashboardData d) {
    final bool hidden = ref.watch(hideBalanceProvider);
    final int unread = ref.watch(unreadNotificationCountProvider);
    final List<PendingTransaction> pending =
        ref.watch(pendingTransactionsProvider);
    final List<Category> categories =
        ref.watch(categoriesProvider).valueOrNull ?? const <Category>[];
    final List<Account> accounts =
        ref.watch(accountsProvider).valueOrNull ?? const <Account>[];
    final Map<int, Category> catById = <int, Category>{
      for (final Category c in categories) c.id: c,
    };
    final Map<int, String> accNames = <int, String>{
      for (final Account a in accounts) a.id: a.name,
    };

    final Color statusColor = switch (d.forecast.status) {
      HealthStatus.safe => AppColors.safe,
      HealthStatus.attention => AppColors.warning,
      HealthStatus.risk => AppColors.risk,
    };
    final Color statusSoft = switch (d.forecast.status) {
      HealthStatus.safe => AppColors.safeSoft,
      HealthStatus.attention => AppColors.warningSoft,
      HealthStatus.risk => AppColors.riskSoft,
    };

    final List<({int id, String label, int amount, Color color})> segments =
        <({int id, String label, int amount, Color color})>[
      for (final item in d.byCategory)
        (
          id: item.category.id,
          label: item.category.name,
          amount: item.amount,
          color: AppColors.colorAt(item.category.colorIndex),
        ),
    ];

    final selectedSlice = _selectedCategoryId == null
        ? null
        : d.byCategory
            .where((e) => e.category.id == _selectedCategoryId)
            .firstOrNull;

    final String greeting = () {
      final int h = DateTime.now().hour;
      if (h < 11) return 'Selamat pagi';
      if (h < 15) return 'Selamat siang';
      if (h < 19) return 'Selamat sore';
      return 'Selamat malam';
    }();

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 110),
      children: [
        // Top greeting + Bell
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$greeting, ${d.user.name.split(' ').first}',
                    style: const TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                      letterSpacing: -0.35,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Budgetin Aja · ${Format.monthYear(DateTime.now())}',
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            InkWell(
              onTap: () => context.push('/subscription'),
              borderRadius: BorderRadius.circular(999),
              child: StatusBadge(
                label: SubscriptionRepository.effectiveTier(d.user).label,
                color: SubscriptionRepository.hasPremiumAccess(d.user)
                    ? AppColors.safe
                    : AppColors.primary,
                softColor: SubscriptionRepository.hasPremiumAccess(d.user)
                    ? AppColors.safeSoft
                    : AppColors.primarySoft,
              ),
            ),
            const SizedBox(width: 4),
            Stack(
              children: [
                IconButton(
                  onPressed: () => showNotificationSheet(context),
                  icon: const Icon(Icons.notifications_outlined),
                ),
                if (unread > 0)
                  Positioned(
                    right: 6,
                    top: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.risk,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '$unread',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 14),

        // Hero Balance Card
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Text(
                    'Total saldo',
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.white70,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: () =>
                        ref.read(hideBalanceProvider.notifier).toggle(),
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      hidden
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                hidden ? 'Rp •••••••' : Format.rupiah(d.balance),
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  letterSpacing: -0.6,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _HeroStat(
                      label: 'Pemasukan',
                      value: hidden ? '••••' : Format.rupiah(d.income),
                      icon: Icons.arrow_downward_rounded,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _HeroStat(
                      label: 'Pengeluaran',
                      value: hidden ? '••••' : Format.rupiah(d.expense),
                      icon: Icons.arrow_upward_rounded,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        // Low balance alert
        if (d.lowBalanceAccounts.isNotEmpty) ...[
          const SizedBox(height: 12),
          AppCard(
            color: AppColors.riskSoft,
            borderColor: AppColors.risk.withValues(alpha: 0.35),
            onTap: () => context.go('/transactions/accounts'),
            child: Row(
              children: [
                const Icon(Icons.warning_amber_rounded, color: AppColors.risk),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Ada ${d.lowBalanceAccounts.length} akun dengan saldo habis atau minus. Ketuk untuk kelola.',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: AppColors.risk),
              ],
            ),
          ),
        ],

        // Pending detected transactions banner
        if (pending.isNotEmpty) ...[
          const SizedBox(height: 12),
          AppCard(
            color: AppColors.primarySoft,
            borderColor: AppColors.primary.withValues(alpha: 0.3),
            onTap: () => context.push('/sync'),
            child: Row(
              children: [
                const Icon(Icons.bolt_rounded, color: AppColors.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${pending.length} transaksi terdeteksi otomatis siap ditinjau.',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: AppColors.primary),
              ],
            ),
          ),
        ],

        // Daily limit + Health Forecast
        const SizedBox(height: 14),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Batas harian',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          hidden
                              ? 'Rp •••••'
                              : Format.rupiah(d.forecast.dailyLimit),
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  StatusBadge(
                    label: d.forecast.status.label,
                    color: statusColor,
                    softColor: statusSoft,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                d.forecast.willRunOut && d.forecast.runOutDate != null
                    ? 'Saldo diperkirakan habis pada ${Format.date(d.forecast.runOutDate!)}. Kurangi pengeluaran sekitar ${Format.rupiah(d.forecast.suggestedReduction)}/hari.'
                    : 'Proyeksi saldo akhir bulan: ${hidden ? '••••' : Format.rupiah(d.forecast.projectedEndBalance)} (${d.forecast.remainingDays} hari tersisa).',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 12),
              LabeledProgress(
                percent: d.forecast.dailyLimit == 0
                    ? 0
                    : (d.todayExpense / d.forecast.dailyLimit) * 100,
                color: d.todayExpense > d.forecast.dailyLimit
                    ? AppColors.warning
                    : AppColors.primary,
              ),
              const SizedBox(height: 6),
              Text(
                'Terpakai hari ini: ${hidden ? '••••' : Format.rupiah(d.todayExpense)}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textTertiary,
                ),
              ),
            ],
          ),
        ),

        // Quick Actions
        SectionHeader(
          title: 'Catat cepat & dompet',
          actionLabel:
              'Kuota AI ${SubscriptionRepository.remainingQuotaToday(d.user)}/${SubscriptionRepository.dailyQuotaLimit(d.user)}',
          onAction: () => context.push('/subscription'),
        ),
        Row(
          children: [
            Expanded(
              child: AppCard(
                color: AppColors.primarySoft,
                borderColor: AppColors.primary.withValues(alpha: 0.25),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                onTap: () => startReceiptScanFlow(context, ref),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.document_scanner_outlined,
                      size: 18,
                      color: AppColors.primary,
                    ),
                    SizedBox(width: 8),
                    Text(
                      'Pindai Struk',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AppCard(
                color: AppColors.primarySoft,
                borderColor: AppColors.primary.withValues(alpha: 0.25),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                onTap: () => startVoiceEntryFlow(context, ref),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.mic_none_rounded,
                      size: 18,
                      color: AppColors.primary,
                    ),
                    SizedBox(width: 8),
                    Text(
                      'Catat Suara',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: AppCard(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                onTap: () => showAccountSheet(context),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.account_balance_wallet_outlined,
                      size: 18,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Akun (${d.accountCount})',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AppCard(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                onTap: () => context.push('/sync'),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.sync_rounded, size: 18, color: AppColors.primary),
                    SizedBox(width: 8),
                    Text(
                      'Sinkronisasi',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),

        // Cash Flow 30 hari
        const SectionHeader(title: 'Arus kas 30 hari'),
        AppCard(
          child: CashFlowChart(points: d.dailyFlow, height: 190),
        ),

        // Category Donut
        SectionHeader(
          title: 'Pengeluaran per kategori',
          actionLabel: 'Analytics',
          onAction: () => context.go('/analytics'),
        ),
        AppCard(
          child: Column(
            children: [
              CategoryDonutChart(
                segments: segments,
                total: d.expense,
                selectedId: _selectedCategoryId,
                centerTitle:
                    selectedSlice != null ? selectedSlice.category.name : 'Total',
                centerValue: selectedSlice != null
                    ? Format.rupiah(selectedSlice.amount)
                    : Format.rupiah(d.expense),
                onSegmentSelected: (int id) {
                  setState(() {
                    _selectedCategoryId =
                        _selectedCategoryId == id ? null : id;
                  });
                },
              ),
              if (selectedSlice != null) ...[
                const Divider(height: 22),
                TextButton(
                  onPressed: () => context.go('/transactions'),
                  child: const Text('Lihat transaksi'),
                ),
              ],
            ],
          ),
        ),

        // Budgets
        SectionHeader(
          title: 'Pemakaian budget',
          actionLabel: 'Atur',
          onAction: () => context.go('/budget'),
        ),
        if (d.budgets.isEmpty)
          AppCard(
            onTap: () => context.go('/budget'),
            child: const Text(
              'Belum ada budget bulan ini. Ketuk untuk mengatur alokasi budget.',
              style: TextStyle(fontSize: 13.5, color: AppColors.textSecondary),
            ),
          )
        else
          AppCard(
            child: Column(
              children: [
                for (final BudgetProgress b in d.budgets)
                  BudgetVsActualBar(
                    label: b.category.name,
                    budget: b.budget,
                    actual: b.actual,
                    color: AppColors.colorAt(b.category.colorIndex),
                  ),
              ],
            ),
          ),

        // Insights
        const SectionHeader(title: 'Insight untukmu'),
        for (final Insight ins in d.insights)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: AppCard(
              color: ins.severity == InsightSeverity.warning
                  ? AppColors.warningSoft
                  : ins.severity == InsightSeverity.positive
                      ? AppColors.safeSoft
                      : AppColors.surface,
              onTap: ins.actionPayload == null
                  ? null
                  : () {
                      switch (ins.actionPayload) {
                        case 'accounts':
                          context.go('/transactions/accounts');
                        case 'budget':
                          context.go('/budget');
                        case 'analytics':
                          context.go('/analytics');
                        case 'transactions':
                          context.go('/transactions');
                        case 'add':
                          showTransactionSheet(context);
                      }
                    },
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    ins.severity == InsightSeverity.warning
                        ? Icons.lightbulb_outline_rounded
                        : ins.severity == InsightSeverity.positive
                            ? Icons.trending_down_rounded
                            : Icons.info_outline_rounded,
                    color: ins.severity == InsightSeverity.warning
                        ? AppColors.warning
                        : ins.severity == InsightSeverity.positive
                            ? AppColors.safe
                            : AppColors.primary,
                    size: 20,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          ins.title,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          ins.body,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

        // Recent transactions
        SectionHeader(
          title: 'Transaksi terbaru',
          actionLabel: 'Semua',
          onAction: () => context.go('/transactions'),
        ),
        if (d.recent.isEmpty)
          EmptyState(
            title: 'Belum ada transaksi',
            message: 'Catat pengeluaran atau pemasukan pertamamu sekarang.',
            actionLabel: 'Catat transaksi',
            onAction: () => showTransactionSheet(context),
          )
        else
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Column(
              children: [
                for (final Transaction t in d.recent)
                  TransactionTile(
                    transaction: t,
                    category: catById[t.categoryId],
                    accountName: accNames[t.accountId],
                    onTap: () => showTransactionSheet(context, edit: t),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: Colors.white),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(fontSize: 11, color: Colors.white70),
                ),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
