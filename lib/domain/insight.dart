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
  final List<({int categoryId, String name, int budget, int actual})> budgetOver;
  final int weekdayExpense;
  final int weekendExpense;
  final int weekdayCount;
  final int weekendCount;
  final int todayExpense;
  final int dailyLimit;
  final bool dailyLimitExceeded;
  final List<({String name, int balance, bool isNegative})> lowAccounts;
}

class InsightEngine {
  InsightEngine._();

  static List<Insight> generate(
    InsightInput input,
    Map<int, String> categoryNames,
  ) {
    final List<Insight> list = <Insight>[];

    if (input.lowAccounts.isNotEmpty) {
      final first = input.lowAccounts.first;
      list.add(
        Insight(
          title: first.isNegative
              ? 'Saldo ${first.name} minus'
              : 'Saldo ${first.name} kosong',
          body: first.isNegative
              ? 'Pengeluaran melebihi saldo sebesar ${Format.rupiah(first.balance.abs())}. Cek kembali transaksi atau top-up.'
              : 'Saldo ${first.name} saat ini Rp0. Isi saldo atau gunakan akun lain.',
          severity: InsightSeverity.warning,
          actionPayload: 'accounts',
        ),
      );
    }

    if (input.budgetOver.isNotEmpty) {
      final b = input.budgetOver.first;
      list.add(
        Insight(
          title: 'Budget ${b.name} terlampaui',
          body:
              'Terpakai ${Format.rupiah(b.actual)} dari batas ${Format.rupiah(b.budget)}. Pertimbangkan menunda pengeluaran kategori ini.',
          severity: InsightSeverity.warning,
          actionPayload: 'budget',
        ),
      );
    }

    if (input.dailyLimitExceeded) {
      list.add(
        Insight(
          title: 'Pengeluaran hari ini di atas batas',
          body:
              'Hari ini kamu sudah belanja ${Format.rupiah(input.todayExpense)} (batas harian ${Format.rupiah(input.dailyLimit)}).',
          severity: InsightSeverity.warning,
          actionPayload: 'transactions',
        ),
      );
    }

    if (input.prevMonthExpense > 0 && input.monthExpense > 0) {
      final double change =
          ((input.monthExpense - input.prevMonthExpense) /
                  input.prevMonthExpense) *
              100;
      if (change <= -10) {
        list.add(
          Insight(
            title: 'Pengeluaran lebih hemat bulan ini',
            body:
                'Total pengeluaranmu turun ${Format.percent(change.abs())} dibanding bulan lalu.',
            severity: InsightSeverity.positive,
            actionPayload: 'analytics',
          ),
        );
      } else if (change >= 15) {
        String biggestCat = '';
        int biggestDiff = 0;
        for (final MapEntry<int, int> e in input.byCategoryNow.entries) {
          final int diff = e.value - (input.byCategoryPrev[e.key] ?? 0);
          if (diff > biggestDiff) {
            biggestDiff = diff;
            biggestCat = categoryNames[e.key] ?? '';
          }
        }
        list.add(
          Insight(
            title: 'Pengeluaran naik dibanding bulan lalu',
            body: biggestCat.isNotEmpty
                ? 'Naik ${Format.percent(change)} terutama di kategori $biggestCat.'
                : 'Pengeluaran bulan ini naik ${Format.percent(change)} dari bulan lalu.',
            severity: InsightSeverity.info,
            actionPayload: 'analytics',
          ),
        );
      }
    }

    if (input.weekdayCount > 0 && input.weekendCount > 0) {
      final double wdAvg = input.weekdayExpense / input.weekdayCount;
      final double weAvg = input.weekendExpense / input.weekendCount;
      if (weAvg > wdAvg * 1.3) {
        list.add(
          Insight(
            title: 'Akhir pekan lebih boros',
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
              ? 'Mulai catat pengeluaran pertamamu'
              : 'Keuanganmu cukup terkendali',
          body: input.monthExpense == 0
              ? 'Catat pemasukan dan pengeluaran harian agar Budgetin Aja bisa menghitung batas harian dan insight otomatis.'
              : 'Belum ada kategori yang melewati budget. Pertahankan kebiasaan mencatat setiap transaksi.',
          severity: input.monthExpense == 0
              ? InsightSeverity.info
              : InsightSeverity.positive,
          actionPayload: input.monthExpense == 0 ? 'add' : 'analytics',
        ),
      );
    }

    return list;
  }
}
