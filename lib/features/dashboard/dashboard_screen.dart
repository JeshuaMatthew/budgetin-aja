import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/charts.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/expressive_shapes.dart';
import '../../core/widgets/transaction_tiles.dart';
import '../../data/app_database.dart';
import '../../data/providers.dart';
import '../../data/subscription_repository.dart';
import '../../domain/forecast.dart';
import '../../domain/insight.dart';
import '../../notifications/notification_service.dart';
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
  int? _selectedCatId;
  bool _reminderDismissedToday = false;

  @override
  void initState() {
    super.initState();
    _loadReminderDismissed();
  }

  Future<void> _loadReminderDismissed() async {
    final dismissed = await NotificationService.isReminderDismissedToday();
    if (!mounted) return;
    setState(() => _reminderDismissedToday = dismissed);
  }

  String _greetingByHour() {
    final h = DateTime.now().hour;
    if (h < 11) return 'Selamat pagi';
    if (h < 15) return 'Selamat siang';
    if (h < 19) return 'Selamat sore';
    return 'Selamat malam';
  }

  (Color, Color) _tierColors(SubscriptionTier tier) {
    switch (tier) {
      case SubscriptionTier.premium:
        return (AppColors.income, AppColors.incomeSoft);
      case SubscriptionTier.trial:
        return (AppColors.primary, AppColors.primarySoft);
      case SubscriptionTier.pending:
        return (AppColors.warning, AppColors.warningSoft);
      case SubscriptionTier.rejected:
        return (AppColors.risk, AppColors.riskSoft);
      case SubscriptionTier.free:
        return (AppColors.textSecondary, AppColors.surfaceMuted);
    }
  }

  (Color, Color) _forecastColors(HealthStatus status) {
    switch (status) {
      case HealthStatus.safe:
        return (AppColors.safe, AppColors.safeSoft);
      case HealthStatus.attention:
        return (AppColors.warning, AppColors.warningSoft);
      case HealthStatus.risk:
        return (AppColors.risk, AppColors.riskSoft);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dashboard = ref.watch(dashboardProvider);
    if (dashboard == null) {
      return const Center(child: ExpressiveLoadingIndicator());
    }

    final categories = ref.watch(categoriesProvider);
    final accounts = ref.watch(accountsProvider);
    final transactions = ref.watch(transactionsProvider);
    final hideBalance = ref.watch(hideBalanceProvider);
    final pendingTx = ref.watch(pendingTransactionsProvider);
    final unreadCount = ref.watch(unreadNotificationCountProvider);

    final user = dashboard.user;
    final firstName = user.name.trim().split(RegExp(r'\s+')).firstOrNull ?? 'Teman';
    final tier = SubscriptionRepository.effectiveTier(user);
    final (tierColor, tierSoft) = _tierColors(tier);
    final remainingQuota = SubscriptionRepository.remainingQuotaToday(user);
    final quotaLimit = SubscriptionRepository.dailyQuotaLimit(user);
    final (forecastColor, forecastSoft) = _forecastColors(dashboard.forecast.status);
    final hasCloudSync =
        SubscriptionRepository.hasPremiumAccess(user) && user.isFirebaseBacked;

    final now = DateTime.now();
    final hasTxToday = transactions.any(
      (t) =>
          t.transactionDate.year == now.year &&
          t.transactionDate.month == now.month &&
          t.transactionDate.day == now.day,
    );
    final nowMinutes = now.hour * 60 + now.minute;
    final scheduledMinutes = user.reminderHour * 60 + user.reminderMinute;
    final showDailyReminderBanner = user.dailyReminder &&
        !_reminderDismissedToday &&
        !hasTxToday &&
        nowMinutes >= scheduledMinutes;

    final dailyPct = dashboard.forecast.dailyLimit <= 0
        ? 0.0
        : (dashboard.todayExpense / dashboard.forecast.dailyLimit) * 100;
    final dailyBarColor = dailyPct > 100
        ? AppColors.expense
        : dailyPct > 80
            ? AppColors.warning
            : AppColors.income;

    final catMap = {for (final c in categories) c.id: c};
    final accMap = {for (final a in accounts) a.id: a.name};

    final activeSlice = _selectedCatId != null
        ? dashboard.byCategory.where((s) => s.category.id == _selectedCatId).firstOrNull
        : null;

    return Scaffold(
      backgroundColor: AppColors.background,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => TransactionSheet.show(context, initialType: TxType.expense),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Catat'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 98),
        children: [
          // Top Greeting Header
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${_greetingByHour()}, $firstName',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 27,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                        letterSpacing: -0.8,
                        height: 1.12,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${Format.monthYear(DateTime.now())} · ${dashboard.accountCount} dompet${hasCloudSync ? ' · Tersinkron di Cloud' : ''}',
                      style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
              StatusBadge(
                label: tier.label,
                color: tierColor,
                softColor: tierSoft,
                onTap: () => context.push('/subscription'),
              ),
              const SizedBox(width: 8),
              Stack(
                clipBehavior: Clip.none,
                children: [
                  IconButton.filledTonal(
                    onPressed: () => NotificationSheet.show(context),
                    tooltip: 'Notifikasi',
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.surface,
                      foregroundColor: AppColors.textPrimary,
                      minimumSize: const Size(46, 46),
                    ),
                    icon: const Icon(Icons.notifications_outlined, size: 22),
                  ),
                  if (unreadCount > 0)
                    Positioned(
                      top: -2,
                      right: -2,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                        constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                        decoration: const BoxDecoration(
                          color: AppColors.expense,
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          unreadCount > 9 ? '9+' : '$unreadCount',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 18),

          // M3 Expressive Hero Balance Surface
          Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.primary, AppColors.tertiary],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(32),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x362855FF),
                  blurRadius: 28,
                  offset: Offset(0, 12),
                ),
              ],
            ),
            child: Stack(
              children: [
                Positioned(
                  right: -34,
                  top: -34,
                  child: ExpressiveScallopDecor(
                    size: 164,
                    lobes: 8,
                    depth: 0.11,
                    color: Colors.white.withAlpha(24),
                  ),
                ),
                Positioned(
                  right: 42,
                  bottom: -52,
                  child: ExpressiveScallopDecor(
                    size: 124,
                    lobes: 10,
                    depth: 0.09,
                    color: Colors.white.withAlpha(16),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Total saldo kamu',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w500,
                                color: Colors.white.withAlpha(225),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Material(
                            color: Colors.white.withAlpha(38),
                            borderRadius: BorderRadius.circular(999),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(999),
                              onTap: () => ref.read(hideBalanceProvider.notifier).toggle(),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      hideBalance
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined,
                                      size: 14,
                                      color: Colors.white,
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      hideBalance ? 'Tampilkan' : 'Sembunyikan',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        hideBalance ? 'Rp •••••••' : Format.rupiah(dashboard.balance),
                        style: const TextStyle(
                          fontSize: 38,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: -1.3,
                          height: 1.08,
                          fontFeatures: AppTheme.tabularFigures,
                        ),
                      ),
                      const SizedBox(height: 18),
                      Container(
                        padding: const EdgeInsets.only(top: 16),
                        decoration: BoxDecoration(
                          border: Border(top: BorderSide(color: Colors.white.withAlpha(46))),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Row(
                                children: [
                                  Container(
                                    width: 34,
                                    height: 34,
                                    decoration: BoxDecoration(
                                      color: Colors.white.withAlpha(38),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Icon(
                                      Icons.arrow_downward_rounded,
                                      size: 17,
                                      color: Color(0xFFA7F3D0),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Masuk bulan ini',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: Colors.white.withAlpha(205),
                                          ),
                                        ),
                                        Text(
                                          hideBalance ? '••••••' : Format.rupiah(dashboard.income),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w700,
                                            color: Colors.white,
                                            fontFeatures: AppTheme.tabularFigures,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Row(
                                children: [
                                  Container(
                                    width: 34,
                                    height: 34,
                                    decoration: BoxDecoration(
                                      color: Colors.white.withAlpha(38),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Icon(
                                      Icons.arrow_upward_rounded,
                                      size: 17,
                                      color: Color(0xFFFECACA),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Keluar bulan ini',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: Colors.white.withAlpha(205),
                                          ),
                                        ),
                                        Text(
                                          hideBalance ? '••••••' : Format.rupiah(dashboard.expense),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w700,
                                            color: Colors.white,
                                            fontFeatures: AppTheme.tabularFigures,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          if (dashboard.lowBalanceAccounts.isNotEmpty) ...[
            const SizedBox(height: 12),
            Builder(
              builder: (context) {
                final anyNeg = dashboard.lowBalanceAccounts.any((a) => a.isNegative);
                final c = anyNeg ? AppColors.risk : AppColors.warning;
                final soft = anyNeg ? AppColors.riskSoft : AppColors.warningSoft;
                return AppCard(
                  backgroundColor: soft,
                  onTap: () => context.push('/transactions/accounts'),
                  child: Row(
                    children: [
                      Icon(Icons.warning_amber_rounded, color: c, size: 22),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              anyNeg ? 'Ada dompet yang saldonya minus' : 'Ada dompet yang saldonya kosong',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            Text(
                              '${dashboard.lowBalanceAccounts.map((a) => a.account.name).join(', ')} · Ketuk buat cek dompetmu.',
                              style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],

          if (pendingTx.isNotEmpty) ...[
            const SizedBox(height: 12),
            AppCard(
              backgroundColor: AppColors.primarySoft,
              onTap: () => context.push('/sync'),
              child: Row(
                children: [
                  const Icon(Icons.sync_rounded, color: AppColors.primary, size: 22),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${pendingTx.length} transaksi e-wallet/bank nunggu dicek',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const Text(
                          'Ketuk buat periksa terus simpan ke catatan.',
                          style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],

          if (showDailyReminderBanner) ...[
            const SizedBox(height: 12),
            AppCard(
              backgroundColor: AppColors.primarySoft,
              child: Row(
                children: [
                  const Icon(Icons.notifications_active_outlined, color: AppColors.primary, size: 22),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Sudah jajan apa hari ini?',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          'Pengingat jam ${user.reminderHour.toString().padLeft(2, '0')}:${user.reminderMinute.toString().padLeft(2, '0')} — yuk catat biar hitungan akhir bulanmu tetap pas.',
                          style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () async {
                      await NotificationService.dismissReminderToday();
                      if (mounted) setState(() => _reminderDismissedToday = true);
                    },
                    child: const Text('Nanti'),
                  ),
                  FilledButton(
                    onPressed: () => TransactionSheet.show(context, initialType: TxType.expense),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 38),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                    ),
                    child: const Text('Catat'),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 14),

          // Daily Limit & Forecast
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
                            'Batas aman harian',
                            style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            Format.rupiah(dashboard.forecast.dailyLimit),
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                              letterSpacing: -0.5,
                              fontFeatures: AppTheme.tabularFigures,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    StatusBadge(
                      label: dashboard.forecast.status.label,
                      color: forecastColor,
                      softColor: forecastSoft,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Kepakai hari ini: ${Format.rupiah(dashboard.todayExpense)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textSecondary,
                                fontFeatures: AppTheme.tabularFigures,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            Format.percent(dailyPct),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: dailyBarColor,
                              fontFeatures: AppTheme.tabularFigures,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      LabeledProgress(percent: dailyPct, color: dailyBarColor),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  dashboard.forecast.willRunOut && dashboard.forecast.runOutDate != null
                      ? 'Kalau ritme belanjanya segini terus, saldo kira-kira habis ${Format.date(dashboard.forecast.runOutDate!)}. Coba kurangi sekitar ${Format.rupiah(dashboard.forecast.suggestedReduction)}/hari ya.'
                      : 'Dengan ritme sekarang, perkiraan sisa saldo akhir bulan sekitar ${Format.rupiah(dashboard.forecast.projectedEndBalance)} buat ${dashboard.forecast.remainingDays} hari lagi.',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textSecondary,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),

          // Quick Actions
          SectionHeader(
            title: 'Catat cepat',
            actionLabel: 'Sisa kuota $remainingQuota/$quotaLimit',
            onAction: () => context.push('/subscription'),
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              final cols = constraints.maxWidth >= 560 ? 4 : 2;
              const spacing = 12.0;
              final itemW = (constraints.maxWidth - spacing * (cols - 1)) / cols;
              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: [
                  SizedBox(
                    width: itemW,
                    child: _QuickActionCard(
                      icon: Icons.camera_alt_outlined,
                      iconColor: Colors.white,
                      iconBg: AppColors.primary,
                      cardBg: AppColors.primarySoft,
                      titleColor: AppColors.onPrimaryContainer,
                      scalloped: true,
                      title: 'Foto Struk',
                      subtitle: 'Baca struk belanja',
                      onTap: () => ReceiptScanSheet.startFlow(context, ref),
                    ),
                  ),
                  SizedBox(
                    width: itemW,
                    child: _QuickActionCard(
                      icon: Icons.mic_none_outlined,
                      iconColor: Colors.white,
                      iconBg: AppColors.tertiary,
                      cardBg: AppColors.tertiarySoft,
                      titleColor: AppColors.onTertiaryContainer,
                      scalloped: true,
                      title: 'Catat Suara',
                      subtitle: 'Ngomong langsung',
                      onTap: () => VoiceEntrySheet.startFlow(context, ref),
                    ),
                  ),
                  SizedBox(
                    width: itemW,
                    child: _QuickActionCard(
                      icon: Icons.account_balance_wallet_outlined,
                      iconColor: Colors.white,
                      iconBg: AppColors.warning,
                      cardBg: AppColors.warningSoft,
                      titleColor: const Color(0xFF663800),
                      title: 'Dompet (${dashboard.accountCount})',
                      subtitle: 'Tambah rekening',
                      onTap: () => AccountSheet.show(context),
                    ),
                  ),
                  SizedBox(
                    width: itemW,
                    child: _QuickActionCard(
                      icon: Icons.sync_rounded,
                      iconColor: Colors.white,
                      iconBg: AppColors.income,
                      cardBg: AppColors.incomeSoft,
                      titleColor: AppColors.onIncomeContainer,
                      title: 'Mutasi',
                      subtitle: 'Bank & e-wallet',
                      onTap: () => context.push('/sync'),
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 16),

          // Cash Flow Card
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Keluar-masuk 30 hari',
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    TextButton(
                      onPressed: () => context.go('/analytics'),
                      child: const Text('Lihat laporan'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                CashFlowChart(points: dashboard.dailyFlow, height: 190),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Category Breakdown Donut
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Pengeluaran per kategori',
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    TextButton(
                      onPressed: () => context.go('/transactions'),
                      child: const Text('Semua'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                CategoryDonutChart(
                  segments: dashboard.byCategory
                      .map(
                        (e) => DonutSegment(
                          id: e.category.id,
                          label: e.category.name,
                          amount: e.amount,
                          color: AppColors.colorAt(e.category.colorIndex),
                        ),
                      )
                      .toList(),
                  total: dashboard.expense,
                  selectedId: _selectedCatId,
                  centerTitle: activeSlice != null ? activeSlice.category.name : 'Total',
                  centerValue: Format.compact(
                    activeSlice != null ? activeSlice.amount : dashboard.expense,
                  ),
                  onSegmentSelected: (id) {
                    setState(() => _selectedCatId = _selectedCatId == id ? null : id);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Budget Summary
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Budget bulan ini',
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    TextButton(
                      onPressed: () => context.go('/budget'),
                      child: const Text('Atur'),
                    ),
                  ],
                ),
                if (dashboard.budgets.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      'Belum ada jatah budget bulan ini. Ketuk "Atur" buat bikin target belanjamu.',
                      style: TextStyle(fontSize: 13, color: AppColors.textTertiary),
                    ),
                  )
                else
                  Column(
                    children: dashboard.budgets
                        .map(
                          (b) => BudgetVsActualBar(
                            label: b.category.name,
                            budget: b.budget,
                            actual: b.actual,
                            color: AppColors.colorAt(b.category.colorIndex),
                          ),
                        )
                        .toList(),
                  ),
              ],
            ),
          ),

          // Insights
          const SectionHeader(title: 'Catatan untukmu'),
          for (final ins in dashboard.insights) ...[
            Builder(
              builder: (context) {
                final bg = ins.severity == InsightSeverity.warning
                    ? AppColors.warningSoft
                    : ins.severity == InsightSeverity.positive
                        ? AppColors.safeSoft
                        : AppColors.primarySoft;
                final iconColor = ins.severity == InsightSeverity.warning
                    ? AppColors.warning
                    : ins.severity == InsightSeverity.positive
                        ? AppColors.safe
                        : AppColors.primary;
                final icon = ins.severity == InsightSeverity.warning
                    ? Icons.shield_outlined
                    : ins.severity == InsightSeverity.positive
                        ? Icons.check_circle_outline
                        : Icons.info_outline;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: AppCard(
                    backgroundColor: bg,
                    onTap: () {
                      switch (ins.actionPayload) {
                        case 'accounts':
                          context.push('/transactions/accounts');
                          break;
                        case 'budget':
                          context.go('/budget');
                          break;
                        case 'analytics':
                          context.go('/analytics');
                          break;
                        case 'transactions':
                          context.go('/transactions');
                          break;
                        case 'add':
                          TransactionSheet.show(context);
                          break;
                      }
                    },
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(icon, color: iconColor, size: 21),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                ins.title,
                                style: const TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                ins.body,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: AppColors.textSecondary,
                                  height: 1.45,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],

          // Recent Transactions
          SectionHeader(
            title: 'Transaksi terakhir',
            actionLabel: 'Lihat semua',
            onAction: () => context.go('/transactions'),
          ),
          if (dashboard.recent.isEmpty)
            EmptyState(
              title: 'Belum ada transaksi',
              message:
                  'Yuk catat uang masuk atau jajan pertamamu biar hitungan bulanannya langsung jalan.',
              actionLabel: 'Catat sekarang',
              onAction: () => TransactionSheet.show(context),
            )
          else
            Column(
              children: [
                for (var i = 0; i < dashboard.recent.length; i++) ...[
                  if (i > 0) const SizedBox(height: 4),
                  AppCard(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    borderRadius: expressiveGroupRadius(
                      i,
                      dashboard.recent.length,
                      outer: 24,
                      inner: 8,
                    ),
                    child: TransactionTile(
                      transaction: dashboard.recent[i],
                      category: catMap[dashboard.recent[i].categoryId],
                      accountName: accMap[dashboard.recent[i].accountId],
                      onTap: () => TransactionSheet.show(
                        context,
                        editTransaction: dashboard.recent[i],
                      ),
                    ),
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }
}

class _QuickActionCard extends StatelessWidget {
  const _QuickActionCard({
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.cardBg,
    this.titleColor,
    this.scalloped = false,
  });

  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Color? cardBg;
  final Color? titleColor;
  final bool scalloped;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(16),
      radius: 26,
      backgroundColor: cardBg,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 46,
            height: 46,
            child: Material(
              color: iconBg,
              shape: scalloped
                  ? const ScallopedShapeBorder(lobes: 8, depth: 0.10)
                  : ContinuousRectangleBorder(borderRadius: BorderRadius.circular(30)),
              child: Icon(icon, size: 21, color: iconColor),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: titleColor ?? AppColors.textPrimary,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: titleColor != null
                  ? titleColor!.withAlpha(190)
                  : AppColors.textTertiary,
            ),
          ),
        ],
      ),
    );
  }
}
