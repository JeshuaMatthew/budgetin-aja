import 'dart:math' as math;

enum HealthStatus {
  safe('Aman'),
  attention('Perlu Perhatian'),
  risk('Berisiko');

  const HealthStatus(this.label);
  final String label;
}

class ForecastResult {
  const ForecastResult({
    required this.dailyLimit,
    required this.remainingDays,
    required this.projectedEndBalance,
    required this.willRunOut,
    required this.runOutDate,
    required this.suggestedReduction,
    required this.status,
  });

  final int dailyLimit;
  final int remainingDays;
  final int projectedEndBalance;
  final bool willRunOut;
  final DateTime? runOutDate;
  final int suggestedReduction;
  final HealthStatus status;
}

class ForecastCalculator {
  ForecastCalculator._();

  static ForecastResult calculate({
    required int balance,
    required DateTime now,
    required int monthExpense,
    required int monthIncome,
    required double budgetUsage,
  }) {
    final int daysInMonth = DateTime(now.year, now.month + 1, 0).day;
    final int remainingDays = math.max(1, daysInMonth - now.day + 1);
    final int elapsedDays = math.max(1, now.day);

    final int dailyLimit =
        balance <= 0 ? 0 : (balance / remainingDays).floor();
    final double avgDailyBurn = monthExpense / elapsedDays;
    final int projectedEndBalance =
        (balance - avgDailyBurn * (remainingDays - 1)).round();

    bool willRunOut = false;
    DateTime? runOutDate;
    int suggestedReduction = 0;

    if (balance <= 0) {
      willRunOut = true;
      runOutDate = DateTime(now.year, now.month, now.day);
      suggestedReduction = avgDailyBurn.round();
    } else if (projectedEndBalance < 0 && avgDailyBurn > 0) {
      willRunOut = true;
      final int daysUntilEmpty = math.max(1, (balance / avgDailyBurn).floor());
      runOutDate = DateTime(now.year, now.month, now.day)
          .add(Duration(days: daysUntilEmpty));
      suggestedReduction = math.max(0, (avgDailyBurn - dailyLimit).ceil());
    }

    HealthStatus status = HealthStatus.safe;
    if (balance <= 0 || willRunOut || budgetUsage >= 100) {
      status = HealthStatus.risk;
    } else if (budgetUsage >= 80 ||
        (monthIncome > 0 && monthExpense > monthIncome * 0.85) ||
        (dailyLimit > 0 && avgDailyBurn > dailyLimit * 1.15)) {
      status = HealthStatus.attention;
    }

    return ForecastResult(
      dailyLimit: dailyLimit,
      remainingDays: remainingDays,
      projectedEndBalance: projectedEndBalance,
      willRunOut: willRunOut,
      runOutDate: runOutDate,
      suggestedReduction: suggestedReduction,
      status: status,
    );
  }
}
