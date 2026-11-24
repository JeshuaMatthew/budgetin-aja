import 'dart:convert';

import '../../core/utils/format.dart';
import '../../data/app_database.dart';

class ReportExporter {
  ReportExporter._();

  static String toCsv({
    required List<Transaction> transactions,
    required Map<int, Category> categoryById,
    required Map<int, String> accountNames,
  }) {
    final StringBuffer sb = StringBuffer();
    sb.writeln('Tanggal,Tipe,Kategori,Akun,Nominal,Catatan');

    final List<Transaction> sorted = List<Transaction>.from(transactions)
      ..sort((Transaction a, Transaction b) =>
          b.transactionDate.compareTo(a.transactionDate));

    for (final Transaction t in sorted) {
      final String date = Format.date(t.transactionDate);
      final String type = t.type == TxType.income.value ? 'Pemasukan' : 'Pengeluaran';
      final String category = categoryById[t.categoryId]?.name ?? 'Lainnya';
      final String account = accountNames[t.accountId] ?? 'Akun';
      final String note = (t.description ?? '').replaceAll('\n', ' ').trim();
      sb.writeln(
        '${_csvCell(date)},'
        '${_csvCell(type)},'
        '${_csvCell(category)},'
        '${_csvCell(account)},'
        '${t.amount},'
        '${_csvCell(note)}',
      );
    }
    return sb.toString();
  }

  static String toJson({
    required String userName,
    required List<Transaction> transactions,
    required Map<int, Category> categoryById,
    required Map<int, String> accountNames,
    DateTime? exportedAt,
  }) {
    final DateTime now = exportedAt ?? DateTime.now();
    int totalIncome = 0;
    int totalExpense = 0;

    final List<Transaction> sorted = List<Transaction>.from(transactions)
      ..sort((Transaction a, Transaction b) =>
          b.transactionDate.compareTo(a.transactionDate));

    final List<Map<String, dynamic>> rows = <Map<String, dynamic>>[];
    for (final Transaction t in sorted) {
      if (t.type == TxType.income.value) {
        totalIncome += t.amount;
      } else {
        totalExpense += t.amount;
      }
      rows.add(<String, dynamic>{
        'id': t.id,
        'date': t.transactionDate.toIso8601String(),
        'type': t.type,
        'category': categoryById[t.categoryId]?.name ?? 'Lainnya',
        'account': accountNames[t.accountId] ?? 'Akun',
        'amount': t.amount,
        'description': t.description,
      });
    }

    return const JsonEncoder.withIndent('  ').convert(<String, dynamic>{
      'app': 'Budgetin Aja',
      'user': userName,
      'exportedAt': now.toIso8601String(),
      'summary': <String, int>{
        'totalIncome': totalIncome,
        'totalExpense': totalExpense,
        'netCashFlow': totalIncome - totalExpense,
        'transactionCount': sorted.length,
      },
      'transactions': rows,
    });
  }

  static String _csvCell(String raw) {
    final bool needsQuote =
        raw.contains(',') || raw.contains('"') || raw.contains('\n');
    if (!needsQuote) return raw;
    return '"${raw.replaceAll('"', '""')}"';
  }
}
