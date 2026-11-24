import '../../data/app_database.dart';

class ParsedVoiceDraft {
  const ParsedVoiceDraft({
    required this.description,
    required this.amount,
    required this.date,
    required this.type,
    required this.rawTranscript,
    this.suggestedCategoryKeyword,
    this.suggestedAccountKeyword,
  });

  final String description;
  final int amount;
  final DateTime date;
  final TxType type;
  final String rawTranscript;
  final String? suggestedCategoryKeyword;
  final String? suggestedAccountKeyword;
}

class VoiceTransactionParser {
  VoiceTransactionParser._();

  static const Map<String, int> _unitWords = <String, int>{
    'nol': 0,
    'satu': 1,
    'se': 1,
    'dua': 2,
    'tiga': 3,
    'empat': 4,
    'lima': 5,
    'enam': 6,
    'tujuh': 7,
    'delapan': 8,
    'sembilan': 9,
    'sepuluh': 10,
    'sebelas': 11,
  };

  static final RegExp _numericAmountPattern = RegExp(
    r'(?:rp\.?\s*)?(\d+(?:[.,]\d{1,3})*)\s*(jt|juta|rb|ribu|k)?\b',
    caseSensitive: false,
  );

  static ParsedVoiceDraft? parse(String transcript, {DateTime? now}) {
    final String clean = transcript.trim();
    if (clean.isEmpty) return null;

    final String lower = clean.toLowerCase();
    final int? amount = _extractNumericAmount(lower) ?? _extractSpokenAmount(lower);
    if (amount == null || amount <= 0) return null;

    final DateTime baseNow = now ?? DateTime.now();
    final DateTime date = lower.contains('kemarin')
        ? baseNow.subtract(const Duration(days: 1))
        : baseNow;

    final bool isIncome = _isIncomePhrase(lower);
    final TxType type = isIncome ? TxType.income : TxType.expense;

    final String? accKeyword = _detectAccountKeyword(lower);
    final String? catKeyword =
        _detectCategoryKeyword(lower, isIncome: isIncome);
    final String description = _buildDescription(clean);

    return ParsedVoiceDraft(
      description: description,
      amount: amount,
      date: date,
      type: type,
      rawTranscript: clean,
      suggestedCategoryKeyword: catKeyword,
      suggestedAccountKeyword: accKeyword,
    );
  }

  static int? _extractNumericAmount(String lower) {
    final Iterable<RegExpMatch> matches = _numericAmountPattern.allMatches(lower);
    int best = 0;
    for (final RegExpMatch m in matches) {
      final String numToken = m.group(1) ?? '';
      final String suffix = (m.group(2) ?? '').toLowerCase();
      if (numToken.isEmpty) continue;

      double? parsed;
      if (suffix == 'jt' || suffix == 'juta') {
        parsed = double.tryParse(numToken.replaceAll(',', '.'));
        if (parsed != null) {
          final int val = (parsed * 1000000).round();
          if (val > best) best = val;
        }
      } else if (suffix == 'rb' || suffix == 'ribu' || suffix == 'k') {
        parsed = double.tryParse(numToken.replaceAll(',', '.'));
        if (parsed != null) {
          final int val = (parsed * 1000).round();
          if (val > best) best = val;
        }
      } else {
        final String normalized = numToken.replaceAll(RegExp(r'[.,]'), '');
        final int? val = int.tryParse(normalized);
        if (val != null && val >= 500 && val > best) {
          best = val;
        }
      }
    }
    return best > 0 ? best : null;
  }

  static int? _extractSpokenAmount(String lower) {
    if (lower.contains('setengah juta')) return 500000;

    final List<String> tokens = lower
        .replaceAll(RegExp(r'[^a-z\s]'), ' ')
        .split(RegExp(r'\s+'))
        .where((String t) => t.isNotEmpty)
        .toList();

    int total = 0;
    int current = 0;
    bool sawNumberWord = false;

    for (final String token in tokens) {
      if (_unitWords.containsKey(token)) {
        current += _unitWords[token]!;
        sawNumberWord = true;
      } else if (token == 'belas') {
        current = (current == 0 ? 1 : current) + 10;
        sawNumberWord = true;
      } else if (token == 'puluh') {
        current = (current == 0 ? 1 : current) * 10;
        sawNumberWord = true;
      } else if (token == 'ratus') {
        current = (current == 0 ? 1 : current) * 100;
        sawNumberWord = true;
      } else if (token == 'seratus') {
        current += 100;
        sawNumberWord = true;
      } else if (token == 'seribu') {
        total += 1000;
        current = 0;
        sawNumberWord = true;
      } else if (token == 'ribu') {
        total += (current == 0 ? 1 : current) * 1000;
        current = 0;
        sawNumberWord = true;
      } else if (token == 'sejuta') {
        total += 1000000;
        current = 0;
        sawNumberWord = true;
      } else if (token == 'juta') {
        total += (current == 0 ? 1 : current) * 1000000;
        current = 0;
        sawNumberWord = true;
      } else if (sawNumberWord && token != 'rupiah' && token != 'perak') {
        // Stop accumulating once spoken number phrase ends
        break;
      }
    }

    final int result = total + current;
    return (sawNumberWord && result >= 500) ? result : null;
  }

  static bool _isIncomePhrase(String lower) {
    return lower.contains('dapat ') ||
        lower.contains('terima ') ||
        lower.contains('menerima ') ||
        lower.contains('kiriman') ||
        lower.contains('transfer masuk') ||
        lower.contains('uang masuk') ||
        lower.contains('gaji') ||
        lower.contains('honor') ||
        lower.contains('beasiswa') ||
        lower.contains('freelance') ||
        lower.contains('cashback');
  }

  static String? _detectAccountKeyword(String lower) {
    if (lower.contains('qris')) return 'dana';
    if (lower.contains('dana')) return 'dana';
    if (lower.contains('gopay')) return 'gopay';
    if (lower.contains('ovo')) return 'ovo';
    if (lower.contains('shopeepay')) return 'shopeepay';
    if (lower.contains('bca')) return 'bca';
    if (lower.contains('mandiri')) return 'mandiri';
    if (lower.contains('bri')) return 'bri';
    if (lower.contains('bni')) return 'bni';
    if (lower.contains('tunai') || lower.contains('cash')) return 'tunai';
    return null;
  }

  static String? _detectCategoryKeyword(String lower, {required bool isIncome}) {
    if (isIncome) {
      if (lower.contains('beasiswa')) return 'beasiswa';
      if (lower.contains('freelance') || lower.contains('desain')) {
        return 'freelance';
      }
      if (lower.contains('gaji') || lower.contains('part-time')) return 'gaji';
      return 'uang saku';
    }
    if (lower.contains('kopi') ||
        lower.contains('latte') ||
        lower.contains('matcha') ||
        lower.contains('boba') ||
        lower.contains('kafe')) {
      return 'ngopi';
    }
    if (lower.contains('makan') ||
        lower.contains('geprek') ||
        lower.contains('nasi') ||
        lower.contains('warteg') ||
        lower.contains('bakso') ||
        lower.contains('mie') ||
        lower.contains('sarapan') ||
        lower.contains('jajan')) {
      return 'makan';
    }
    if (lower.contains('bensin') ||
        lower.contains('ojek') ||
        lower.contains('gojek') ||
        lower.contains('grab') ||
        lower.contains('bus') ||
        lower.contains('parkir')) {
      return 'bus';
    }
    if (lower.contains('kuota') ||
        lower.contains('pulsa') ||
        lower.contains('paket data') ||
        lower.contains('wifi') ||
        lower.contains('internet')) {
      return 'internet';
    }
    if (lower.contains('buku') ||
        lower.contains('fotokopi') ||
        lower.contains('print') ||
        lower.contains('tugas')) {
      return 'buku';
    }
    if (lower.contains('kos') || lower.contains('listrik')) return 'kos';
    if (lower.contains('nonton') ||
        lower.contains('bioskop') ||
        lower.contains('game')) {
      return 'hiburan';
    }
    return 'makan';
  }

  static String _buildDescription(String raw) {
    String cleaned = raw
        .replaceAll(
          RegExp(
            r'\b(catat|tolong|barusan|tadi|kemarin|hari ini|pakai|via|dengan|sebesar|senilai|rupiah)\b',
            caseSensitive: false,
          ),
          ' ',
        )
        .replaceAll(_numericAmountPattern, ' ')
        .replaceAll(
          RegExp(
            r'\b(nol|satu|dua|tiga|empat|lima|enam|tujuh|delapan|sembilan|sepuluh|sebelas|belas|puluh|ratus|seratus|seribu|ribu|sejuta|juta|setengah|qris|dana|gopay|ovo|bca|bri|bni|mandiri|tunai|cash)\b',
            caseSensitive: false,
          ),
          ' ',
        )
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    if (cleaned.isEmpty) return 'Transaksi Suara';
    if (cleaned.length > 48) cleaned = cleaned.substring(0, 48).trim();
    return cleaned[0].toUpperCase() + cleaned.substring(1);
  }
}
