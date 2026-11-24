import '../../data/app_database.dart';

class ParsedNotification {
  const ParsedNotification({
    required this.sourceApp,
    required this.amount,
    required this.type,
    required this.description,
    required this.timestamp,
    required this.suggestedAccountType,
    this.suggestedCategoryKeyword,
  });

  final String sourceApp;
  final int amount;
  final TxType type;
  final String description;
  final DateTime timestamp;
  final AccountType suggestedAccountType;
  final String? suggestedCategoryKeyword;
}

class NotificationParser {
  NotificationParser._();

  static ParsedNotification? parse({
    required String title,
    required String body,
    DateTime? timestamp,
  }) {
    final String combined = '$title $body'.trim();
    if (combined.isEmpty) return null;

    final int? amount = _extractAmount(body) ?? _extractAmount(title);
    if (amount == null || amount <= 0) return null;

    final String lower = combined.toLowerCase();

    final bool isIncome = lower.contains('dana masuk') ||
        lower.contains('menerima transfer') ||
        lower.contains('transfer masuk') ||
        lower.contains('uang masuk') ||
        lower.contains('top up berhasil') ||
        lower.contains('cashback') ||
        lower.contains('kredit') ||
        lower.contains('gaji') ||
        lower.contains('kiriman');

    final TxType type = isIncome ? TxType.income : TxType.expense;
    final String sourceApp = _detectSource(title, lower);
    final AccountType accountType = _detectAccountType(title.toLowerCase(), lower);
    final String? catKeyword = detectCategoryKeyword(lower, type);

    return ParsedNotification(
      sourceApp: sourceApp,
      amount: amount,
      type: type,
      description: body.trim().isNotEmpty ? body.trim() : title.trim(),
      timestamp: timestamp ?? DateTime.now(),
      suggestedAccountType: accountType,
      suggestedCategoryKeyword: catKeyword,
    );
  }

  static int? _extractAmount(String text) {
    final RegExp rpMatch = RegExp(
      r'(?:rp|idr)\.?\s*([0-9]{1,3}(?:[.,][0-9]{3})+|[0-9]+)(?:,[0-9]{2})?',
      caseSensitive: false,
    );
    final Match? m = rpMatch.firstMatch(text);
    if (m != null) {
      final String digits = (m.group(1) ?? '').replaceAll(RegExp(r'[^0-9]'), '');
      final int? val = int.tryParse(digits);
      if (val != null && val > 0) return val;
    }

    final RegExp numMatch = RegExp(r'\b([0-9]{1,3}(?:[.,][0-9]{3})+)\b');
    final Match? m2 = numMatch.firstMatch(text);
    if (m2 != null) {
      final String digits = (m2.group(1) ?? '').replaceAll(RegExp(r'[^0-9]'), '');
      return int.tryParse(digits);
    }
    return null;
  }

  static String _detectSource(String title, String lower) {
    final String tLower = title.toLowerCase();
    for (final String text in <String>[tLower, lower]) {
      if (text.contains('gopay')) return 'GoPay';
      if (text.contains('shopeepay')) return 'ShopeePay';
      if (RegExp(r'\bovo\b').hasMatch(text)) return 'OVO';
      if (text.contains('bca')) return 'BCA';
      if (text.contains('mandiri') || text.contains('livin')) return 'Mandiri';
      if (RegExp(r'\bbri\b|brimo').hasMatch(text)) return 'BRI';
      if (RegExp(r'\bbni\b').hasMatch(text)) return 'BNI';
      if (RegExp(r'\bdana\b').hasMatch(text) && !text.contains('dana masuk')) {
        return 'DANA';
      }
      if (text.contains('qris')) return 'QRIS';
    }
    return title.trim().isEmpty ? 'E-Wallet / Bank' : title.trim();
  }

  static AccountType _detectAccountType(String tLower, String lower) {
    for (final String text in <String>[tLower, lower]) {
      if (text.contains('gopay') ||
          RegExp(r'\bovo\b').hasMatch(text) ||
          text.contains('shopeepay') ||
          text.contains('linkaja') ||
          (RegExp(r'\bdana\b').hasMatch(text) && !text.contains('dana masuk'))) {
        return AccountType.eWallet;
      }
      if (text.contains('bca') ||
          text.contains('mandiri') ||
          text.contains('livin') ||
          RegExp(r'\bbri\b|brimo').hasMatch(text) ||
          RegExp(r'\bbni\b').hasMatch(text) ||
          text.contains('bank') ||
          text.contains('jago') ||
          text.contains('seabank')) {
        return AccountType.bank;
      }
    }
    return AccountType.other;
  }

  static String? detectCategoryKeyword(String lower, TxType type) {
    if (type == TxType.income) {
      if (lower.contains('beasiswa')) return 'beasiswa';
      if (lower.contains('freelance') || lower.contains('proyek')) {
        return 'freelance';
      }
      if (lower.contains('ortu') ||
          lower.contains('mama') ||
          lower.contains('ayah') ||
          lower.contains('kiriman')) {
        return 'uang saku';
      }
      return null;
    }
    if (lower.contains('kopi') ||
        lower.contains('kenangan') ||
        lower.contains('janji jiwa') ||
        lower.contains('chatime') ||
        lower.contains('starbucks')) {
      return 'ngopi';
    }
    if (lower.contains('warteg') ||
        lower.contains('makan') ||
        lower.contains('gofood') ||
        lower.contains('grabfood') ||
        lower.contains('ayam') ||
        lower.contains('nasi') ||
        lower.contains('indomaret') ||
        lower.contains('alfamart')) {
      return 'makan';
    }
    if (lower.contains('bensin') ||
        lower.contains('pertamina') ||
        lower.contains('shell')) {
      return 'bensin';
    }
    if (lower.contains('bus') ||
        lower.contains('transjakarta') ||
        lower.contains('krl') ||
        lower.contains('gojek') ||
        lower.contains('grab')) {
      return 'bus';
    }
    if (lower.contains('buku') ||
        lower.contains('kampus') ||
        lower.contains('gramedia') ||
        lower.contains('print')) {
      return 'buku';
    }
    if (lower.contains('kuota') ||
        lower.contains('telkomsel') ||
        lower.contains('xl') ||
        lower.contains('wifi') ||
        lower.contains('internet')) {
      return 'internet';
    }
    if (lower.contains('kos') || lower.contains('listrik')) return 'kos';
    return null;
  }
}
