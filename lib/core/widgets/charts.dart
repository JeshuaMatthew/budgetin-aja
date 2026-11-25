import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../../state/dashboard_providers.dart';
import '../theme/app_colors.dart';
import '../utils/format.dart';
import 'expressive_shapes.dart';

class CashFlowChart extends StatelessWidget {
  const CashFlowChart({
    super.key,
    required this.points,
    this.height = 190,
    this.showLegend = true,
  });

  final List<DailyFlowPoint> points;
  final double height;
  final bool showLegend;

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) {
      return SizedBox(
        height: height,
        child: const Center(
          child: Text(
            'Belum ada keluar-masuk uang bulan ini.',
            style: TextStyle(fontSize: 13, color: AppColors.textTertiary),
          ),
        ),
      );
    }

    var maxVal = 1000.0;
    for (final p in points) {
      maxVal = math.max(maxVal, math.max(p.income.toDouble(), p.expense.toDouble()));
    }
    final maxY = maxVal * 1.2;
    final step = points.length <= 8
        ? 1
        : points.length <= 16
            ? 2
            : points.length <= 34
                ? 5
                : 7;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showLegend)
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: Row(
              children: [
                _LegendDot(color: AppColors.income, label: 'Pemasukan'),
                SizedBox(width: 16),
                _LegendDot(color: AppColors.expense, label: 'Pengeluaran'),
              ],
            ),
          ),
        SizedBox(
          height: height,
          child: LineChart(
            LineChartData(
              minY: 0,
              maxY: maxY,
              gridData: FlGridData(
                show: true,
                drawVerticalLine: false,
                horizontalInterval: maxY / 4,
                getDrawingHorizontalLine: (_) => const FlLine(
                  color: AppColors.border,
                  strokeWidth: 1,
                ),
              ),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 44,
                    interval: maxY / 4,
                    getTitlesWidget: (val, _) => Text(
                      Format.compact(val),
                      style: const TextStyle(fontSize: 10, color: AppColors.textTertiary),
                    ),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 22,
                    interval: 1,
                    getTitlesWidget: (val, _) {
                      final i = val.round();
                      if (i < 0 || i >= points.length) return const SizedBox.shrink();
                      if (i % step != 0 && i != points.length - 1) {
                        return const SizedBox.shrink();
                      }
                      return Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          '${points[i].day.day}',
                          style: const TextStyle(fontSize: 10, color: AppColors.textTertiary),
                        ),
                      );
                    },
                  ),
                ),
              ),
              lineTouchData: LineTouchData(
                touchTooltipData: LineTouchTooltipData(
                  getTooltipItems: (touchedSpots) {
                    return touchedSpots.map((spot) {
                      final idx = spot.x.round().clamp(0, points.length - 1);
                      final p = points[idx];
                      final isIncome = spot.barIndex == 0;
                      return LineTooltipItem(
                        '${Format.shortDate(p.day)}\n${isIncome ? '+' : '-'}${Format.rupiah(spot.y)}',
                        const TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      );
                    }).toList();
                  },
                ),
              ),
              lineBarsData: [
                LineChartBarData(
                  spots: [
                    for (var i = 0; i < points.length; i++)
                      FlSpot(i.toDouble(), points[i].income.toDouble()),
                  ],
                  isCurved: true,
                  curveSmoothness: 0.25,
                  preventCurveOverShooting: true,
                  color: AppColors.income,
                  barWidth: 2.8,
                  dotData: const FlDotData(show: false),
                ),
                LineChartBarData(
                  spots: [
                    for (var i = 0; i < points.length; i++)
                      FlSpot(i.toDouble(), points[i].expense.toDouble()),
                  ],
                  isCurved: true,
                  curveSmoothness: 0.25,
                  preventCurveOverShooting: true,
                  color: AppColors.expense,
                  barWidth: 2.8,
                  dotData: const FlDotData(show: false),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
      ],
    );
  }
}

class DonutSegment {
  const DonutSegment({
    required this.id,
    required this.label,
    required this.amount,
    required this.color,
  });

  final int id;
  final String label;
  final int amount;
  final Color color;
}

class CategoryDonutChart extends StatelessWidget {
  const CategoryDonutChart({
    super.key,
    required this.segments,
    required this.total,
    required this.selectedId,
    required this.centerTitle,
    required this.centerValue,
    required this.onSegmentSelected,
    this.size = 175,
  });

  final List<DonutSegment> segments;
  final int total;
  final int? selectedId;
  final String centerTitle;
  final String centerValue;
  final ValueChanged<int> onSegmentSelected;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (segments.isEmpty || total <= 0) {
      return SizedBox(
        height: size,
        child: const Center(
          child: Text(
            'Belum ada pengeluaran bulan ini.',
            style: TextStyle(fontSize: 13, color: AppColors.textTertiary),
          ),
        ),
      );
    }

    final chartWidget = SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          PieChart(
            PieChartData(
              sectionsSpace: segments.length > 1 ? 2 : 0,
              centerSpaceRadius: size * 0.29,
              pieTouchData: PieTouchData(
                touchCallback: (event, response) {
                  if (event is FlTapUpEvent &&
                      response?.touchedSection != null) {
                    final idx = response!.touchedSection!.touchedSectionIndex;
                    if (idx >= 0 && idx < segments.length) {
                      onSegmentSelected(segments[idx].id);
                    }
                  }
                },
              ),
              sections: [
                for (final s in segments)
                  PieChartSectionData(
                    value: s.amount.toDouble(),
                    color: s.color,
                    radius: selectedId == s.id ? 28 : 22,
                    showTitle: false,
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  centerTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11.5, color: AppColors.textTertiary),
                ),
                const SizedBox(height: 2),
                Text(
                  centerValue,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    final legendWidget = Column(
      children: segments.map((s) {
        final selected = selectedId == s.id;
        final pct = total == 0 ? 0.0 : (s.amount / total) * 100;
        return InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => onSegmentSelected(s.id),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
              color: selected ? AppColors.surfaceMuted : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: s.color,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    s.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected ? AppColors.textPrimary : AppColors.textSecondary,
                    ),
                  ),
                ),
                Text(
                  Format.percent(pct),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 380) {
          return Column(
            children: [
              chartWidget,
              const SizedBox(height: 14),
              legendWidget,
            ],
          );
        }
        return Row(
          children: [
            chartWidget,
            const SizedBox(width: 16),
            Expanded(child: legendWidget),
          ],
        );
      },
    );
  }
}

class BudgetVsActualBar extends StatelessWidget {
  const BudgetVsActualBar({
    super.key,
    required this.label,
    required this.budget,
    required this.actual,
    required this.color,
  });

  final String label;
  final int budget;
  final int actual;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final pct = budget == 0 ? 0.0 : (actual / budget) * 100;
    final over = actual > budget;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              Text(
                '${Format.rupiah(actual)} / ${Format.rupiah(budget)}',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: over ? AppColors.expense : AppColors.textSecondary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ExpressiveWavyProgress(
            value: (pct / 100).clamp(0.0, 1.0),
            color: over ? AppColors.expense : color,
            height: 13,
          ),
          const SizedBox(height: 6),
          Text(
            over
                ? 'Kelewat ${Format.rupiah(actual - budget)} · ${Format.percent(pct)}'
                : '${Format.percent(pct)} kepakai · sisa ${Format.rupiah(budget - actual)}',
            style: TextStyle(
              fontSize: 12,
              fontWeight: over ? FontWeight.w600 : FontWeight.w400,
              color: over ? AppColors.expense : AppColors.textTertiary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class SimpleBarItem {
  const SimpleBarItem({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final int value;
  final Color color;
}

class SimpleBarChart extends StatelessWidget {
  const SimpleBarChart({
    super.key,
    required this.bars,
    this.height = 175,
  });

  final List<SimpleBarItem> bars;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (bars.isEmpty) {
      return SizedBox(
        height: height,
        child: const Center(
          child: Text('Belum ada data.', style: TextStyle(color: AppColors.textTertiary)),
        ),
      );
    }

    var maxVal = 1.0;
    for (final b in bars) {
      maxVal = math.max(maxVal, b.value.toDouble());
    }
    final barMaxH = math.max(40.0, height - 52);

    return SizedBox(
      height: height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < bars.length; i++)
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    bars[i].value == 0 ? '-' : Format.compact(bars[i].value),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    width: 32,
                    height: bars[i].value == 0
                        ? 5
                        : math.max(8.0, (bars[i].value / maxVal) * barMaxH),
                    decoration: BoxDecoration(
                      color: bars[i].color,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(12),
                        bottom: Radius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    bars[i].label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: i == bars.length - 1 ? FontWeight.w700 : FontWeight.w500,
                      color: i == bars.length - 1
                          ? AppColors.textPrimary
                          : AppColors.textTertiary,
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
