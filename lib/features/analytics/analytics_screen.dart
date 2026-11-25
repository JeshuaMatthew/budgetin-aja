import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/format.dart';
import '../../core/utils/web_file_helper.dart';
import '../../core/widgets/charts.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/expressive_shapes.dart';
import '../../data/providers.dart';
import '../../services/export/report_exporter.dart';
import '../../state/analytics_providers.dart';

class AnalyticsScreen extends ConsumerStatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  ConsumerState<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends ConsumerState<AnalyticsScreen> {
  int? _selectedCatId;
  bool _dailyTrend = false;

  Future<void> _exportFile(String kind) async {
    final user = ref.read(currentUserProvider);
    final transactions = ref.read(transactionsProvider);
    final categories = ref.read(categoriesProvider);
    final accounts = ref.read(accountsProvider);

    if (user == null || transactions.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Belum ada catatan yang bisa disimpan.')),
      );
      return;
    }

    final catMap = {for (final c in categories) c.id: c};
    final accMap = {for (final a in accounts) a.id: a.name};
    final now = DateTime.now();
    final dateTag =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final fileName = 'budgetin-aja-laporan-$dateTag.$kind';

    if (kind == 'pdf') {
      final bytes = ReportExporter.toPdfBytes(
        userName: user.name,
        transactions: transactions,
        categoryById: catMap,
        accountNames: accMap,
        exportedAt: now,
      );
      final ok = WebFileHelper.downloadBytesFile(
        fileName: fileName,
        bytes: bytes,
        mimeType: 'application/pdf',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? 'Laporan PDF $fileName berhasil diunduh.'
                : 'Unduhan PDF hanya didukung di browser web.',
          ),
        ),
      );
      return;
    }

    final content = kind == 'csv'
        ? ReportExporter.toCsv(
            transactions: transactions,
            categoryById: catMap,
            accountNames: accMap,
          )
        : ReportExporter.toJson(
            userName: user.name,
            transactions: transactions,
            categoryById: catMap,
            accountNames: accMap,
          );

    final mime =
        kind == 'csv' ? 'text/csv;charset=utf-8' : 'application/json;charset=utf-8';

    final ok = WebFileHelper.downloadTextFile(
      fileName: fileName,
      content: content,
      mimeType: mime,
    );
    if (!mounted) return;

    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('File $fileName berhasil diunduh.')),
      );
    } else {
      await Clipboard.setData(ClipboardData(text: content));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Isi laporan disalin ke clipboard.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final analytics = ref.watch(analyticsProvider);
    final currentUser = ref.watch(currentUserProvider);
    if (analytics == null || currentUser == null) {
      return const Center(child: ExpressiveLoadingIndicator());
    }

    final savingsRate =
        analytics.income <= 0 ? 0.0 : (analytics.savings / analytics.income) * 100;
    final maxComp = math.max(1, math.max(analytics.prevExpense, analytics.expense));
    final selectedSlice = _selectedCatId != null
        ? analytics.categorySlices.where((s) => s.category.id == _selectedCatId).firstOrNull
        : null;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          PageHeader(title: 'Laporan', subtitle: Format.monthYear(DateTime.now())),
          const SizedBox(height: 8),

          // 2x2 Summary Grid (M3 Expressive Tonal Contrast)
          Row(
            children: [
              Expanded(
                child: AppCard(
                  backgroundColor: AppColors.incomeSoft,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Uang masuk',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppColors.onIncomeContainer,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        Format.rupiah(analytics.income),
                        style: const TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.6,
                          color: AppColors.income,
                          fontFeatures: AppTheme.tabularFigures,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AppCard(
                  backgroundColor: AppColors.expenseSoft,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Uang keluar',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppColors.onExpenseContainer,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        Format.rupiah(analytics.expense),
                        style: const TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.6,
                          color: AppColors.expense,
                          fontFeatures: AppTheme.tabularFigures,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: AppCard(
                  backgroundColor: AppColors.primarySoft,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Sisa bulan ini',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppColors.onPrimaryContainer,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        Format.rupiah(analytics.savings),
                        style: TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.6,
                          fontFeatures: AppTheme.tabularFigures,
                          color: analytics.savings >= 0 ? AppColors.primary : AppColors.expense,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AppCard(
                  backgroundColor: AppColors.tertiarySoft,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Porsi ditabung',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppColors.onTertiaryContainer,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        Format.percent(savingsRate, 1),
                        style: const TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.6,
                          color: AppColors.tertiary,
                          fontFeatures: AppTheme.tabularFigures,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Month Comparison
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Dibanding bulan lalu',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ),
                    if (analytics.prevExpense > 0) ...[
                      const SizedBox(width: 8),
                      StatusBadge(
                        label:
                            '${analytics.diffVsPrev >= 0 ? '+' : '-'}${Format.percent(analytics.diffPercent.abs(), 1)}',
                        color: analytics.diffVsPrev <= 0 ? AppColors.income : AppColors.expense,
                        softColor:
                            analytics.diffVsPrev <= 0 ? AppColors.incomeSoft : AppColors.expenseSoft,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Bulan lalu',
                        style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                      ),
                    ),
                    Text(
                      Format.rupiah(analytics.prevExpense),
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                        fontFeatures: AppTheme.tabularFigures,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                LabeledProgress(
                  percent: (analytics.prevExpense / maxComp) * 100,
                  color: const Color(0xFF64748B),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Bulan ini',
                        style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                      ),
                    ),
                    Text(
                      Format.rupiah(analytics.expense),
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                        fontFeatures: AppTheme.tabularFigures,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                LabeledProgress(
                  percent: (analytics.expense / maxComp) * 100,
                  color: AppColors.primary,
                ),
                const SizedBox(height: 12),
                Text(
                  analytics.comparisonSummary,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textSecondary,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Trend Chart (6 Bulan vs 14 Hari)
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    const Text(
                      'Pola pengeluaran',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                        letterSpacing: -0.2,
                      ),
                    ),
                    Wrap(
                      spacing: 6,
                      children: [
                        ChoiceChip(
                          label: const Text('6 Bulan'),
                          selected: !_dailyTrend,
                          onSelected: (_) => setState(() => _dailyTrend = false),
                          selectedColor: AppColors.primarySoft,
                          labelStyle: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: !_dailyTrend ? AppColors.primary : AppColors.textSecondary,
                          ),
                        ),
                        ChoiceChip(
                          label: const Text('14 Hari'),
                          selected: _dailyTrend,
                          onSelected: (_) => setState(() => _dailyTrend = true),
                          selectedColor: AppColors.primarySoft,
                          labelStyle: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: _dailyTrend ? AppColors.primary : AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Builder(
                  builder: (context) {
                    if (_dailyTrend) {
                      final flow = analytics.dailyFlow.length > 14
                          ? analytics.dailyFlow.sublist(analytics.dailyFlow.length - 14)
                          : analytics.dailyFlow;
                      final total14 = flow.fold<int>(0, (sum, e) => sum + e.expense);
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SimpleBarChart(
                            bars: [
                              for (var i = 0; i < flow.length; i++)
                                SimpleBarItem(
                                  label: '${flow[i].day.day}',
                                  value: flow[i].expense,
                                  color: i == flow.length - 1
                                      ? AppColors.primary
                                      : const Color(0xFF94A3B8),
                                ),
                            ],
                            height: 175,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Total pengeluaran ${flow.length} hari terakhir: ${Format.rupiah(total14)}.',
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: AppColors.textSecondary,
                              fontFeatures: AppTheme.tabularFigures,
                            ),
                          ),
                        ],
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SimpleBarChart(
                          bars: [
                            for (var i = 0; i < analytics.trend.length; i++)
                              SimpleBarItem(
                                label: Format.monthShort(analytics.trend[i].month),
                                value: analytics.trend[i].expense,
                                color: i == analytics.trend.length - 1
                                    ? AppColors.primary
                                    : const Color(0xFF94A3B8),
                              ),
                          ],
                          height: 175,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          analytics.trendSummary,
                          style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Category Donut
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Pengeluaran tiap kategori',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 12),
                CategoryDonutChart(
                  segments: analytics.categorySlices
                      .map(
                        (s) => DonutSegment(
                          id: s.category.id,
                          label: s.category.name,
                          amount: s.amount,
                          color: AppColors.colorAt(s.category.colorIndex),
                        ),
                      )
                      .toList(),
                  total: analytics.expense,
                  selectedId: _selectedCatId,
                  centerTitle: selectedSlice != null ? selectedSlice.category.name : 'Total',
                  centerValue: Format.compact(
                    selectedSlice != null ? selectedSlice.amount : analytics.expense,
                  ),
                  onSegmentSelected: (id) {
                    setState(() => _selectedCatId = _selectedCatId == id ? null : id);
                  },
                ),
                if (selectedSlice != null) ...[
                  const SizedBox(height: 12),
                  const Divider(height: 1),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          '${selectedSlice.category.name}: ${Format.rupiah(selectedSlice.amount)} (${Format.percent(selectedSlice.share, 1)})',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                            fontFeatures: AppTheme.tabularFigures,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => context.go('/transactions'),
                        child: const Text('Lihat catatan'),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Budget Performance
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Kondisi budget',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Terpakai ${Format.percent(analytics.budgetUsage)}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textSecondary,
                        fontFeatures: AppTheme.tabularFigures,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (analytics.budgetRows.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 10),
                    child: Text(
                      'Belum ada budget yang dipasang bulan ini.',
                      style: TextStyle(fontSize: 13, color: AppColors.textTertiary),
                    ),
                  )
                else
                  Column(
                    children: analytics.budgetRows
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
          const SizedBox(height: 14),

          // Monthly Cash Flow
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Arus kas bulan ini',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 12),
                CashFlowChart(points: analytics.dailyFlow, height: 190),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Additional Insights
          AppCard(
            backgroundColor: AppColors.surfaceContainerLow,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.lightbulb_outline_rounded, color: AppColors.primary, size: 20),
                    SizedBox(width: 8),
                    Text(
                      'Catatan pola belanjamu',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _BulletLine(analytics.weekdayWeekendSummary),
                _BulletLine(
                  analytics.categorySlices.isNotEmpty
                      ? 'Paling banyak keluar buat ${analytics.categorySlices.first.category.name} (${Format.percent(analytics.categorySlices.first.share)}).'
                      : 'Belum ada pengeluaran yang tercatat bulan ini.',
                ),
                _BulletLine(
                  savingsRate >= 20
                      ? 'Mantap, porsi tabunganmu bulan ini sudah ${Format.percent(savingsRate, 1)}. Pertahankan ya!'
                      : 'Coba sisihkan minimal 15-20% pemasukan biar tabungan tetap aman.',
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Export Card
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Simpan laporan keuanganmu',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Unduh semua catatanmu dalam bentuk CSV, JSON, atau PDF buat arsip pribadi.',
                  style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.tonalIcon(
                        onPressed: () => _exportFile('csv'),
                        icon: const Icon(Icons.download_rounded, size: 17),
                        label: const Text('CSV'),
                        style: ButtonStyle(
                          minimumSize: const WidgetStatePropertyAll(Size(0, 50)),
                          padding: const WidgetStatePropertyAll(
                            EdgeInsets.symmetric(horizontal: 8),
                          ),
                          shape: expressiveHorizontalGroupShape(0, 3),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: FilledButton.tonalIcon(
                        onPressed: () => _exportFile('json'),
                        icon: const Icon(Icons.data_object_rounded, size: 17),
                        label: const Text('JSON'),
                        style: ButtonStyle(
                          minimumSize: const WidgetStatePropertyAll(Size(0, 50)),
                          padding: const WidgetStatePropertyAll(
                            EdgeInsets.symmetric(horizontal: 8),
                          ),
                          shape: expressiveHorizontalGroupShape(1, 3),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => _exportFile('pdf'),
                        icon: const Icon(Icons.picture_as_pdf_rounded, size: 17),
                        label: const Text('PDF'),
                        style: ButtonStyle(
                          minimumSize: const WidgetStatePropertyAll(Size(0, 50)),
                          padding: const WidgetStatePropertyAll(
                            EdgeInsets.symmetric(horizontal: 8),
                          ),
                          shape: expressiveHorizontalGroupShape(2, 3),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BulletLine extends StatelessWidget {
  const _BulletLine(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('• ', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
