import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/format.dart';
import '../../core/utils/web_file_helper.dart';
import '../../core/widgets/charts.dart';
import '../../core/widgets/common.dart';
import '../../data/app_database.dart';
import '../../data/providers.dart';
import '../../services/export/report_exporter.dart';
import '../../state/analytics_providers.dart';

class AnalyticsScreen extends ConsumerWidget {
  const AnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<AnalyticsData?> data = ref.watch(analyticsProvider);

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async => ref.invalidate(analyticsProvider),
          child: data.when(
            loading: () => const Center(
              child: Padding(
                padding: EdgeInsets.only(top: 120),
                child: CircularProgressIndicator(),
              ),
            ),
            error: (Object e, StackTrace _) => ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const SizedBox(height: 80),
                EmptyState(
                  title: 'Analytics belum bisa dimuat',
                  message: 'Coba muat ulang halaman ini.',
                  actionLabel: 'Coba lagi',
                  onAction: () => ref.invalidate(analyticsProvider),
                ),
              ],
            ),
            data: (AnalyticsData? d) =>
                d == null ? const SizedBox.shrink() : _Body(d: d),
          ),
        ),
      ),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.d});

  final AnalyticsData d;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DateTime now = DateTime.now();

    final List<({int id, String label, int amount, Color color})> segments =
        <({int id, String label, int amount, Color color})>[
      for (final CategorySlice s in d.categorySlices)
        (
          id: s.category.id,
          label: s.category.name,
          amount: s.amount,
          color: AppColors.colorAt(s.category.colorIndex),
        ),
    ];

    final int selectedId = ref.watch(_analyticsCategoryProvider) ?? -1;
    CategorySlice? selected;
    for (final CategorySlice s in d.categorySlices) {
      if (s.category.id == selectedId) selected = s;
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 32),
      children: [
        PageHeader(
          title: 'Analytics',
          subtitle: Format.monthYear(now),
        ),
        const SizedBox(height: 12),

        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Ringkasan', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _StatBox(
                      label: 'Pemasukan',
                      value: Format.rupiah(d.income),
                      color: AppColors.income,
                      icon: Icons.arrow_downward_rounded,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StatBox(
                      label: 'Pengeluaran',
                      value: Format.rupiah(d.expense),
                      color: AppColors.expense,
                      icon: Icons.arrow_upward_rounded,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _StatBox(
                      label: 'Sisa bulan ini',
                      value: Format.rupiah(d.savings),
                      color: d.savings >= 0
                          ? AppColors.primary
                          : AppColors.expense,
                      icon: Icons.savings_outlined,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StatBox(
                      label: 'Savings rate',
                      value: d.income <= 0
                          ? '—'
                          : Format.percent((d.savings / d.income) * 100),
                      color: AppColors.primary,
                      icon: Icons.percent_rounded,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SectionHeader(title: 'Bandingkan bulan lalu'),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: _MonthBar(
                      label:
                          Format.monthYear(DateTime(now.year, now.month - 1)),
                      value: d.prevExpense,
                      fraction:
                          _monthFraction(d.prevExpense, d.prevExpense, d.expense),
                      color: AppColors.textTertiary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _MonthBar(
                      label: Format.monthYear(now),
                      value: d.expense,
                      fraction:
                          _monthFraction(d.expense, d.prevExpense, d.expense),
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  StatusBadge(
                    label: d.diffVsPrev >= 0
                        ? '+${Format.rupiah(d.diffVsPrev)}'
                        : '-${Format.rupiah(d.diffVsPrev.abs())}',
                    color: d.diffVsPrev > 0
                        ? AppColors.expense
                        : AppColors.income,
                    softColor: d.diffVsPrev > 0
                        ? AppColors.expenseSoft
                        : AppColors.incomeSoft,
                    icon: d.diffVsPrev > 0
                        ? Icons.trending_up_rounded
                        : Icons.trending_down_rounded,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    d.prevExpense == 0
                        ? ''
                        : Format.percent(d.diffPercent.abs(), decimalDigits: 1),
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(d.comparisonSummary,
                  style: Theme.of(context).textTheme.bodyMedium),
            ],
          ),
        ),

        const SectionHeader(title: 'Tren pengeluaran'),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SimpleBarChart(
                bars: <({String label, int value, Color color})>[
                  for (final ({DateTime month, int expense}) t in d.trend)
                    (
                      label: _shortMonth(t.month),
                      value: t.expense,
                      color: AppColors.primary,
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(d.trendSummary,
                  style: Theme.of(context).textTheme.bodyMedium),
            ],
          ),
        ),

        const SectionHeader(title: 'Pengeluaran per kategori'),
        AppCard(
          child: Column(
            children: [
              CategoryDonutChart(
                segments: segments,
                total: d.expense,
                selectedId: selectedId == -1 ? null : selectedId,
                centerTitle:
                    selected != null ? selected.category.name : 'Total',
                centerValue: selected != null
                    ? Format.rupiah(selected.amount)
                    : Format.rupiah(d.expense),
                onSegmentSelected: (int id) {
                  final int? cur = ref.read(_analyticsCategoryProvider);
                  ref.read(_analyticsCategoryProvider.notifier).state =
                      cur == id ? null : id;
                },
              ),
              if (selected != null) ...[
                const Divider(height: 26),
                Text(
                  '${Format.rupiah(selected.amount)} · '
                  '${Format.percent(selected.share)} dari total pengeluaran',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 4),
                TextButton(
                  onPressed: () => context.go('/transactions'),
                  child: const Text('Lihat transaksi kategori ini'),
                ),
              ] else ...[
                const SizedBox(height: 12),
                Text(
                  'Pilih irisan untuk melihat detail persentase dan '
                  'menuju daftar transaksinya.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ],
          ),
        ),

        const SectionHeader(title: 'Kinerja budget'),
        if (d.budgetRows.isEmpty)
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Belum ada budget bulan ini',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 6),
                Text(
                  'Buat budget supaya kamu tahu kategori mana yang masih '
                  'aman dan mana yang sudah lewat batas.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 14),
                FilledButton.tonal(
                  onPressed: () => context.go('/budget'),
                  child: const Text('Buat budget'),
                ),
              ],
            ),
          )
        else
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text('Total pemakaian',
                          style: Theme.of(context).textTheme.titleMedium),
                    ),
                    StatusBadge(
                      label: Format.percent(d.budgetUsage),
                      color: d.budgetUsage >= 100
                          ? AppColors.risk
                          : d.budgetUsage >= 85
                              ? AppColors.warning
                              : AppColors.safe,
                      softColor: d.budgetUsage >= 100
                          ? AppColors.riskSoft
                          : d.budgetUsage >= 85
                              ? AppColors.warningSoft
                              : AppColors.safeSoft,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                for (final BudgetPerfRow r in d.budgetRows)
                  BudgetVsActualBar(
                    label: r.category.name,
                    budget: r.budget,
                    actual: r.actual,
                    color: AppColors.colorAt(r.category.colorIndex),
                  ),
              ],
            ),
          ),

        const SectionHeader(title: 'Arus kas bulan ini'),
        AppCard(
          child: CashFlowChart(
            points: d.dailyFlow,
            from: Month.firstDay(now),
            to: now,
            height: 190,
          ),
        ),

        const SectionHeader(title: 'Insight tambahan'),
        _InsightLine(
            icon: Icons.calendar_view_week_rounded,
            text: d.weekdayWeekendSummary),
        _InsightLine(
          icon: Icons.pie_chart_outline,
          text: d.categorySlices.isEmpty
              ? 'Belum ada pengeluaran bulan ini.'
              : 'Kategori terbesar: ${d.categorySlices.first.category.name} '
                  '(${Format.percent(d.categorySlices.first.share)}) '
                  'dengan ${Format.rupiah(d.categorySlices.first.amount)}.',
        ),
        _InsightLine(
          icon: Icons.savings_outlined,
          text: d.income <= 0
              ? 'Belum ada pemasukan tercatat bulan ini.'
              : 'Kamu menyisihkan ${Format.percent((d.savings / d.income) * 100)} '
                  'dari pemasukan bulan ini.',
        ),

        const SectionHeader(title: 'Ekspor laporan keuangan'),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Unduh seluruh riwayat transaksimu dalam format CSV (Excel) atau JSON untuk arsip pribadi.',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _export(context, ref, asJson: false),
                      icon: const Icon(Icons.table_chart_outlined, size: 18),
                      label: const Text('Unduh CSV'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.tonalIcon(
                      onPressed: () => _export(context, ref, asJson: true),
                      icon: const Icon(Icons.data_object_rounded, size: 18),
                      label: const Text('Unduh JSON'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _export(
    BuildContext context,
    WidgetRef ref, {
    required bool asJson,
  }) async {
    final int? userId = ref.read(currentUserProvider);
    if (userId == null) return;
    final AppDatabase db = ref.read(appDatabaseProvider);
    await db.ensureInitialized();
    final User? user =
        db.users.where((User u) => u.id == userId).firstOrNull;
    final List<Transaction> txs =
        db.transactions.where((Transaction t) => t.userId == userId).toList();
    final Map<int, Category> catById = <int, Category>{
      for (final Category c in db.categories)
        if (c.userId == userId) c.id: c,
    };
    final Map<int, String> accNames = <int, String>{
      for (final Account a in db.accounts)
        if (a.userId == userId) a.id: a.name,
    };

    final String content = asJson
        ? ReportExporter.toJson(
            userName: user?.name ?? 'Pengguna Budgetin Aja',
            transactions: txs,
            categoryById: catById,
            accountNames: accNames,
          )
        : ReportExporter.toCsv(
            transactions: txs,
            categoryById: catById,
            accountNames: accNames,
          );

    final String fileName =
        'laporan_budgetin_aja.${asJson ? 'json' : 'csv'}';
    final bool downloaded = WebFileHelper.downloadTextFile(
      fileName: fileName,
      content: content,
      mimeType: asJson
          ? 'application/json;charset=utf-8'
          : 'text/csv;charset=utf-8',
    );

    if (!downloaded) {
      await Clipboard.setData(ClipboardData(text: content));
    }

    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppColors.income,
        content: Text(
          downloaded
              ? 'Laporan $fileName (${txs.length} transaksi) berhasil diunduh.'
              : 'Laporan disalin ke clipboard (${txs.length} transaksi).',
        ),
      ),
    );
  }

  static String _shortMonth(DateTime d) => Format.shortDate(d).split(' ').last;
}

final StateProvider<int?> _analyticsCategoryProvider =
    StateProvider<int?>((Ref ref) => null);

class _StatBox extends StatelessWidget {
  const _StatBox({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
  });

  final String label;
  final String value;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 11.5,
                      color: color.withValues(alpha: 0.9),
                      fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: const TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}

double _monthFraction(int value, int a, int b) {
  final int max = a > b ? a : b;
  if (max <= 0) return 0.02;
  return (value / max).clamp(0.02, 1.0);
}

class _MonthBar extends StatelessWidget {
  const _MonthBar({
    required this.label,
    required this.value,
    required this.fraction,
    required this.color,
  });

  final String label;
  final int value;
  final double fraction;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style:
                const TextStyle(fontSize: 12, color: AppColors.textTertiary)),
        const SizedBox(height: 6),
        Text(Format.rupiah(value),
            style: TextStyle(
                fontSize: 17, fontWeight: FontWeight.w800, color: color)),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: fraction,
            minHeight: 6,
            backgroundColor: AppColors.surfaceMuted,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _InsightLine extends StatelessWidget {
  const _InsightLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        padding: const EdgeInsets.all(15),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: AppColors.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Text(text,
                  style: const TextStyle(
                      fontSize: 13.5,
                      height: 1.45,
                      color: AppColors.textSecondary)),
            ),
          ],
        ),
      ),
    );
  }
}
