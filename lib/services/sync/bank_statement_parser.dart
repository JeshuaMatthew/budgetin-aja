import '../../data/app_database.dart';
import 'notification_parser.dart';

class ParsedStatementItem {
  const ParsedStatementItem({
    required this.date,
    required this.description,
    required this.amount,
    required this.type,
    this.suggestedCategoryKeyword,
  });

  final DateTime date;
  final String description;
  final int amount;
  final String type;
  final String? suggestedCategoryKeyword;
}

class BankStatementParser {
  BankStatementParser._();

  static DateTime? _tryParseDate(String s) {
    final m1 = RegExp(r'^(\d{1,2})[/-](\d{1,2})[/-](\d{2,4})$').firstMatch(s);
    if (m1 != null) {
      final d = int.parse(m1.group(1)!);
      final m = int.parse(m1.group(2)!);
      var y = int.parse(m1.group(3)!);
      if (y < 100) y += 2000;
      if (m >= 1 && m <= 12 && d >= 1 && d <= 31) {
        return DateTime(y, m, d);
      }
    }

    final m2 = RegExp(r'^(\d{4})[/-](\d{1,2})[/-](\d{1,2})$').firstMatch(s);
    if (m2 != null) {
      final y = int.parse(m2.group(1)!);
      final m = int.parse(m2.group(2)!);
      final d = int.parse(m2.group(3)!);
      if (m >= 1 && m <= 12 && d >= 1 && d <= 31) {
        return DateTime(y, m, d);
      }
    }
    return null;
  }

  static int? _tryParseAmount(String s) {
    var clean = s.replaceAll(RegExp(r'(?:rp|idr)', caseSensitive: false), '').trim();
    clean = clean.replaceAll(RegExp(r'[,.]\d{2}$'), '');
    final digits = clean.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return null;
    if (!RegExp(r'^[Rr]?[Pp]?\s*[-+]?[0-9.,]+$').hasMatch(s.trim())) return null;
    return int.tryParse(digits);
  }

  static List<ParsedStatementItem> parseText(String text) {
    final results = <ParsedStatementItem>[];
    final lines = text.split(RegExp(r'\r?\n'));

    for (final rawLine in lines) {
      final line = rawLine.trim();
      if (line.isEmpty) continue;

      final parts = line
          .split(RegExp(r'[,;\t|]'))
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      if (parts.length < 2) continue;

      var date = DateTime.now();
      int? amount;
      var type = TxType.expense;
      final descParts = <String>[];

      for (final part in parts) {
        final parsedDate = _tryParseDate(part);
        if (parsedDate != null) {
          date = parsedDate;
          continue;
        }
        final upper = part.toUpperCase();
        if (upper == 'CR' ||
            upper == 'KREDIT' ||
            upper == 'CREDIT' ||
            upper == 'MASUK' ||
            upper == '+') {
          type = TxType.income;
          continue;
        }
        if (upper == 'DB' || upper == 'DEBIT' || upper == 'KELUAR' || upper == '-') {
          type = TxType.expense;
          continue;
        }
        final parsedAmount = _tryParseAmount(part);
        if (parsedAmount != null && parsedAmount > 0 && amount == null) {
          amount = parsedAmount;
          continue;
        }
        descParts.add(part);
      }

      if (amount == null || amount <= 0) continue;

      final desc = descParts.isEmpty ? 'Mutasi rekening' : descParts.join(' ');
      final lower = desc.toLowerCase();
      if (!line.toUpperCase().contains('DB') &&
          !line.toUpperCase().contains('CR') &&
          (lower.contains('kiriman') ||
              lower.contains('transfer masuk') ||
              lower.contains('gaji'))) {
        type = TxType.income;
      }

      results.add(
        ParsedStatementItem(
          date: date,
          description: desc,
          amount: amount,
          type: type,
          suggestedCategoryKeyword: NotificationParser.detectCategoryKeyword(lower, type),
        ),
      );
    }

    return results;
  }
}
