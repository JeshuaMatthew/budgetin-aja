import '../../data/app_database.dart';

class ParsedReceiptDraft {
  const ParsedReceiptDraft({
    required this.description,
    required this.amount,
    required this.date,
    required this.type,
    required this.needsCleanup,
    required this.confidenceNote,
    required this.rawText,
    this.items = const [],
    this.suggestedCategoryKeyword,
    this.suggestedAccountKeyword,
  });

  final String description;
  final int amount;
  final DateTime date;
  final String type;
  final bool needsCleanup;
  final String confidenceNote;
  final String rawText;
  final List<TransactionItem> items;
  final String? suggestedCategoryKeyword;
  final String? suggestedAccountKeyword;
}

class ReceiptParser {
  ReceiptParser._();

  static final RegExp _totalKeywordPattern = RegExp(
    r'(?:grand\s*total|total\s*bayar|total\s*belanja|total\s*tagihan|jumlah\s*bayar|total|dibayar|bayar)',
    caseSensitive: false,
  );

  static final RegExp _ignoreTotalLinePattern = RegExp(
    r'(?:subtotal|sub\s*total|kembali|kembalian|diskon|ppn|tax|pajak|hemat)',
    caseSensitive: false,
  );

  static final RegExp _currencyPattern = RegExp(
    r'(?:rp\.?\s*)?(\d{1,3}(?:[.,]\d{3})+|\d{4,9})',
    caseSensitive: false,
  );

  static final RegExp _dateDmy = RegExp(r'\b(\d{1,2})[/-](\d{1,2})[/-](\d{2,4})\b');
  static final RegExp _dateYmd = RegExp(r'\b(\d{4})[/-](\d{1,2})[/-](\d{1,2})\b');

  static int? _extractLargestAmountOnLine(String line) {
    final matches = _currencyPattern.allMatches(line);
    int? maxVal;
    for (final m in matches) {
      final digits = (m.group(1) ?? '').replaceAll(RegExp(r'[.,]'), '');
      final parsed = int.tryParse(digits);
      if (parsed != null && parsed >= 500 && parsed <= 100000000) {
        if (maxVal == null || parsed > maxVal) maxVal = parsed;
      }
    }
    return maxVal;
  }

  static String _detectMerchant(List<String> lines) {
    for (final line in lines) {
      final upper = line.toUpperCase();
      if (upper.startsWith('JL.') ||
          upper.startsWith('JL ') ||
          upper.startsWith('TELP') ||
          upper.startsWith('NPWP') ||
          upper.startsWith('TGL') ||
          upper.startsWith('TANGGAL') ||
          upper.startsWith('NO.') ||
          upper.startsWith('KASIR') ||
          upper.startsWith('STRUK')) {
        continue;
      }
      if (RegExp(r'^[\d\s\-/:.,*#=]+$').hasMatch(line)) continue;
      if (_totalKeywordPattern.hasMatch(line)) continue;
      if (line.length >= 3) {
        final cleaned = line.replaceAll(RegExp(r'[*#=]+'), '').trim();
        if (cleaned.length >= 3) {
          return cleaned.length > 42 ? cleaned.substring(0, 42) : cleaned;
        }
      }
    }
    return 'Belanja Struk';
  }

  static DateTime _detectDate(String text, DateTime fallback) {
    final ymd = _dateYmd.firstMatch(text);
    if (ymd != null) {
      final y = int.parse(ymd.group(1)!);
      final m = int.parse(ymd.group(2)!);
      final d = int.parse(ymd.group(3)!);
      if (m >= 1 && m <= 12 && d >= 1 && d <= 31) {
        return DateTime(y, m, d);
      }
    }
    final dmy = _dateDmy.firstMatch(text);
    if (dmy != null) {
      final d = int.parse(dmy.group(1)!);
      final m = int.parse(dmy.group(2)!);
      var y = int.parse(dmy.group(3)!);
      if (y < 100) y += 2000;
      if (m >= 1 && m <= 12 && d >= 1 && d <= 31) {
        return DateTime(y, m, d);
      }
    }
    return fallback;
  }

  static bool _looksUnstructured(List<String> lines) {
    if (lines.length <= 2) return true;
    var noisy = 0;
    for (final l in lines) {
      if (l.contains('|') || l.contains('~') || l.contains('  ')) noisy++;
    }
    return noisy >= 2;
  }

  static String? _detectAccountKeyword(String lower) {
    if (lower.contains('dana')) return 'dana';
    if (lower.contains('gopay')) return 'gopay';
    if (lower.contains('ovo')) return 'ovo';
    if (lower.contains('shopeepay')) return 'shopeepay';
    if (lower.contains('bca')) return 'bca';
    if (lower.contains('mandiri')) return 'mandiri';
    if (lower.contains('bri')) return 'bri';
    if (lower.contains('bni')) return 'bni';
    if (lower.contains('qris')) return 'dana';
    if (lower.contains('tunai') || lower.contains('cash')) return 'tunai';
    return null;
  }

  static String _detectCategoryKeyword(String lower) {
    if (lower.contains('kopi') ||
        lower.contains('coffee') ||
        lower.contains('kenangan') ||
        lower.contains('fore') ||
        lower.contains('janji jiwa') ||
        lower.contains('starbucks') ||
        lower.contains('matcha')) {
      return 'ngopi';
    }
    if (lower.contains('geprek') ||
        lower.contains('warteg') ||
        lower.contains('nasi') ||
        lower.contains('ayam') ||
        lower.contains('bakso') ||
        lower.contains('mie') ||
        lower.contains('kantin') ||
        lower.contains('warung') ||
        lower.contains('indomaret') ||
        lower.contains('alfamart') ||
        lower.contains('makan')) {
      return 'makan';
    }
    if (lower.contains('bensin') ||
        lower.contains('pertamina') ||
        lower.contains('gojek') ||
        lower.contains('grab') ||
        lower.contains('transjakarta') ||
        lower.contains('parkir') ||
        lower.contains('bus')) {
      return 'bus';
    }
    if (lower.contains('pulsa') ||
        lower.contains('paket data') ||
        lower.contains('kuota') ||
        lower.contains('wifi') ||
        lower.contains('telkomsel') ||
        lower.contains('xl') ||
        lower.contains('indosat')) {
      return 'internet';
    }
    if (lower.contains('gramedia') ||
        lower.contains('fotokopi') ||
        lower.contains('buku') ||
        lower.contains('print') ||
        lower.contains('atk')) {
      return 'buku';
    }
    if (lower.contains('kos') || lower.contains('listrik') || lower.contains('air')) {
      return 'kos';
    }
    if (lower.contains('bioskop') || lower.contains('xxi') || lower.contains('netflix')) {
      return 'entertainment';
    }
    return 'belanja';
  }

  static ParsedReceiptDraft? parse(String rawOcrText, {DateTime? now}) {
    final trimmed = rawOcrText.trim();
    if (trimmed.isEmpty) return null;

    final lines = trimmed
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    int? totalAmount;
    for (var i = lines.length - 1; i >= 0; i--) {
      final line = lines[i];
      if (_totalKeywordPattern.hasMatch(line) &&
          !_ignoreTotalLinePattern.hasMatch(line)) {
        final val = _extractLargestAmountOnLine(line);
        if (val != null && val >= 500) {
          totalAmount = val;
          break;
        }
      }
    }

    if (totalAmount == null) {
      var best = 0;
      for (final line in lines) {
        if (_ignoreTotalLinePattern.hasMatch(line)) continue;
        final val = _extractLargestAmountOnLine(line);
        if (val != null && val > best && val <= 50000000) best = val;
      }
      if (best >= 500) totalAmount = best;
    }

    if (totalAmount == null || totalAmount <= 0) return null;

    final merchant = _detectMerchant(lines);
    final parsedDate = _detectDate(trimmed, now ?? DateTime.now());
    final lower = trimmed.toLowerCase();
    final messy = _looksUnstructured(lines);

    return ParsedReceiptDraft(
      description: merchant,
      amount: totalAmount,
      date: parsedDate,
      type: TxType.expense,
      needsCleanup: messy,
      confidenceNote: messy
          ? 'Tulisannya agak acak, sudah kami rapikan. Cek lagi sebelum disimpan ya.'
          : 'Tulisan di struk sudah terbaca rapi.',
      rawText: trimmed,
      suggestedCategoryKeyword: _detectCategoryKeyword(lower),
      suggestedAccountKeyword: _detectAccountKeyword(lower),
    );
  }
}
