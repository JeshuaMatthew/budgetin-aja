enum HealthStatus {
  safe('Aman'),
  attention('Hati-hati'),
  risk('Rawan Tipis');

  const HealthStatus(this.label);
  final String label;
}

class ForecastResult {
  const ForecastResult({
    required this.dailyLimit,
    required this.remainingDays,
    required this.projectedEndBalance,
    required this.willRunOut,
    this.runOutDate,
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
    final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
    final remainingDays = (daysInMonth - now.day + 1).clamp(1, 31);
    final elapsedDays = now.day.clamp(1, 31);

    final dailyLimit = balance <= 0 ? 0 : (balance ~/ remainingDays);
    final avgDailyBurn = monthExpense / elapsedDays;
    final projectedEndBalance = (balance - avgDailyBurn * (remainingDays - 1)).round();

    var willRunOut = false;
    DateTime? runOutDate;
    var suggestedReduction = 0;

    if (balance <= 0) {
      willRunOut = true;
      runOutDate = DateTime(now.year, now.month, now.day);
      suggestedReduction = avgDailyBurn.round();
    } else if (projectedEndBalance < 0 && avgDailyBurn > 0) {
      willRunOut = true;
      final daysUntilEmpty = (balance ~/ avgDailyBurn).clamp(1, 365);
      runOutDate = DateTime(now.year, now.month, now.day + daysUntilEmpty);
      suggestedReduction = (avgDailyBurn - dailyLimit).ceil().clamp(0, 1 << 30);
    }

    var status = HealthStatus.safe;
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
