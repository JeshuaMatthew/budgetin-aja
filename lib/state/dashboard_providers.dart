import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/utils/format.dart';
import '../data/app_database.dart';
import '../data/finance_repository.dart';
import '../data/providers.dart';
import '../domain/forecast.dart';
import '../domain/insight.dart';

class DailyFlowPoint {
  const DailyFlowPoint({
    required this.day,
    required this.income,
    required this.expense,
  });

  final DateTime day;
  final int income;
  final int expense;
}

class BudgetProgress {
  const BudgetProgress({
    required this.category,
    required this.budget,
    required this.actual,
    required this.percent,
    required this.remaining,
    required this.isOver,
  });

  final CategoryModel category;
  final int budget;
  final int actual;
  final double percent;
  final int remaining;
  final bool isOver;
}

class CategoryAmount {
  const CategoryAmount({required this.category, required this.amount});

  final CategoryModel category;
  final int amount;
}

class DashboardData {
  const DashboardData({
    required this.balance,
    required this.income,
    required this.expense,
    required this.forecast,
    required this.byCategory,
    required this.budgets,
    required this.insights,
    required this.dailyFlow,
    required this.recent,
    required this.budgetUsagePercent,
    required this.todayExpense,
    required this.user,
    required this.accountCount,
    required this.accounts,
    required this.lowBalanceAccounts,
    required this.savings,
  });

  final int balance;
  final int income;
  final int expense;
  final ForecastResult forecast;
  final List<CategoryAmount> byCategory;
  final List<BudgetProgress> budgets;
  final List<Insight> insights;
  final List<DailyFlowPoint> dailyFlow;
  final List<TransactionModel> recent;
  final double budgetUsagePercent;
  final int todayExpense;
  final AppUser user;
  final int accountCount;
  final List<AccountWithBalance> accounts;
  final List<AccountWithBalance> lowBalanceAccounts;
  final int savings;
}

final dashboardProvider = Provider<DashboardData?>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null) return null;

  final accounts = ref.watch(accountsProvider);
  final accountsWithBal = ref.watch(accountsWithBalanceProvider);
  final categories = ref.watch(categoriesProvider);
  final monthBudgets = ref.watch(monthBudgetsProvider);
  final transactions = ref.watch(transactionsProvider);

  final now = DateTime.now();
  final from = Month.firstDay(now);
  final to = DateTime(now.year, now.month + 1, 1);
  final prevFrom = DateTime(now.year, now.month - 1, 1);
  final prevTo = from;

  final catById = {for (final c in categories) c.id: c};
  final catNames = {for (final c in categories) c.id: c.name};

  var monthIncome = 0;
  var monthExpense = 0;
  var prevExpense = 0;
  var todayExpense = 0;
  final actualByCat = <int, int>{};
  final prevByCat = <int, int>{};

  var weekdayExpense = 0;
  var weekendExpense = 0;
  final seenWd = <String>{};
  final seenWe = <String>{};
  final todayKey = '${now.year}-${now.month}-${now.day}';

  for (final t in transactions) {
    final d = t.transactionDate;
    if (!d.isBefore(from) && d.isBefore(to)) {
      if (t.type == TxType.income) {
        monthIncome += t.amount;
      } else {
        monthExpense += t.amount;
        actualByCat[t.categoryId] = (actualByCat[t.categoryId] ?? 0) + t.amount;
        final dKey = '${d.year}-${d.month}-${d.day}';
        if (dKey == todayKey) {
          todayExpense += t.amount;
        }
        if (d.weekday == DateTime.saturday || d.weekday == DateTime.sunday) {
          weekendExpense += t.amount;
          seenWe.add(dKey);
        } else {
          weekdayExpense += t.amount;
          seenWd.add(dKey);
        }
      }
    } else if (!d.isBefore(prevFrom) && d.isBefore(prevTo) && t.type == TxType.expense) {
      prevExpense += t.amount;
      prevByCat[t.categoryId] = (prevByCat[t.categoryId] ?? 0) + t.amount;
    }
  }

  final byCategory = actualByCat.entries
      .where((e) => catById.containsKey(e.key))
      .map((e) => CategoryAmount(category: catById[e.key]!, amount: e.value))
      .toList()
    ..sort((a, b) => b.amount.compareTo(a.amount));

  final flowStart = DateTime(now.year, now.month, now.day - 30);
  final flowMap = <String, DailyFlowPoint>{};
  for (var i = 0; i <= 30; i++) {
    final day = DateTime(flowStart.year, flowStart.month, flowStart.day + i);
    flowMap['${day.year}-${day.month}-${day.day}'] = DailyFlowPoint(
      day: day,
      income: 0,
      expense: 0,
    );
  }
  for (final t in transactions) {
    final d = t.transactionDate;
    final k = '${d.year}-${d.month}-${d.day}';
    final cur = flowMap[k];
    if (cur != null) {
      flowMap[k] = t.type == TxType.income
          ? DailyFlowPoint(day: cur.day, income: cur.income + t.amount, expense: cur.expense)
          : DailyFlowPoint(day: cur.day, income: cur.income, expense: cur.expense + t.amount);
    }
  }
  final dailyFlow = flowMap.values.toList()..sort((a, b) => a.day.compareTo(b.day));

  final progress = <BudgetProgress>[];
  var totalBudget = 0;
  var totalUsed = 0;
  for (final b in monthBudgets) {
    final cat = catById[b.categoryId];
    if (cat == null) continue;
    final actual = actualByCat[b.categoryId] ?? 0;
    progress.add(
      BudgetProgress(
        category: cat,
        budget: b.amount,
        actual: actual,
        percent: b.amount == 0 ? 0 : (actual / b.amount) * 100,
        remaining: b.amount - actual,
        isOver: actual > b.amount,
      ),
    );
    totalBudget += b.amount;
    totalUsed += actual > b.amount ? b.amount : actual;
  }
  final budgetUsagePercent = totalBudget == 0 ? 0.0 : (totalUsed / totalBudget) * 100;

  var totalBalance = 0;
  for (final a in accountsWithBal) {
    totalBalance += a.balance;
  }

  final forecast = ForecastCalculator.calculate(
    balance: totalBalance,
    now: now,
    monthExpense: monthExpense,
    monthIncome: monthIncome,
    budgetUsage: budgetUsagePercent,
  );

  final lowAccounts = accountsWithBal.where((a) => a.isLowOrDepleted).toList();

  final insights = InsightEngine.generate(
    InsightInput(
      monthExpense: monthExpense,
      prevMonthExpense: prevExpense,
      byCategoryNow: actualByCat,
      byCategoryPrev: prevByCat,
      budgetOver: progress
          .where((p) => p.isOver && p.budget > 0)
          .map(
            (p) => BudgetOverItem(
              categoryId: p.category.id,
              name: p.category.name,
              budget: p.budget,
              actual: p.actual,
            ),
          )
          .toList(),
      weekdayExpense: weekdayExpense,
      weekendExpense: weekendExpense,
      weekdayCount: seenWd.length,
      weekendCount: seenWe.length,
      todayExpense: todayExpense,
      dailyLimit: forecast.dailyLimit,
      dailyLimitExceeded: forecast.dailyLimit > 0 && todayExpense > forecast.dailyLimit,
      lowAccounts: lowAccounts
          .map(
            (a) => LowAccountItem(
              name: a.account.name,
              balance: a.balance,
              isNegative: a.isNegative,
            ),
          )
          .toList(),
    ),
    catNames,
  );

  return DashboardData(
    balance: totalBalance,
    income: monthIncome,
    expense: monthExpense,
    forecast: forecast,
    byCategory: byCategory,
    budgets: progress,
    insights: insights,
    dailyFlow: dailyFlow,
    recent: transactions.take(8).toList(),
    budgetUsagePercent: budgetUsagePercent,
    todayExpense: todayExpense,
    user: user,
    accountCount: accounts.length,
    accounts: accountsWithBal,
    lowBalanceAccounts: lowAccounts,
    savings: monthIncome - monthExpense,
  );
});
