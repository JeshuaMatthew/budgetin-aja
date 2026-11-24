import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../utils/format.dart';

class CashFlowChart extends StatelessWidget {
  const CashFlowChart({
    super.key,
    required this.points,
    this.from,
    this.to,
    this.height = 210,
    this.showLegend = true,
  });

  final List<({DateTime day, int income, int expense})> points;
  final DateTime? from;
  final DateTime? to;
  final double height;
  final bool showLegend;

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) {
      return SizedBox(
        height: height,
        child: const Center(
          child: Text(
            'Belum ada data cash flow bulan ini.',
            style: TextStyle(fontSize: 13, color: AppColors.textTertiary),
          ),
        ),
      );
    }

    int maxVal = 1000;
    for (final p in points) {
      maxVal = math.max(maxVal, math.max(p.income, p.expense));
    }
    final double maxY = maxVal * 1.2;

    final int step = points.length <= 8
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
                topTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                rightTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 54,
                    interval: maxY / 4,
                    getTitlesWidget: (double value, TitleMeta meta) {
                      return Text(
                        Format.compact(value),
                        style: const TextStyle(
                          fontSize: 10.5,
                          color: AppColors.textTertiary,
                        ),
                      );
                    },
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 24,
                    interval: 1,
                    getTitlesWidget: (double value, TitleMeta meta) {
                      final int idx = value.round();
                      if (idx < 0 || idx >= points.length) {
                        return const SizedBox.shrink();
                      }
                      if (idx % step != 0 && idx != points.length - 1) {
                        return const SizedBox.shrink();
                      }
                      return Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          '${points[idx].day.day}',
                          style: const TextStyle(
                            fontSize: 10.5,
                            color: AppColors.textTertiary,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              lineTouchData: LineTouchData(
                touchTooltipData: LineTouchTooltipData(
                  getTooltipColor: (_) => AppColors.textPrimary,
                  getTooltipItems: (List<LineBarSpot> spots) {
                    return spots.map((LineBarSpot spot) {
                      final bool isIncome = spot.barIndex == 0;
                      return LineTooltipItem(
                        '${isIncome ? '+' : '-'}${Format.rupiah(spot.y)}',
                        const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 11.5,
                        ),
                      );
                    }).toList();
                  },
                ),
              ),
              lineBarsData: <LineChartBarData>[
                LineChartBarData(
                  spots: <FlSpot>[
                    for (int i = 0; i < points.length; i++)
                      FlSpot(i.toDouble(), points[i].income.toDouble()),
                  ],
                  color: AppColors.income,
                  barWidth: 2.5,
                  isStrokeCapRound: true,
                  dotData: const FlDotData(show: false),
                ),
                LineChartBarData(
                  spots: <FlSpot>[
                    for (int i = 0; i < points.length; i++)
                      FlSpot(i.toDouble(), points[i].expense.toDouble()),
                  ],
                  color: AppColors.expense,
                  barWidth: 2.5,
                  isStrokeCapRound: true,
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
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
      ],
    );
  }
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
    this.size = 180,
  });

  final List<({int id, String label, int amount, Color color})> segments;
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

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool wide = constraints.maxWidth >= 420;
        final Widget chart = SizedBox(
          width: size,
          height: size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              PieChart(
                PieChartData(
                  sectionsSpace: segments.length > 1 ? 2 : 0,
                  centerSpaceRadius: size * 0.30,
                  pieTouchData: PieTouchData(
                    touchCallback: (FlTouchEvent event, PieTouchResponse? res) {
                      if (event is FlTapUpEvent &&
                          res?.touchedSection != null) {
                        final int idx =
                            res!.touchedSection!.touchedSectionIndex;
                        if (idx >= 0 && idx < segments.length) {
                          onSegmentSelected(segments[idx].id);
                        }
                      }
                    },
                  ),
                  sections: <PieChartSectionData>[
                    for (final s in segments)
                      PieChartSectionData(
                        color: s.color,
                        value: s.amount.toDouble(),
                        radius: selectedId == s.id ? 32 : 26,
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
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textTertiary,
                      ),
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
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );

        final Widget legend = Column(
          children: [
            for (final s in segments)
              InkWell(
                onTap: () => onSegmentSelected(s.id),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  decoration: BoxDecoration(
                    color: selectedId == s.id
                        ? AppColors.surfaceMuted
                        : Colors.transparent,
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
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: selectedId == s.id
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: selectedId == s.id
                                ? AppColors.textPrimary
                                : AppColors.textSecondary,
                          ),
                        ),
                      ),
                      Text(
                        Format.percent(
                          total == 0 ? 0 : (s.amount / total) * 100,
                        ),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );

        if (wide) {
          return Row(
            children: [
              chart,
              const SizedBox(width: 18),
              Expanded(child: legend),
            ],
          );
        }
        return Column(
          children: [
            chart,
            const SizedBox(height: 16),
            legend,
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
    final double pct = budget == 0 ? 0 : (actual / budget) * 100;
    final bool over = actual > budget;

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
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              Text(
                'Rp${Format.number(actual)} / Rp${Format.number(budget)}',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: over ? AppColors.expense : AppColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: (pct / 100).clamp(0.0, 1.0),
              minHeight: 10,
              backgroundColor: AppColors.surfaceMuted,
              color: over ? AppColors.expense : color,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            over
                ? 'Melewati budget Rp${Format.number(actual - budget)} · ${Format.percent(pct)}'
                : '${Format.percent(pct)} terpakai · sisa Rp${Format.number(budget - actual)}',
            style: TextStyle(
              fontSize: 12,
              fontWeight: over ? FontWeight.w600 : FontWeight.w400,
              color: over ? AppColors.expense : AppColors.textTertiary,
            ),
          ),
        ],
      ),
    );
  }
}

class SimpleBarChart extends StatelessWidget {
  const SimpleBarChart({
    super.key,
    required this.bars,
    this.height = 180,
  });

  final List<({String label, int value, Color color})> bars;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (bars.isEmpty) {
      return SizedBox(
        height: height,
        child: const Center(
          child: Text(
            'Belum ada data.',
            style: TextStyle(fontSize: 13, color: AppColors.textTertiary),
          ),
        ),
      );
    }

    int maxVal = 1;
    for (final b in bars) {
      maxVal = math.max(maxVal, b.value);
    }

    return SizedBox(
      height: height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (int i = 0; i < bars.length; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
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
                      height: bars[i].value == 0
                          ? 4
                          : math.max(
                              6,
                              (bars[i].value / maxVal) * (height - 52),
                            ),
                      constraints: const BoxConstraints(maxWidth: 42),
                      decoration: BoxDecoration(
                        color: bars[i].color,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(8),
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
                        fontWeight: i == bars.length - 1
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: i == bars.length - 1
                            ? AppColors.textPrimary
                            : AppColors.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
