import '../core/utils/format.dart';

enum InsightSeverity { info, warning, positive }

class Insight {
  const Insight({
    required this.title,
    required this.body,
    required this.severity,
    this.actionPayload,
  });

  final String title;
  final String body;
  final InsightSeverity severity;
  final String? actionPayload;
}

class BudgetOverItem {
  const BudgetOverItem({
    required this.categoryId,
    required this.name,
    required this.budget,
    required this.actual,
  });

  final int categoryId;
  final String name;
  final int budget;
  final int actual;
}

class LowAccountItem {
  const LowAccountItem({
    required this.name,
    required this.balance,
    required this.isNegative,
  });

  final String name;
  final int balance;
  final bool isNegative;
}

class InsightInput {
  const InsightInput({
    required this.monthExpense,
    required this.prevMonthExpense,
    required this.byCategoryNow,
    required this.byCategoryPrev,
    required this.budgetOver,
    required this.weekdayExpense,
    required this.weekendExpense,
    required this.weekdayCount,
    required this.weekendCount,
    required this.todayExpense,
    required this.dailyLimit,
    required this.dailyLimitExceeded,
    required this.lowAccounts,
  });

  final int monthExpense;
  final int prevMonthExpense;
  final Map<int, int> byCategoryNow;
  final Map<int, int> byCategoryPrev;
  final List<BudgetOverItem> budgetOver;
  final int weekdayExpense;
  final int weekendExpense;
  final int weekdayCount;
  final int weekendCount;
  final int todayExpense;
  final int dailyLimit;
  final bool dailyLimitExceeded;
  final List<LowAccountItem> lowAccounts;
}

class InsightEngine {
  InsightEngine._();

  static List<Insight> generate(InsightInput input, Map<int, String> categoryNames) {
    final list = <Insight>[];

    if (input.lowAccounts.isNotEmpty) {
      final first = input.lowAccounts.first;
      list.add(
        Insight(
          title: first.isNegative ? 'Saldo ${first.name} minus' : 'Saldo ${first.name} lagi kosong',
          body: first.isNegative
              ? 'Pengeluaranmu kelewat batas sebesar ${Format.rupiah(first.balance.abs())}. Coba cek lagi catatannya atau isi saldo dulu ya.'
              : 'Saldo ${first.name} sekarang Rp0. Jangan lupa isi atau pakai dompet lain dulu.',
          severity: InsightSeverity.warning,
          actionPayload: 'accounts',
        ),
      );
    }

    if (input.budgetOver.isNotEmpty) {
      final b = input.budgetOver.first;
      list.add(
        Insight(
          title: 'Budget ${b.name} sudah kelewat',
          body:
              'Udah kepakai ${Format.rupiah(b.actual)} dari jatah ${Format.rupiah(b.budget)}. Coba tahan dulu jajan di kategori ini ya.',
          severity: InsightSeverity.warning,
          actionPayload: 'budget',
        ),
      );
    }

    if (input.dailyLimitExceeded) {
      list.add(
        Insight(
          title: 'Belanja hari ini cukup tinggi',
          body:
              'Hari ini kamu udah keluar ${Format.rupiah(input.todayExpense)}, lewat dari batas aman ${Format.rupiah(input.dailyLimit)}/hari.',
          severity: InsightSeverity.warning,
          actionPayload: 'transactions',
        ),
      );
    }

    if (input.prevMonthExpense > 0 && input.monthExpense > 0) {
      final change =
          ((input.monthExpense - input.prevMonthExpense) / input.prevMonthExpense) * 100;
      if (change <= -10) {
        list.add(
          Insight(
            title: 'Bulan ini lebih hemat',
            body:
                'Total pengeluaranmu turun ${Format.percent(change.abs())} dibanding bulan lalu. Pertahankan!',
            severity: InsightSeverity.positive,
            actionPayload: 'analytics',
          ),
        );
      } else if (change >= 15) {
        var biggestCat = '';
        var biggestDiff = 0;
        input.byCategoryNow.forEach((catId, val) {
          final diff = val - (input.byCategoryPrev[catId] ?? 0);
          if (diff > biggestDiff) {
            biggestDiff = diff;
            biggestCat = categoryNames[catId] ?? '';
          }
        });
        list.add(
          Insight(
            title: 'Pengeluaran naik dari bulan lalu',
            body: biggestCat.isNotEmpty
                ? 'Naik ${Format.percent(change)}, paling kerasa di kategori $biggestCat.'
                : 'Pengeluaran bulan ini naik ${Format.percent(change)} dari bulan lalu.',
            severity: InsightSeverity.info,
            actionPayload: 'analytics',
          ),
        );
      }
    }

    if (input.weekdayCount > 0 && input.weekendCount > 0) {
      final wdAvg = input.weekdayExpense / input.weekdayCount;
      final weAvg = input.weekendExpense / input.weekendCount;
      if (weAvg > wdAvg * 1.3) {
        list.add(
          Insight(
            title: 'Akhir pekan lebih sering jajan',
            body:
                'Rata-rata pengeluaran akhir pekan ${Format.rupiah(weAvg)}/hari, lebih tinggi dari hari kuliah (${Format.rupiah(wdAvg)}/hari).',
            severity: InsightSeverity.info,
            actionPayload: 'analytics',
          ),
        );
      }
    }

    if (list.isEmpty) {
      list.add(
        Insight(
          title: input.monthExpense == 0
              ? 'Yuk mulai catat transaksi pertamamu'
              : 'Keuanganmu masih aman terkendali',
          body: input.monthExpense == 0
              ? 'Catat uang masuk dan jajanmu tiap hari biar Budgetin Aja bisa bantu hitung batas aman harianmu.'
              : 'Belum ada kategori yang lewat jatah budget. Teruskan kebiasaan catat tiap transaksi ya.',
          severity:
              input.monthExpense == 0 ? InsightSeverity.info : InsightSeverity.positive,
          actionPayload: input.monthExpense == 0 ? 'add' : 'analytics',
        ),
      );
    }

    return list;
  }
}
