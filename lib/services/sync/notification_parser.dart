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
  final String type;
  final String description;
  final DateTime timestamp;
  final AccountType suggestedAccountType;
  final String? suggestedCategoryKeyword;
}

class NotificationParser {
  NotificationParser._();

  static const Map<String, ({String name, AccountType accountType})> _knownPackages = {
    'com.gojek.app': (name: 'GoPay', accountType: AccountType.ewallet),
    'com.gojek.gopay': (name: 'GoPay', accountType: AccountType.ewallet),
    'com.gopay': (name: 'GoPay', accountType: AccountType.ewallet),
    'id.dana': (name: 'DANA', accountType: AccountType.ewallet),
    'ovo.id': (name: 'OVO', accountType: AccountType.ewallet),
    'com.shopee.id': (name: 'ShopeePay', accountType: AccountType.ewallet),
    'com.shopeepay.id': (name: 'ShopeePay', accountType: AccountType.ewallet),
    'com.telkom.mwallet': (name: 'LinkAja', accountType: AccountType.ewallet),
    'id.flip': (name: 'Flip', accountType: AccountType.ewallet),
    'com.bca': (name: 'BCA', accountType: AccountType.bank),
    'com.bca.mybca.omni.android': (name: 'BCA', accountType: AccountType.bank),
    'com.bcadigital.blu': (name: 'blu BCA', accountType: AccountType.bank),
    'id.bmri.livin': (name: 'Mandiri', accountType: AccountType.bank),
    'com.bankmandiri.mandirionline': (name: 'Mandiri', accountType: AccountType.bank),
    'id.co.bri.brimo': (name: 'BRI', accountType: AccountType.bank),
    'src.com.bni': (name: 'BNI', accountType: AccountType.bank),
    'id.bni.wondr': (name: 'BNI', accountType: AccountType.bank),
    'com.jago.digitalbanking': (name: 'Bank Jago', accountType: AccountType.bank),
    'id.co.bankbkemobile.digitalbank': (name: 'SeaBank', accountType: AccountType.bank),
    'id.co.cimbniaga.mobile.android': (name: 'CIMB Niaga', accountType: AccountType.bank),
    'com.btpn.dc': (name: 'Jenius', accountType: AccountType.bank),
  };

  static const Set<String> _ignoredPackages = {
    'com.whatsapp',
    'com.whatsapp.w4b',
    'org.telegram.messenger',
    'org.telegram.plus',
    'com.instagram.android',
    'com.facebook.orca',
    'com.facebook.katana',
    'com.discord',
    'com.twitter.android',
    'com.zhiliaoapp.musically',
    'com.ss.android.ugc.trill',
    'com.google.android.gm',
    'com.android.mms',
    'com.google.android.apps.messaging',
    'com.android.systemui',
    'com.android.vending',
    'com.google.android.youtube',
  };

  static int? _extractAmount(String text) {
    final rpMatch = RegExp(
      r'(?:rp|idr)\.?\s*([0-9]{1,3}(?:[.,][0-9]{3})+|[0-9]+)(?:,[0-9]{2})?',
      caseSensitive: false,
    ).firstMatch(text);
    if (rpMatch != null) {
      final digits = (rpMatch.group(1) ?? '').replaceAll(RegExp(r'[^0-9]'), '');
      final val = int.tryParse(digits);
      if (val != null && val > 0) return val;
    }

    final numMatch = RegExp(r'\b([0-9]{1,3}(?:[.,][0-9]{3})+)\b').firstMatch(text);
    if (numMatch != null) {
      final digits = (numMatch.group(1) ?? '').replaceAll(RegExp(r'[^0-9]'), '');
      final val = int.tryParse(digits);
      if (val != null && val > 0) return val;
    }
    return null;
  }

  static String _detectSource(String title, String lower) {
    final tLower = title.toLowerCase();
    for (final text in [tLower, lower]) {
      if (text.contains('gopay')) return 'GoPay';
      if (text.contains('shopeepay')) return 'ShopeePay';
      if (RegExp(r'\bovo\b').hasMatch(text)) return 'OVO';
      if (text.contains('bca')) return 'BCA';
      if (text.contains('mandiri') || text.contains('livin')) return 'Mandiri';
      if (RegExp(r'\bbri\b|brimo').hasMatch(text)) return 'BRI';
      if (RegExp(r'\bbni\b').hasMatch(text)) return 'BNI';
      if (RegExp(r'\bdana\b').hasMatch(text) && !text.contains('dana masuk')) return 'DANA';
      if (text.contains('qris')) return 'QRIS';
    }
    return title.trim().isNotEmpty ? title.trim() : 'E-Wallet / Bank';
  }

  static AccountType _detectAccountType(String tLower, String lower) {
    for (final text in [tLower, lower]) {
      if (text.contains('gopay') ||
          RegExp(r'\bovo\b').hasMatch(text) ||
          text.contains('shopeepay') ||
          text.contains('linkaja') ||
          (RegExp(r'\bdana\b').hasMatch(text) && !text.contains('dana masuk'))) {
        return AccountType.ewallet;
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

  static String? detectCategoryKeyword(String lower, String type) {
    if (type == TxType.income) {
      if (lower.contains('beasiswa')) return 'beasiswa';
      if (lower.contains('freelance') || lower.contains('proyek')) return 'freelance';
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
    if (lower.contains('bensin') || lower.contains('pertamina') || lower.contains('shell')) {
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

  static ParsedNotification? parse({
    required String title,
    required String body,
    DateTime? timestamp,
  }) {
    final combined = '$title $body'.trim();
    if (combined.isEmpty) return null;

    final amount = _extractAmount(body) ?? _extractAmount(title);
    if (amount == null || amount <= 0) return null;

    final lower = combined.toLowerCase();
    final isIncome = lower.contains('dana masuk') ||
        lower.contains('menerima transfer') ||
        lower.contains('transfer masuk') ||
        lower.contains('uang masuk') ||
        lower.contains('top up berhasil') ||
        lower.contains('cashback') ||
        lower.contains('kredit') ||
        lower.contains('gaji') ||
        lower.contains('kiriman');

    final type = isIncome ? TxType.income : TxType.expense;
    return ParsedNotification(
      sourceApp: _detectSource(title, lower),
      amount: amount,
      type: type,
      description: body.trim().isNotEmpty ? body.trim() : title.trim(),
      timestamp: timestamp ?? DateTime.now(),
      suggestedAccountType: _detectAccountType(title.toLowerCase(), lower),
      suggestedCategoryKeyword: detectCategoryKeyword(lower, type),
    );
  }

  /// Parses an Android OS system notification with package filtering to avoid
  /// false positives from chat, social media, or promotional spam.
  static ParsedNotification? parseSystemNotification({
    required String packageName,
    String appName = '',
    required String title,
    required String body,
    DateTime? timestamp,
  }) {
    final pkgLower = packageName.trim().toLowerCase();
    if (_ignoredPackages.contains(pkgLower)) return null;

    final knownPkg = _knownPackages[pkgLower];
    final combinedTitle = [
      if (appName.trim().isNotEmpty) appName.trim(),
      if (title.trim().isNotEmpty) title.trim(),
    ].join(' ');
    final effectiveTitle = combinedTitle.isNotEmpty ? combinedTitle : (knownPkg?.name ?? '');

    final parsed = parse(
      title: effectiveTitle,
      body: body,
      timestamp: timestamp,
    );
    if (parsed == null) return null;

    final lower = '$effectiveTitle $body'.toLowerCase();
    final hasTxVerb = lower.contains('berhasil') ||
        lower.contains('sukses') ||
        lower.contains('dibayar') ||
        lower.contains('pembayaran') ||
        lower.contains('transfer') ||
        lower.contains('diterima') ||
        lower.contains('dana masuk') ||
        lower.contains('uang masuk') ||
        lower.contains('top up') ||
        lower.contains('transaksi') ||
        lower.contains('qris') ||
        lower.contains('debit') ||
        lower.contains('kredit');

    final looksLikePromoOnly = (lower.contains('promo') ||
            lower.contains('diskon') ||
            lower.contains('voucher') ||
            lower.contains('gratis ongkir') ||
            lower.contains('klaim sekarang') ||
            lower.contains('cashback s/d') ||
            lower.contains('cashback hingga')) &&
        !hasTxVerb;
    if (looksLikePromoOnly) return null;

    if (knownPkg == null) {
      final hasKnownSource = parsed.suggestedAccountType != AccountType.other ||
          lower.contains('qris');
      if (!hasKnownSource || !hasTxVerb) return null;
    } else if (!hasTxVerb && !lower.contains('rp') && !lower.contains('idr')) {
      return null;
    }

    final resolvedSource = knownPkg?.name ?? parsed.sourceApp;
    final resolvedAccType = knownPkg?.accountType ?? parsed.suggestedAccountType;
    final cleanDesc = body.trim().isNotEmpty
        ? body.trim()
        : (title.trim().isNotEmpty ? title.trim() : resolvedSource);

    return ParsedNotification(
      sourceApp: resolvedSource,
      amount: parsed.amount,
      type: parsed.type,
      description: cleanDesc,
      timestamp: parsed.timestamp,
      suggestedAccountType: resolvedAccType,
      suggestedCategoryKeyword: parsed.suggestedCategoryKeyword,
    );
  }
}
