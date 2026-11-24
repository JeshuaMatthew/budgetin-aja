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
    this.suggestedCategoryKeyword,
    this.suggestedAccountKeyword,
  });

  final String description;
  final int amount;
  final DateTime date;
  final TxType type;
  final bool needsCleanup;
  final String confidenceNote;
  final String rawText;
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

  static final RegExp _datePatternDmy = RegExp(
    r'\b(\d{1,2})[/-](\d{1,2})[/-](\d{2,4})\b',
  );

  static final RegExp _datePatternYmd = RegExp(
    r'\b(\d{4})[/-](\d{1,2})[/-](\d{1,2})\b',
  );

  static ParsedReceiptDraft? parse(String rawOcrText, {DateTime? now}) {
    final String trimmed = rawOcrText.trim();
    if (trimmed.isEmpty) return null;

    final List<String> lines = trimmed
        .split(RegExp(r'\r?\n'))
        .map((String l) => l.trim())
        .where((String l) => l.isNotEmpty)
        .toList();

    int? totalAmount;
    for (final String line in lines.reversed) {
      if (_totalKeywordPattern.hasMatch(line) &&
          !_ignoreTotalLinePattern.hasMatch(line)) {
        final int? val = _extractLargestAmountOnLine(line);
        if (val != null && val >= 500) {
          totalAmount = val;
          break;
        }
      }
    }

    if (totalAmount == null) {
      int best = 0;
      for (final String line in lines) {
        if (_ignoreTotalLinePattern.hasMatch(line)) continue;
        final int? val = _extractLargestAmountOnLine(line);
        if (val != null && val > best && val <= 50000000) {
          best = val;
        }
      }
      if (best >= 500) totalAmount = best;
    }

    if (totalAmount == null || totalAmount <= 0) return null;

    final String merchant = _detectMerchant(lines);
    final DateTime parsedDate = _detectDate(trimmed, fallback: now ?? DateTime.now());
    final String lower = trimmed.toLowerCase();

    final String? accKeyword = _detectAccountKeyword(lower);
    final String? catKeyword = _detectCategoryKeyword(lower);
    final bool messy = _looksUnstructured(lines);

    return ParsedReceiptDraft(
      description: merchant,
      amount: totalAmount,
      date: parsedDate,
      type: TxType.expense,
      needsCleanup: messy,
      confidenceNote: messy
          ? 'Teks OCR kurang rapi — sudah dirapikan ke draf, silakan cek di Layar Verifikasi.'
          : 'Teks struk terstruktur rapi dari OCR lokal.',
      rawText: trimmed,
      suggestedCategoryKeyword: catKeyword,
      suggestedAccountKeyword: accKeyword,
    );
  }

  static int? _extractLargestAmountOnLine(String line) {
    final Iterable<RegExpMatch> matches = _currencyPattern.allMatches(line);
    int? maxVal;
    for (final RegExpMatch m in matches) {
      final String digits = (m.group(1) ?? '').replaceAll(RegExp(r'[.,]'), '');
      final int? parsed = int.tryParse(digits);
      if (parsed != null && parsed >= 500 && parsed <= 100000000) {
        if (maxVal == null || parsed > maxVal) {
          maxVal = parsed;
        }
      }
    }
    return maxVal;
  }

  static String _detectMerchant(List<String> lines) {
    for (final String line in lines) {
      final String upper = line.toUpperCase();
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
        final String cleaned = line.replaceAll(RegExp(r'[*#=]+'), '').trim();
        if (cleaned.length >= 3) {
          return cleaned.length > 42 ? cleaned.substring(0, 42) : cleaned;
        }
      }
    }
    return 'Belanja Struk';
  }

  static DateTime _detectDate(String text, {required DateTime fallback}) {
    final RegExpMatch? ymd = _datePatternYmd.firstMatch(text);
    if (ymd != null) {
      final int? y = int.tryParse(ymd.group(1)!);
      final int? m = int.tryParse(ymd.group(2)!);
      final int? d = int.tryParse(ymd.group(3)!);
      if (y != null && m != null && d != null && m >= 1 && m <= 12 && d >= 1 && d <= 31) {
        return DateTime(y, m, d);
      }
    }

    final RegExpMatch? dmy = _datePatternDmy.firstMatch(text);
    if (dmy != null) {
      final int? d = int.tryParse(dmy.group(1)!);
      final int? m = int.tryParse(dmy.group(2)!);
      int? y = int.tryParse(dmy.group(3)!);
      if (y != null && y < 100) y += 2000;
      if (y != null && m != null && d != null && m >= 1 && m <= 12 && d >= 1 && d <= 31) {
        return DateTime(y, m, d);
      }
    }
    return fallback;
  }

  static bool _looksUnstructured(List<String> lines) {
    if (lines.length <= 2) return true;
    int noisyCount = 0;
    for (final String l in lines) {
      if (l.contains('|') || l.contains('~') || l.contains('  ')) {
        noisyCount++;
      }
    }
    return noisyCount >= 2;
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

  static String? _detectCategoryKeyword(String lower) {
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
      return 'hiburan';
    }
    return 'belanja';
  }
}
