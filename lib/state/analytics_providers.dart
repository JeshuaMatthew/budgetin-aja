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

  final CategoryModel category;
  final int amount;
  final double share;
}

class MonthlyTrendPoint {
  const MonthlyTrendPoint({required this.month, required this.expense});

  final DateTime month;
  final int expense;
}

class BudgetPerfRow {
  const BudgetPerfRow({
    required this.category,
    required this.budget,
    required this.actual,
  });

  final CategoryModel category;
  final int budget;
  final int actual;
}

class TopRiseCategory {
  const TopRiseCategory({required this.name, required this.diff});

  final String name;
  final int diff;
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
    this.topRise,
    required this.dailyFlow,
    required this.weekdayExpense,
    required this.weekendExpense,
    required this.weekdayCount,
    required this.weekendCount,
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
  final List<MonthlyTrendPoint> trend;
  final List<BudgetPerfRow> budgetRows;
  final double budgetUsage;
  final TopRiseCategory? topRise;
  final List<DailyFlowPoint> dailyFlow;
  final int weekdayExpense;
  final int weekendExpense;
  final int weekdayCount;
  final int weekendCount;
  final int diffVsPrev;
  final double diffPercent;
  final String comparisonSummary;
  final String trendSummary;
  final String weekdayWeekendSummary;
}

final analyticsProvider = Provider<AnalyticsData?>((ref) {
  final dashboard = ref.watch(dashboardProvider);
  if (dashboard == null) return null;
  final transactions = ref.watch(transactionsProvider);

  final now = DateTime.now();
  final from = Month.firstDay(now);
  final to = DateTime(now.year, now.month + 1, 1);
  final prevFrom = DateTime(now.year, now.month - 1, 1);
  final prevTo = from;

  var prevExpense = 0;
  final prevByCat = <int, int>{};
  var weekdayExpense = 0;
  var weekendExpense = 0;
  final seenWd = <String>{};
  final seenWe = <String>{};

  final monthFlowMap = <String, DailyFlowPoint>{};
  for (var i = 1; i <= now.day; i++) {
    final d = DateTime(now.year, now.month, i);
    monthFlowMap['${d.year}-${d.month}-${d.day}'] = DailyFlowPoint(
      day: d,
      income: 0,
      expense: 0,
    );
  }

  final trendMap = <String, MonthlyTrendPoint>{};
  for (var i = 0; i < 6; i++) {
    final m = DateTime(now.year, now.month - (5 - i), 1);
    trendMap['${m.year}-${m.month}'] = MonthlyTrendPoint(month: m, expense: 0);
  }

  for (final t in transactions) {
    final d = t.transactionDate;
    if (!d.isBefore(prevFrom) && d.isBefore(prevTo) && t.type == TxType.expense) {
      prevExpense += t.amount;
      prevByCat[t.categoryId] = (prevByCat[t.categoryId] ?? 0) + t.amount;
    }
    if (!d.isBefore(from) && d.isBefore(to)) {
      final key = '${d.year}-${d.month}-${d.day}';
      final cur = monthFlowMap[key];
      if (cur != null) {
        monthFlowMap[key] = t.type == TxType.income
            ? DailyFlowPoint(day: cur.day, income: cur.income + t.amount, expense: cur.expense)
            : DailyFlowPoint(day: cur.day, income: cur.income, expense: cur.expense + t.amount);
      }
      if (t.type == TxType.expense) {
        if (d.weekday == DateTime.saturday || d.weekday == DateTime.sunday) {
          weekendExpense += t.amount;
          seenWe.add(key);
        } else {
          weekdayExpense += t.amount;
          seenWd.add(key);
        }
      }
    }
    if (t.type == TxType.expense) {
      final mKey = '${d.year}-${d.month}';
      final tb = trendMap[mKey];
      if (tb != null) {
        trendMap[mKey] = MonthlyTrendPoint(month: tb.month, expense: tb.expense + t.amount);
      }
    }
  }

  final total = dashboard.expense;
  final categorySlices = dashboard.byCategory
      .map(
        (e) => CategorySlice(
          category: e.category,
          amount: e.amount,
          share: total == 0 ? 0 : (e.amount / total) * 100,
        ),
      )
      .toList();

  TopRiseCategory? topRise;
  for (final e in dashboard.byCategory) {
    final diff = e.amount - (prevByCat[e.category.id] ?? 0);
    if (diff > 0 && (topRise == null || diff > topRise.diff)) {
      topRise = TopRiseCategory(name: e.category.name, diff: diff);
    }
  }

  final trend = trendMap.values.toList()..sort((a, b) => a.month.compareTo(b.month));
  final diffVsPrev = dashboard.expense - prevExpense;
  final diffPercent =
      prevExpense == 0 ? 0.0 : ((dashboard.expense - prevExpense) / prevExpense) * 100;

  var comparisonSummary = 'Belum ada data bulan lalu buat dibandingin.';
  if (prevExpense > 0) {
    final direction = diffVsPrev >= 0 ? 'naik' : 'turun';
    comparisonSummary =
        'Pengeluaran bulan ini $direction ${Format.rupiah(diffVsPrev.abs())} (${Format.percent(diffPercent.abs(), 1)}) dari bulan lalu.';
    if (topRise != null && topRise.diff > 0) {
      comparisonSummary +=
          ' Paling kerasa naiknya di ${topRise.name} (+${Format.rupiah(topRise.diff)}).';
    }
  }

  var trendSummary = 'Pengeluaranmu masih naik-turun tiap bulan.';
  if (trend.length < 2) {
    trendSummary = 'Bulan depan datanya bakal makin lengkap buat lihat tren.';
  } else {
    final values = trend.map((e) => e.expense).toList();
    var rising = true;
    var falling = true;
    for (var i = 1; i < values.length; i++) {
      if (values[i] < values[i - 1]) rising = false;
      if (values[i] > values[i - 1]) falling = false;
    }
    if (rising) {
      trendSummary = 'Pengeluaranmu cenderung naik dalam ${values.length} bulan terakhir.';
    } else if (falling) {
      trendSummary = 'Pengeluaranmu cenderung turun dalam ${values.length} bulan terakhir.';
    }
  }

  var weekdayWeekendSummary = 'Datanya belum cukup buat bandingin hari kuliah dan akhir pekan.';
  if (seenWd.isNotEmpty && seenWe.isNotEmpty) {
    final wd = weekdayExpense / seenWd.length;
    final we = weekendExpense / seenWe.length;
    if (we > wd * 1.2) {
      weekdayWeekendSummary =
          'Kamu lebih banyak belanja di akhir pekan (${Format.rupiah(we)}/hari) daripada hari biasa (${Format.rupiah(wd)}/hari).';
    } else if (wd > we * 1.2) {
      weekdayWeekendSummary =
          'Pengeluaran hari biasamu lebih tinggi (${Format.rupiah(wd)}/hari) dibanding akhir pekan (${Format.rupiah(we)}/hari).';
    } else {
      weekdayWeekendSummary = 'Pengeluaran hari kuliah dan akhir pekanmu cukup seimbang.';
    }
  }

  return AnalyticsData(
    income: dashboard.income,
    expense: dashboard.expense,
    savings: dashboard.savings,
    prevExpense: prevExpense,
    categorySlices: categorySlices,
    trend: trend,
    budgetRows: dashboard.budgets
        .map(
          (b) => BudgetPerfRow(
            category: b.category,
            budget: b.budget,
            actual: b.actual,
          ),
        )
        .toList(),
    budgetUsage: dashboard.budgetUsagePercent,
    topRise: topRise,
    dailyFlow: monthFlowMap.values.toList()..sort((a, b) => a.day.compareTo(b.day)),
    weekdayExpense: weekdayExpense,
    weekendExpense: weekendExpense,
    weekdayCount: seenWd.length,
    weekendCount: seenWe.length,
    diffVsPrev: diffVsPrev,
    diffPercent: diffPercent,
    comparisonSummary: comparisonSummary,
    trendSummary: trendSummary,
    weekdayWeekendSummary: weekdayWeekendSummary,
  );
});
