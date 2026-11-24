import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/utils/format.dart';
import '../data/app_database.dart';
import '../data/finance_repository.dart';
import '../data/providers.dart';
import '../domain/forecast.dart';
import '../domain/insight.dart';

class BudgetProgress {
  const BudgetProgress({
    required this.category,
    required this.budget,
    required this.actual,
    required this.percent,
    required this.remaining,
    required this.isOver,
  });

  final Category category;
  final int budget;
  final int actual;
  final double percent;
  final int remaining;
  final bool isOver;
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
  final List<({Category category, int amount})> byCategory;
  final List<BudgetProgress> budgets;
  final List<Insight> insights;
  final List<({DateTime day, int income, int expense})> dailyFlow;
  final List<Transaction> recent;
  final double budgetUsagePercent;
  final int todayExpense;
  final User user;
  final int accountCount;
  final List<AccountWithBalance> accounts;
  final List<AccountWithBalance> lowBalanceAccounts;
  final int savings;
}

final StreamProvider<DashboardData?> dashboardProvider =
    StreamProvider<DashboardData?>((Ref ref) {
  final int? userId = ref.watch(currentUserProvider);
  if (userId == null) return Stream<DashboardData?>.value(null);
  final AppDatabase db = ref.watch(appDatabaseProvider);

  return db.watch(() {
    final User? user =
        db.users.where((User u) => u.id == userId).firstOrNull;
    if (user == null) return null;

    final DateTime now = DateTime.now();
    final DateTime from = Month.firstDay(now);
    final DateTime to = DateTime(now.year, now.month + 1, 1);
    final DateTime prevFrom = DateTime(now.year, now.month - 1, 1);
    final DateTime prevTo = from;

    final List<Category> userCategories =
        db.categories.where((Category c) => c.userId == userId).toList();
    final Map<int, Category> catById = <int, Category>{
      for (final Category c in userCategories) c.id: c,
    };
    final Map<int, String> catNames = <int, String>{
      for (final Category c in userCategories) c.id: c.name,
    };

    final List<Transaction> userTx = db.transactions
        .where((Transaction t) => t.userId == userId)
        .toList()
      ..sort((a, b) {
        final int dt = b.transactionDate.compareTo(a.transactionDate);
        return dt != 0 ? dt : b.id.compareTo(a.id);
      });

    int monthIncome = 0;
    int monthExpense = 0;
    int prevExpense = 0;
    int todayExpense = 0;

    final Map<int, int> actualByCat = <int, int>{};
    final Map<int, int> prevByCat = <int, int>{};

    int weekdayExpense = 0;
    int weekendExpense = 0;
    final Set<String> seenWd = <String>{};
    final Set<String> seenWe = <String>{};
    final String todayKey = '${now.year}-${now.month}-${now.day}';

    for (final Transaction t in userTx) {
      final DateTime d = t.transactionDate;
      if (!d.isBefore(from) && d.isBefore(to)) {
        if (t.type == TxType.income.value) {
          monthIncome += t.amount;
        } else {
          monthExpense += t.amount;
          actualByCat[t.categoryId] =
              (actualByCat[t.categoryId] ?? 0) + t.amount;
          final String dKey = '${d.year}-${d.month}-${d.day}';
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
      } else if (!d.isBefore(prevFrom) && d.isBefore(prevTo)) {
        if (t.type == TxType.expense.value) {
          prevExpense += t.amount;
          prevByCat[t.categoryId] = (prevByCat[t.categoryId] ?? 0) + t.amount;
        }
      }
    }

    final List<({Category category, int amount})> byCategory =
        <({Category category, int amount})>[
      for (final MapEntry<int, int> entry in actualByCat.entries)
        if (catById.containsKey(entry.key))
          (category: catById[entry.key]!, amount: entry.value),
    ]..sort((a, b) => b.amount.compareTo(a.amount));

    final DateTime flowStart = DateTime(now.year, now.month, now.day - 30);
    final Map<String, ({DateTime day, int income, int expense})> flowMap =
        <String, ({DateTime day, int income, int expense})>{};
    for (int i = 0; i <= 30; i++) {
      final DateTime day =
          DateTime(flowStart.year, flowStart.month, flowStart.day + i);
      flowMap['${day.year}-${day.month}-${day.day}'] =
          (day: day, income: 0, expense: 0);
    }
    for (final Transaction t in userTx) {
      final DateTime d = t.transactionDate;
      final String k = '${d.year}-${d.month}-${d.day}';
      final ({DateTime day, int income, int expense})? cur = flowMap[k];
      if (cur != null) {
        flowMap[k] = t.type == TxType.income.value
            ? (day: cur.day, income: cur.income + t.amount, expense: cur.expense)
            : (
                day: cur.day,
                income: cur.income,
                expense: cur.expense + t.amount,
              );
      }
    }
    final List<({DateTime day, int income, int expense})> dailyFlow =
        flowMap.values.toList()..sort((a, b) => a.day.compareTo(b.day));

    final int mk = Month.key(now);
    final List<Budget> monthBudgets = db.budgets
        .where((Budget b) => b.userId == userId && b.monthKey == mk)
        .toList();

    final List<BudgetProgress> progress = <BudgetProgress>[];
    int totalBudget = 0;
    int totalUsed = 0;
    for (final Budget b in monthBudgets) {
      final Category? cat = catById[b.categoryId];
      if (cat == null) continue;
      final int actual = actualByCat[b.categoryId] ?? 0;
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
    final double budgetUsagePercent =
        totalBudget == 0 ? 0 : (totalUsed / totalBudget) * 100;

    final List<Account> userAccounts = db.accounts
        .where((Account a) => a.userId == userId)
        .toList()
      ..sort((a, b) => a.id.compareTo(b.id));
    final List<AccountWithBalance> accountsWithBal = <AccountWithBalance>[];
    int totalBalance = 0;
    for (final Account acc in userAccounts) {
      int net = 0;
      for (final Transaction t in userTx) {
        if (t.accountId == acc.id) {
          net += t.type == TxType.income.value ? t.amount : -t.amount;
        }
      }
      final int bal = acc.openingBalance + net;
      totalBalance += bal;
      accountsWithBal.add(AccountWithBalance(account: acc, balance: bal));
    }

    final ForecastResult forecast = ForecastCalculator.calculate(
      balance: totalBalance,
      now: now,
      monthExpense: monthExpense,
      monthIncome: monthIncome,
      budgetUsage: budgetUsagePercent,
    );

    final List<AccountWithBalance> lowAccounts =
        accountsWithBal.where((AccountWithBalance a) => a.isLowOrDepleted).toList();

    final List<Insight> insights = InsightEngine.generate(
      InsightInput(
        monthExpense: monthExpense,
        prevMonthExpense: prevExpense,
        byCategoryNow: actualByCat,
        byCategoryPrev: prevByCat,
        budgetOver: progress
            .where((BudgetProgress p) => p.isOver && p.budget > 0)
            .map(
              (BudgetProgress p) => (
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
        dailyLimitExceeded:
            forecast.dailyLimit > 0 && todayExpense > forecast.dailyLimit,
        lowAccounts: lowAccounts
            .map(
              (AccountWithBalance a) => (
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
      recent: userTx.take(8).toList(),
      budgetUsagePercent: budgetUsagePercent,
      todayExpense: todayExpense,
      user: user,
      accountCount: userAccounts.length,
      accounts: accountsWithBal,
      lowBalanceAccounts: lowAccounts,
      savings: monthIncome - monthExpense,
    );
  });
});
