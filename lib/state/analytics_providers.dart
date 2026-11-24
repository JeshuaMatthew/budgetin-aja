import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/utils/format.dart';
import '../data/app_database.dart';
import '../data/providers.dart';
import 'dashboard_providers.dart';

class CategorySlice {
  const CategorySlice({
    required this.category,
    required this.amount,
    required this.share,
  });

  final Category category;
  final int amount;
  final double share;
}

class BudgetPerfRow {
  const BudgetPerfRow({
    required this.category,
    required this.budget,
    required this.actual,
  });

  final Category category;
  final int budget;
  final int actual;
}

class WeekSplit {
  const WeekSplit({
    required this.weekdayExpense,
    required this.weekendExpense,
    required this.weekdayCount,
    required this.weekendCount,
  });

  final int weekdayExpense;
  final int weekendExpense;
  final int weekdayCount;
  final int weekendCount;
}

class AnalyticsData {
  const AnalyticsData({
    required this.income,
    required this.expense,
    required this.savings,
    required this.prevExpense,
    required this.categorySlices,
    required this.trend,
    required this.budgetRows,
    required this.budgetUsage,
    required this.topRise,
    required this.dailyFlow,
    required this.week,
    required this.diffVsPrev,
    required this.diffPercent,
    required this.comparisonSummary,
    required this.trendSummary,
    required this.weekdayWeekendSummary,
  });

  final int income;
  final int expense;
  final int savings;
  final int prevExpense;
  final List<CategorySlice> categorySlices;
  final List<({DateTime month, int expense})> trend;
  final List<BudgetPerfRow> budgetRows;
  final double budgetUsage;
  final ({String name, int diff})? topRise;
  final List<({DateTime day, int income, int expense})> dailyFlow;
  final WeekSplit week;
  final int diffVsPrev;
  final double diffPercent;
  final String comparisonSummary;
  final String trendSummary;
  final String weekdayWeekendSummary;
}

final StreamProvider<AnalyticsData?> analyticsProvider =
    StreamProvider<AnalyticsData?>((Ref ref) {
  final int? userId = ref.watch(currentUserProvider);
  final DashboardData? dash = ref.watch(dashboardProvider).valueOrNull;
  if (userId == null || dash == null) {
    return Stream<AnalyticsData?>.value(null);
  }
  final AppDatabase db = ref.watch(appDatabaseProvider);

  return db.watch(() {
    final DateTime now = DateTime.now();
    final DateTime from = Month.firstDay(now);
    final DateTime to = DateTime(now.year, now.month + 1, 1);
    final DateTime prevFrom = DateTime(now.year, now.month - 1, 1);
    final DateTime prevTo = from;

    int prevExpense = 0;
    final Map<int, int> prevByCat = <int, int>{};
    int weekdayExpense = 0;
    int weekendExpense = 0;
    final Set<String> seenWd = <String>{};
    final Set<String> seenWe = <String>{};

    final Map<String, ({DateTime day, int income, int expense})> monthFlowMap =
        <String, ({DateTime day, int income, int expense})>{};
    for (int i = 1; i <= now.day; i++) {
      final DateTime d = DateTime(now.year, now.month, i);
      monthFlowMap['${d.year}-${d.month}-${d.day}'] =
          (day: d, income: 0, expense: 0);
    }

    final Map<String, ({DateTime month, int expense})> trendMap =
        <String, ({DateTime month, int expense})>{};
    for (int i = 0; i < 6; i++) {
      final DateTime m = DateTime(now.year, now.month - (5 - i), 1);
      trendMap['${m.year}-${m.month}'] = (month: m, expense: 0);
    }

    for (final Transaction t in db.transactions) {
      if (t.userId != userId) continue;
      final DateTime d = t.transactionDate;
      if (!d.isBefore(prevFrom) &&
          d.isBefore(prevTo) &&
          t.type == TxType.expense.value) {
        prevExpense += t.amount;
        prevByCat[t.categoryId] = (prevByCat[t.categoryId] ?? 0) + t.amount;
      }
      if (!d.isBefore(from) && d.isBefore(to)) {
        final String key = '${d.year}-${d.month}-${d.day}';
        final ({DateTime day, int income, int expense})? cur = monthFlowMap[key];
        if (cur != null) {
          monthFlowMap[key] = t.type == TxType.income.value
              ? (
                  day: cur.day,
                  income: cur.income + t.amount,
                  expense: cur.expense,
                )
              : (
                  day: cur.day,
                  income: cur.income,
                  expense: cur.expense + t.amount,
                );
        }
        if (t.type == TxType.expense.value) {
          if (d.weekday == DateTime.saturday || d.weekday == DateTime.sunday) {
            weekendExpense += t.amount;
            seenWe.add(key);
          } else {
            weekdayExpense += t.amount;
            seenWd.add(key);
          }
        }
      }
      if (t.type == TxType.expense.value) {
        final String mKey = '${d.year}-${d.month}';
        final ({DateTime month, int expense})? tb = trendMap[mKey];
        if (tb != null) {
          trendMap[mKey] = (month: tb.month, expense: tb.expense + t.amount);
        }
      }
    }

    final int total = dash.expense;
    final List<CategorySlice> categorySlices = dash.byCategory
        .map(
          (({Category category, int amount}) e) => CategorySlice(
            category: e.category,
            amount: e.amount,
            share: total == 0 ? 0 : (e.amount / total) * 100,
          ),
        )
        .toList();

    ({String name, int diff})? topRise;
    for (final ({Category category, int amount}) e in dash.byCategory) {
      final int diff = e.amount - (prevByCat[e.category.id] ?? 0);
      if (diff > 0 && (topRise == null || diff > topRise.diff)) {
        topRise = (name: e.category.name, diff: diff);
      }
    }

    final List<({DateTime month, int expense})> trend = trendMap.values.toList()
      ..sort((a, b) => a.month.compareTo(b.month));
    final int diffVsPrev = dash.expense - prevExpense;
    final double diffPercent =
        prevExpense == 0 ? 0 : ((dash.expense - prevExpense) / prevExpense) * 100;

    String comparisonSummary = 'Belum ada pembanding bulan lalu.';
    if (prevExpense > 0) {
      final String direction = diffVsPrev >= 0 ? 'naik' : 'turun';
      comparisonSummary =
          'Pengeluaran bulan ini $direction ${Format.rupiah(diffVsPrev.abs())} '
          '(${Format.percent(diffPercent.abs(), decimalDigits: 1)}) dibanding bulan lalu.';
      if (topRise != null && topRise.diff > 0) {
        comparisonSummary +=
            ' Kenaikan terbesar dari ${topRise.name} (+${Format.rupiah(topRise.diff)}).';
      }
    }

    String trendSummary = 'Pengeluaran kamu naik-turun, tidak dalam satu arah.';
    if (trend.length < 2) {
      trendSummary = 'Belum cukup data untuk tren.';
    } else {
      final List<int> values = trend.map((e) => e.expense).toList();
      bool rising = true;
      bool falling = true;
      for (int i = 1; i < values.length; i++) {
        if (values[i] < values[i - 1]) rising = false;
        if (values[i] > values[i - 1]) falling = false;
      }
      if (rising) {
        trendSummary =
            'Pengeluaran kamu meningkat dalam ${values.length} bulan terakhir.';
      } else if (falling) {
        trendSummary =
            'Pengeluaran kamu menurun dalam ${values.length} bulan terakhir.';
      }
    }

    final WeekSplit week = WeekSplit(
      weekdayExpense: weekdayExpense,
      weekendExpense: weekendExpense,
      weekdayCount: seenWd.length,
      weekendCount: seenWe.length,
    );

    String weekdayWeekendSummary =
        'Belum cukup data hari kerja vs akhir pekan.';
    if (week.weekdayCount > 0 && week.weekendCount > 0) {
      final double wd = week.weekdayExpense / week.weekdayCount;
      final double we = week.weekendExpense / week.weekendCount;
      if (we > wd * 1.2) {
        weekdayWeekendSummary =
            'Kamu menghabiskan lebih banyak di akhir pekan (${Format.rupiah(we)}/hari) '
            'dibanding hari biasa (${Format.rupiah(wd)}/hari).';
      } else if (wd > we * 1.2) {
        weekdayWeekendSummary =
            'Pengeluaran hari biasamu lebih tinggi (${Format.rupiah(wd)}/hari) '
            'dibanding akhir pekan (${Format.rupiah(we)}/hari).';
      } else {
        weekdayWeekendSummary =
            'Pengeluaran hari kerja dan akhir pekan relatif seimbang.';
      }
    }

    return AnalyticsData(
      income: dash.income,
      expense: dash.expense,
      savings: dash.savings,
      prevExpense: prevExpense,
      categorySlices: categorySlices,
      trend: trend,
      budgetRows: dash.budgets
          .map(
            (BudgetProgress b) => BudgetPerfRow(
              category: b.category,
              budget: b.budget,
              actual: b.actual,
            ),
          )
          .toList(),
      budgetUsage: dash.budgetUsagePercent,
      topRise: topRise,
      dailyFlow: monthFlowMap.values.toList()
        ..sort((a, b) => a.day.compareTo(b.day)),
      week: week,
      diffVsPrev: diffVsPrev,
      diffPercent: diffPercent,
      comparisonSummary: comparisonSummary,
      trendSummary: trendSummary,
      weekdayWeekendSummary: weekdayWeekendSummary,
    );
  });
});
