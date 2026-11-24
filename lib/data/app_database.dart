import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'default_categories.dart';

enum TxType {
  income('INCOME'),
  expense('EXPENSE');

  const TxType(this.value);
  final String value;

  static TxType fromValue(String v) =>
      v == 'INCOME' ? TxType.income : TxType.expense;
}

enum CategoryType {
  income('INCOME'),
  expense('EXPENSE');

  const CategoryType(this.value);
  final String value;

  static CategoryType fromValue(String v) =>
      v == 'INCOME' ? CategoryType.income : CategoryType.expense;
}

enum AccountType {
  cash('CASH', 'Tunai'),
  bank('BANK', 'Rekening Bank'),
  eWallet('EWALLET', 'E-Wallet'),
  other('OTHER', 'Lainnya');

  const AccountType(this.value, this.label);
  final String value;
  final String label;

  static AccountType fromValue(String v) {
    return AccountType.values.firstWhere(
      (AccountType t) => t.value == v,
      orElse: () => AccountType.cash,
    );
  }
}

enum SubscriptionTier {
  free('FREE', 'Gratis'),
  trial('TRIAL', 'Uji Coba 7 Hari'),
  pending('PENDING', 'Menunggu Verifikasi'),
  premium('PREMIUM', 'Premium'),
  rejected('REJECTED', 'Ditolak');

  const SubscriptionTier(this.value, this.label);
  final String value;
  final String label;

  static SubscriptionTier fromValue(String v) {
    return SubscriptionTier.values.firstWhere(
      (SubscriptionTier t) => t.value == v,
      orElse: () => SubscriptionTier.free,
    );
  }
}

enum PaymentStatus {
  pending('PENDING', 'Menunggu Verifikasi'),
  approved('APPROVED', 'Disetujui'),
  rejected('REJECTED', 'Ditolak');

  const PaymentStatus(this.value, this.label);
  final String value;
  final String label;

  static PaymentStatus fromValue(String v) {
    return PaymentStatus.values.firstWhere(
      (PaymentStatus s) => s.value == v,
      orElse: () => PaymentStatus.pending,
    );
  }
}

enum SubscriptionPlan {
  monthly('MONTHLY', 'Paket Bulanan', 19000, 30, 'Rp19.000 / 30 hari'),
  semester(
    'SEMESTER',
    'Paket Semesteran',
    89000,
    180,
    'Rp89.000 / 6 bulan (Hemat 22%)',
  );

  const SubscriptionPlan(
    this.id,
    this.label,
    this.price,
    this.durationDays,
    this.subtitle,
  );

  final String id;
  final String label;
  final int price;
  final int durationDays;
  final String subtitle;

  static SubscriptionPlan fromId(String id) {
    return SubscriptionPlan.values.firstWhere(
      (SubscriptionPlan p) => p.id == id,
      orElse: () => SubscriptionPlan.monthly,
    );
  }
}

class User {
  const User({
    required this.id,
    required this.name,
    required this.email,
    required this.passwordHash,
    this.onboarded = false,
    this.status,
    this.monthlyIncome = 0,
    this.moneySources = const <String>[],
    this.financialGoals = const <String>[],
    this.dailyReminder = true,
    this.privacyConsentAccepted = false,
    this.subscriptionTier = 'FREE',
    this.trialUsed = false,
    this.trialStartedAt,
    this.premiumExpiresAt,
    this.aiQuotaUsedToday = 0,
    this.aiQuotaDateKey,
    this.rejectionReason,
    required this.createdAt,
  });

  final int id;
  final String name;
  final String email;
  final String passwordHash;
  final bool onboarded;
  final String? status;
  final int monthlyIncome;
  final List<String> moneySources;
  final List<String> financialGoals;
  final bool dailyReminder;
  final bool privacyConsentAccepted;
  final String subscriptionTier;
  final bool trialUsed;
  final DateTime? trialStartedAt;
  final DateTime? premiumExpiresAt;
  final int aiQuotaUsedToday;
  final String? aiQuotaDateKey;
  final String? rejectionReason;
  final DateTime createdAt;

  User copyWith({
    String? name,
    String? email,
    String? passwordHash,
    bool? onboarded,
    String? status,
    int? monthlyIncome,
    List<String>? moneySources,
    List<String>? financialGoals,
    bool? dailyReminder,
    bool? privacyConsentAccepted,
    String? subscriptionTier,
    bool? trialUsed,
    DateTime? trialStartedAt,
    bool clearTrialStartedAt = false,
    DateTime? premiumExpiresAt,
    bool clearPremiumExpiresAt = false,
    int? aiQuotaUsedToday,
    String? aiQuotaDateKey,
    String? rejectionReason,
    bool clearRejectionReason = false,
  }) {
    return User(
      id: id,
      name: name ?? this.name,
      email: email ?? this.email,
      passwordHash: passwordHash ?? this.passwordHash,
      onboarded: onboarded ?? this.onboarded,
      status: status ?? this.status,
      monthlyIncome: monthlyIncome ?? this.monthlyIncome,
      moneySources: moneySources ?? this.moneySources,
      financialGoals: financialGoals ?? this.financialGoals,
      dailyReminder: dailyReminder ?? this.dailyReminder,
      privacyConsentAccepted:
          privacyConsentAccepted ?? this.privacyConsentAccepted,
      subscriptionTier: subscriptionTier ?? this.subscriptionTier,
      trialUsed: trialUsed ?? this.trialUsed,
      trialStartedAt:
          clearTrialStartedAt ? null : (trialStartedAt ?? this.trialStartedAt),
      premiumExpiresAt: clearPremiumExpiresAt
          ? null
          : (premiumExpiresAt ?? this.premiumExpiresAt),
      aiQuotaUsedToday: aiQuotaUsedToday ?? this.aiQuotaUsedToday,
      aiQuotaDateKey: aiQuotaDateKey ?? this.aiQuotaDateKey,
      rejectionReason: clearRejectionReason
          ? null
          : (rejectionReason ?? this.rejectionReason),
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'email': email,
        'passwordHash': passwordHash,
        'onboarded': onboarded,
        'status': status,
        'monthlyIncome': monthlyIncome,
        'moneySources': moneySources,
        'financialGoals': financialGoals,
        'dailyReminder': dailyReminder,
        'privacyConsentAccepted': privacyConsentAccepted,
        'subscriptionTier': subscriptionTier,
        'trialUsed': trialUsed,
        'trialStartedAt': trialStartedAt?.toIso8601String(),
        'premiumExpiresAt': premiumExpiresAt?.toIso8601String(),
        'aiQuotaUsedToday': aiQuotaUsedToday,
        'aiQuotaDateKey': aiQuotaDateKey,
        'rejectionReason': rejectionReason,
        'createdAt': createdAt.toIso8601String(),
      };

  factory User.fromJson(Map<String, dynamic> j) => User(
        id: j['id'] as int,
        name: j['name'] as String,
        email: j['email'] as String,
        passwordHash: j['passwordHash'] as String,
        onboarded: j['onboarded'] as bool? ?? false,
        status: j['status'] as String?,
        monthlyIncome: j['monthlyIncome'] as int? ?? 0,
        moneySources: (j['moneySources'] as List<dynamic>? ?? const <dynamic>[])
            .map((dynamic e) => e.toString())
            .toList(),
        financialGoals:
            (j['financialGoals'] as List<dynamic>? ?? const <dynamic>[])
                .map((dynamic e) => e.toString())
                .toList(),
        dailyReminder: j['dailyReminder'] as bool? ?? true,
        privacyConsentAccepted: j['privacyConsentAccepted'] as bool? ?? false,
        subscriptionTier: j['subscriptionTier'] as String? ?? 'FREE',
        trialUsed: j['trialUsed'] as bool? ?? false,
        trialStartedAt: j['trialStartedAt'] == null
            ? null
            : DateTime.parse(j['trialStartedAt'] as String),
        premiumExpiresAt: j['premiumExpiresAt'] == null
            ? null
            : DateTime.parse(j['premiumExpiresAt'] as String),
        aiQuotaUsedToday: j['aiQuotaUsedToday'] as int? ?? 0,
        aiQuotaDateKey: j['aiQuotaDateKey'] as String?,
        rejectionReason: j['rejectionReason'] as String?,
        createdAt: DateTime.parse(j['createdAt'] as String),
      );
}

class Account {
  const Account({
    required this.id,
    required this.userId,
    required this.name,
    required this.type,
    required this.openingBalance,
    required this.createdAt,
  });

  final int id;
  final int userId;
  final String name;
  final String type;
  final int openingBalance;
  final DateTime createdAt;

  Account copyWith({
    String? name,
    String? type,
    int? openingBalance,
  }) {
    return Account(
      id: id,
      userId: userId,
      name: name ?? this.name,
      type: type ?? this.type,
      openingBalance: openingBalance ?? this.openingBalance,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'userId': userId,
        'name': name,
        'type': type,
        'openingBalance': openingBalance,
        'createdAt': createdAt.toIso8601String(),
      };

  factory Account.fromJson(Map<String, dynamic> j) => Account(
        id: j['id'] as int,
        userId: j['userId'] as int,
        name: j['name'] as String,
        type: j['type'] as String,
        openingBalance: j['openingBalance'] as int? ?? 0,
        createdAt: DateTime.parse(j['createdAt'] as String),
      );
}

class Category {
  const Category({
    required this.id,
    required this.userId,
    required this.name,
    required this.type,
    required this.icon,
    required this.colorIndex,
  });

  final int id;
  final int userId;
  final String name;
  final String type;
  final String icon;
  final int colorIndex;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'userId': userId,
        'name': name,
        'type': type,
        'icon': icon,
        'colorIndex': colorIndex,
      };

  factory Category.fromJson(Map<String, dynamic> j) => Category(
        id: j['id'] as int,
        userId: j['userId'] as int,
        name: j['name'] as String,
        type: j['type'] as String,
        icon: j['icon'] as String? ?? 'category',
        colorIndex: j['colorIndex'] as int? ?? 0,
      );
}

class Transaction {
  const Transaction({
    required this.id,
    required this.userId,
    required this.accountId,
    required this.categoryId,
    required this.type,
    required this.amount,
    required this.transactionDate,
    this.description,
    required this.createdAt,
  });

  final int id;
  final int userId;
  final int accountId;
  final int categoryId;
  final String type;
  final int amount;
  final DateTime transactionDate;
  final String? description;
  final DateTime createdAt;

  Transaction copyWith({
    int? accountId,
    int? categoryId,
    String? type,
    int? amount,
    DateTime? transactionDate,
    String? description,
  }) {
    return Transaction(
      id: id,
      userId: userId,
      accountId: accountId ?? this.accountId,
      categoryId: categoryId ?? this.categoryId,
      type: type ?? this.type,
      amount: amount ?? this.amount,
      transactionDate: transactionDate ?? this.transactionDate,
      description: description ?? this.description,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'userId': userId,
        'accountId': accountId,
        'categoryId': categoryId,
        'type': type,
        'amount': amount,
        'transactionDate': transactionDate.toIso8601String(),
        'description': description,
        'createdAt': createdAt.toIso8601String(),
      };

  factory Transaction.fromJson(Map<String, dynamic> j) => Transaction(
        id: j['id'] as int,
        userId: j['userId'] as int,
        accountId: j['accountId'] as int,
        categoryId: j['categoryId'] as int,
        type: j['type'] as String,
        amount: j['amount'] as int,
        transactionDate: DateTime.parse(j['transactionDate'] as String),
        description: j['description'] as String?,
        createdAt: DateTime.parse(j['createdAt'] as String),
      );
}

class Budget {
  const Budget({
    required this.id,
    required this.userId,
    required this.categoryId,
    required this.monthKey,
    required this.amount,
  });

  final int id;
  final int userId;
  final int categoryId;
  final int monthKey;
  final int amount;

  Budget copyWith({int? amount}) {
    return Budget(
      id: id,
      userId: userId,
      categoryId: categoryId,
      monthKey: monthKey,
      amount: amount ?? this.amount,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'userId': userId,
        'categoryId': categoryId,
        'monthKey': monthKey,
        'amount': amount,
      };

  factory Budget.fromJson(Map<String, dynamic> j) => Budget(
        id: j['id'] as int,
        userId: j['userId'] as int,
        categoryId: j['categoryId'] as int,
        monthKey: j['monthKey'] as int,
        amount: j['amount'] as int,
      );
}

class SavingsGoal {
  const SavingsGoal({
    required this.id,
    required this.userId,
    required this.name,
    required this.targetAmount,
    required this.currentAmount,
    this.targetDate,
    required this.createdAt,
  });

  final int id;
  final int userId;
  final String name;
  final int targetAmount;
  final int currentAmount;
  final DateTime? targetDate;
  final DateTime createdAt;

  SavingsGoal copyWith({
    String? name,
    int? targetAmount,
    int? currentAmount,
    DateTime? targetDate,
    bool clearTargetDate = false,
  }) {
    return SavingsGoal(
      id: id,
      userId: userId,
      name: name ?? this.name,
      targetAmount: targetAmount ?? this.targetAmount,
      currentAmount: currentAmount ?? this.currentAmount,
      targetDate: clearTargetDate ? null : (targetDate ?? this.targetDate),
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'userId': userId,
        'name': name,
        'targetAmount': targetAmount,
        'currentAmount': currentAmount,
        'targetDate': targetDate?.toIso8601String(),
        'createdAt': createdAt.toIso8601String(),
      };

  factory SavingsGoal.fromJson(Map<String, dynamic> j) => SavingsGoal(
        id: j['id'] as int,
        userId: j['userId'] as int,
        name: j['name'] as String,
        targetAmount: j['targetAmount'] as int,
        currentAmount: j['currentAmount'] as int? ?? 0,
        targetDate: j['targetDate'] == null
            ? null
            : DateTime.parse(j['targetDate'] as String),
        createdAt: DateTime.parse(j['createdAt'] as String),
      );
}

class PaymentSubmission {
  const PaymentSubmission({
    required this.id,
    required this.userId,
    required this.userName,
    required this.userEmail,
    required this.planId,
    required this.planLabel,
    required this.amount,
    required this.paymentMethod,
    required this.proofImageDataUrl,
    required this.proofFileName,
    this.note,
    required this.status,
    this.rejectionReason,
    required this.submittedAt,
    this.reviewedAt,
    this.reviewedBy,
  });

  final int id;
  final int userId;
  final String userName;
  final String userEmail;
  final String planId;
  final String planLabel;
  final int amount;
  final String paymentMethod;
  final String proofImageDataUrl;
  final String proofFileName;
  final String? note;
  final String status;
  final String? rejectionReason;
  final DateTime submittedAt;
  final DateTime? reviewedAt;
  final String? reviewedBy;

  PaymentSubmission copyWith({
    String? status,
    String? rejectionReason,
    bool clearRejectionReason = false,
    DateTime? reviewedAt,
    String? reviewedBy,
  }) {
    return PaymentSubmission(
      id: id,
      userId: userId,
      userName: userName,
      userEmail: userEmail,
      planId: planId,
      planLabel: planLabel,
      amount: amount,
      paymentMethod: paymentMethod,
      proofImageDataUrl: proofImageDataUrl,
      proofFileName: proofFileName,
      note: note,
      status: status ?? this.status,
      rejectionReason: clearRejectionReason
          ? null
          : (rejectionReason ?? this.rejectionReason),
      submittedAt: submittedAt,
      reviewedAt: reviewedAt ?? this.reviewedAt,
      reviewedBy: reviewedBy ?? this.reviewedBy,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'userId': userId,
        'userName': userName,
        'userEmail': userEmail,
        'planId': planId,
        'planLabel': planLabel,
        'amount': amount,
        'paymentMethod': paymentMethod,
        'proofImageDataUrl': proofImageDataUrl,
        'proofFileName': proofFileName,
        'note': note,
        'status': status,
        'rejectionReason': rejectionReason,
        'submittedAt': submittedAt.toIso8601String(),
        'reviewedAt': reviewedAt?.toIso8601String(),
        'reviewedBy': reviewedBy,
      };

  factory PaymentSubmission.fromJson(Map<String, dynamic> j) =>
      PaymentSubmission(
        id: j['id'] as int,
        userId: j['userId'] as int,
        userName: j['userName'] as String,
        userEmail: j['userEmail'] as String,
        planId: j['planId'] as String,
        planLabel: j['planLabel'] as String,
        amount: j['amount'] as int,
        paymentMethod: j['paymentMethod'] as String,
        proofImageDataUrl: j['proofImageDataUrl'] as String,
        proofFileName: j['proofFileName'] as String? ?? 'bukti_transfer.png',
        note: j['note'] as String?,
        status: j['status'] as String? ?? 'PENDING',
        rejectionReason: j['rejectionReason'] as String?,
        submittedAt: DateTime.parse(j['submittedAt'] as String),
        reviewedAt: j['reviewedAt'] == null
            ? null
            : DateTime.parse(j['reviewedAt'] as String),
        reviewedBy: j['reviewedBy'] as String?,
      );
}

class VerificationAuditLog {
  const VerificationAuditLog({
    required this.id,
    required this.submissionId,
    required this.userId,
    required this.userName,
    required this.action,
    required this.adminLabel,
    this.reason,
    required this.createdAt,
  });

  final int id;
  final int submissionId;
  final int userId;
  final String userName;
  final String action;
  final String adminLabel;
  final String? reason;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'submissionId': submissionId,
        'userId': userId,
        'userName': userName,
        'action': action,
        'adminLabel': adminLabel,
        'reason': reason,
        'createdAt': createdAt.toIso8601String(),
      };

  factory VerificationAuditLog.fromJson(Map<String, dynamic> j) =>
      VerificationAuditLog(
        id: j['id'] as int,
        submissionId: j['submissionId'] as int,
        userId: j['userId'] as int,
        userName: j['userName'] as String,
        action: j['action'] as String,
        adminLabel: j['adminLabel'] as String,
        reason: j['reason'] as String?,
        createdAt: DateTime.parse(j['createdAt'] as String),
      );
}

class AppDatabase {
  static const String _storageKey = 'budgetin_aja_db_v1';
  static const String _legacyStorageKey = 'mahasiswaku_flutter_db_v1';

  final StreamController<void> _changes = StreamController<void>.broadcast();
  bool _initialized = false;
  Future<void>? _initFuture;

  List<User> users = <User>[];
  List<Account> accounts = <Account>[];
  List<Category> categories = <Category>[];
  List<Transaction> transactions = <Transaction>[];
  List<Budget> budgets = <Budget>[];
  List<SavingsGoal> savingsGoals = <SavingsGoal>[];
  List<PaymentSubmission> paymentSubmissions = <PaymentSubmission>[];
  List<VerificationAuditLog> verificationLogs = <VerificationAuditLog>[];
  Map<String, int> _seq = <String, int>{};

  Future<void> ensureInitialized() {
    if (_initialized) return Future<void>.value();
    return _initFuture ??= _load();
  }

  Future<void> _load() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? raw =
          prefs.getString(_storageKey) ?? prefs.getString(_legacyStorageKey);
      if (raw != null && raw.isNotEmpty) {
        final Map<String, dynamic> data =
            jsonDecode(raw) as Map<String, dynamic>;
        users = (data['users'] as List<dynamic>? ?? const <dynamic>[])
            .map((dynamic e) => User.fromJson(e as Map<String, dynamic>))
            .toList();
        accounts = (data['accounts'] as List<dynamic>? ?? const <dynamic>[])
            .map((dynamic e) => Account.fromJson(e as Map<String, dynamic>))
            .toList();
        categories =
            (data['categories'] as List<dynamic>? ?? const <dynamic>[])
                .map((dynamic e) => Category.fromJson(e as Map<String, dynamic>))
                .toList();
        transactions =
            (data['transactions'] as List<dynamic>? ?? const <dynamic>[])
                .map((dynamic e) =>
                    Transaction.fromJson(e as Map<String, dynamic>))
                .toList();
        budgets = (data['budgets'] as List<dynamic>? ?? const <dynamic>[])
            .map((dynamic e) => Budget.fromJson(e as Map<String, dynamic>))
            .toList();
        savingsGoals =
            (data['savingsGoals'] as List<dynamic>? ?? const <dynamic>[])
                .map((dynamic e) =>
                    SavingsGoal.fromJson(e as Map<String, dynamic>))
                .toList();
        paymentSubmissions =
            (data['paymentSubmissions'] as List<dynamic>? ?? const <dynamic>[])
                .map((dynamic e) =>
                    PaymentSubmission.fromJson(e as Map<String, dynamic>))
                .toList();
        verificationLogs =
            (data['verificationLogs'] as List<dynamic>? ?? const <dynamic>[])
                .map((dynamic e) =>
                    VerificationAuditLog.fromJson(e as Map<String, dynamic>))
                .toList();
        final Map<String, dynamic> rawSeq =
            data['seq'] as Map<String, dynamic>? ?? <String, dynamic>{};
        _seq = rawSeq.map(
          (String k, dynamic v) => MapEntry<String, int>(k, v as int),
        );
      } else {
        _seedDemoData();
        await _saveToPrefs();
      }
    } catch (_) {
      if (users.isEmpty) {
        _seedDemoData();
      }
    } finally {
      _initialized = true;
    }
  }

  int nextId(String table) {
    final int next = (_seq[table] ?? 0) + 1;
    _seq[table] = next;
    return next;
  }

  Future<void> persist() async {
    await ensureInitialized();
    await _saveToPrefs();
    if (!_changes.isClosed) {
      _changes.add(null);
    }
  }

  Future<void> _saveToPrefs() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _storageKey,
        jsonEncode(<String, dynamic>{
          'users': users.map((User e) => e.toJson()).toList(),
          'accounts': accounts.map((Account e) => e.toJson()).toList(),
          'categories': categories.map((Category e) => e.toJson()).toList(),
          'transactions':
              transactions.map((Transaction e) => e.toJson()).toList(),
          'budgets': budgets.map((Budget e) => e.toJson()).toList(),
          'savingsGoals':
              savingsGoals.map((SavingsGoal e) => e.toJson()).toList(),
          'paymentSubmissions':
              paymentSubmissions.map((PaymentSubmission e) => e.toJson()).toList(),
          'verificationLogs':
              verificationLogs.map((VerificationAuditLog e) => e.toJson()).toList(),
          'seq': _seq,
        }),
      );
    } catch (_) {
      // Ignore persistence failures when storage is restricted
    }
  }

  Stream<T> watch<T>(T Function() compute) async* {
    await ensureInitialized();
    yield compute();
    await for (final void _ in _changes.stream) {
      yield compute();
    }
  }

  void _seedDemoData() {
    final DateTime now = DateTime.now();
    final int userId = nextId('users');
    users.add(
      User(
        id: userId,
        name: 'Budi Santoso',
        email: 'demo@kampus.ac.id',
        passwordHash: sha256.convert(utf8.encode('demo123')).toString(),
        onboarded: true,
        status: 'Mahasiswa',
        monthlyIncome: 2500000,
        moneySources: const <String>['Orang tua', 'Freelance'],
        financialGoals: const <String>['Mengontrol pengeluaran', 'Menabung'],
        dailyReminder: true,
        privacyConsentAccepted: false,
        subscriptionTier: SubscriptionTier.free.value,
        trialUsed: false,
        createdAt: now.subtract(const Duration(days: 35)),
      ),
    );

    final int sitiId = nextId('users');
    users.add(
      User(
        id: sitiId,
        name: 'Siti Aminah',
        email: 'siti@kampus.ac.id',
        passwordHash: sha256.convert(utf8.encode('demo123')).toString(),
        onboarded: true,
        status: 'Mahasiswa + freelance',
        monthlyIncome: 3000000,
        moneySources: const <String>['Beasiswa', 'Freelance'],
        financialGoals: const <String>['Menabung'],
        dailyReminder: true,
        privacyConsentAccepted: true,
        subscriptionTier: SubscriptionTier.pending.value,
        trialUsed: true,
        trialStartedAt: now.subtract(const Duration(days: 3)),
        createdAt: now.subtract(const Duration(days: 15)),
      ),
    );

    final int rizkyId = nextId('users');
    users.add(
      User(
        id: rizkyId,
        name: 'Rizky Pratama',
        email: 'rizky@kampus.ac.id',
        passwordHash: sha256.convert(utf8.encode('demo123')).toString(),
        onboarded: true,
        status: 'Mahasiswa + kerja',
        monthlyIncome: 3500000,
        moneySources: const <String>['Part-time'],
        financialGoals: const <String>['Mengatur uang bulanan'],
        dailyReminder: true,
        privacyConsentAccepted: true,
        subscriptionTier: SubscriptionTier.premium.value,
        trialUsed: true,
        trialStartedAt: now.subtract(const Duration(days: 20)),
        premiumExpiresAt: now.add(const Duration(days: 165)),
        createdAt: now.subtract(const Duration(days: 25)),
      ),
    );

    final int pendingSubId = nextId('paymentSubmissions');
    paymentSubmissions.add(
      PaymentSubmission(
        id: pendingSubId,
        userId: sitiId,
        userName: 'Siti Aminah',
        userEmail: 'siti@kampus.ac.id',
        planId: SubscriptionPlan.monthly.id,
        planLabel: SubscriptionPlan.monthly.label,
        amount: SubscriptionPlan.monthly.price,
        paymentMethod: 'QRIS Statis',
        proofImageDataUrl:
            'receipt://REF-QRIS-20261123-8821|Siti Aminah|Rp19.000|QRIS Statis Budgetin Aja',
        proofFileName: 'bukti_qris_siti.png',
        note: 'Sudah transfer dari GoPay ke QRIS Budgetin Aja',
        status: PaymentStatus.pending.value,
        submittedAt: now.subtract(const Duration(hours: 2)),
      ),
    );

    final int approvedSubId = nextId('paymentSubmissions');
    paymentSubmissions.add(
      PaymentSubmission(
        id: approvedSubId,
        userId: rizkyId,
        userName: 'Rizky Pratama',
        userEmail: 'rizky@kampus.ac.id',
        planId: SubscriptionPlan.semester.id,
        planLabel: SubscriptionPlan.semester.label,
        amount: SubscriptionPlan.semester.price,
        paymentMethod: 'Transfer BCA',
        proofImageDataUrl:
            'receipt://TRF-BCA-20261110-4410|Rizky Pratama|Rp89.000|Rekening BCA Tim',
        proofFileName: 'struk_bca_rizky.jpg',
        note: 'Paket semesteran 6 bulan',
        status: PaymentStatus.approved.value,
        submittedAt: now.subtract(const Duration(days: 15)),
        reviewedAt: now.subtract(const Duration(days: 14, hours: 22)),
        reviewedBy: 'Admin Keuangan (Lokal)',
      ),
    );

    verificationLogs.add(
      VerificationAuditLog(
        id: nextId('verificationLogs'),
        submissionId: approvedSubId,
        userId: rizkyId,
        userName: 'Rizky Pratama',
        action: PaymentStatus.approved.value,
        adminLabel: 'Admin Keuangan (Lokal)',
        reason: 'Nominal Rp89.000 tervalidasi masuk rekening BCA.',
        createdAt: now.subtract(const Duration(days: 14, hours: 22)),
      ),
    );

    final int cashId = nextId('accounts');
    final int bankId = nextId('accounts');
    final int walletId = nextId('accounts');
    accounts.addAll(<Account>[
      Account(
        id: cashId,
        userId: userId,
        name: 'Tunai',
        type: AccountType.cash.value,
        openingBalance: 250000,
        createdAt: now.subtract(const Duration(days: 30)),
      ),
      Account(
        id: bankId,
        userId: userId,
        name: 'BCA',
        type: AccountType.bank.value,
        openingBalance: 850000,
        createdAt: now.subtract(const Duration(days: 30)),
      ),
      Account(
        id: walletId,
        userId: userId,
        name: 'DANA',
        type: AccountType.eWallet.value,
        openingBalance: 320000,
        createdAt: now.subtract(const Duration(days: 30)),
      ),
    ]);

    for (final DefaultCategorySpec spec in kDefaultCategories) {
      categories.add(
        Category(
          id: nextId('categories'),
          userId: userId,
          name: spec.name,
          type: spec.type.value,
          icon: spec.icon,
          colorIndex: spec.colorIndex,
        ),
      );
    }

    int catId(String name) => categories
        .firstWhere((Category c) => c.userId == userId && c.name == name)
        .id;

    final int monthKey = now.year * 100 + now.month;
    budgets.addAll(<Budget>[
      Budget(
        id: nextId('budgets'),
        userId: userId,
        categoryId: catId('Makan'),
        monthKey: monthKey,
        amount: 900000,
      ),
      Budget(
        id: nextId('budgets'),
        userId: userId,
        categoryId: catId('Bus'),
        monthKey: monthKey,
        amount: 250000,
      ),
      Budget(
        id: nextId('budgets'),
        userId: userId,
        categoryId: catId('Internet'),
        monthKey: monthKey,
        amount: 150000,
      ),
      Budget(
        id: nextId('budgets'),
        userId: userId,
        categoryId: catId('Kos'),
        monthKey: monthKey,
        amount: 750000,
      ),
    ]);

    savingsGoals.add(
      SavingsGoal(
        id: nextId('savingsGoals'),
        userId: userId,
        name: 'Laptop Kuliah',
        targetAmount: 8000000,
        currentAmount: 2400000,
        targetDate: DateTime(now.year + 1, 3, 1),
        createdAt: now.subtract(const Duration(days: 20)),
      ),
    );

    final DateTime monthStart = DateTime(now.year, now.month, 1);
    final DateTime prevMonth = DateTime(now.year, now.month - 1, 15);
    transactions.addAll(<Transaction>[
      Transaction(
        id: nextId('transactions'),
        userId: userId,
        accountId: bankId,
        categoryId: catId('Uang Saku'),
        type: TxType.income.value,
        amount: 2000000,
        transactionDate: monthStart,
        description: 'Kiriman bulanan orang tua',
        createdAt: monthStart,
      ),
      Transaction(
        id: nextId('transactions'),
        userId: userId,
        accountId: walletId,
        categoryId: catId('Freelance'),
        type: TxType.income.value,
        amount: 450000,
        transactionDate: monthStart.add(const Duration(days: 2)),
        description: 'Desain poster acara kampus',
        createdAt: monthStart.add(const Duration(days: 2)),
      ),
      Transaction(
        id: nextId('transactions'),
        userId: userId,
        accountId: bankId,
        categoryId: catId('Kos'),
        type: TxType.expense.value,
        amount: 750000,
        transactionDate: monthStart,
        description: 'Bayar kos bulan ini',
        createdAt: monthStart,
      ),
      Transaction(
        id: nextId('transactions'),
        userId: userId,
        accountId: walletId,
        categoryId: catId('Internet'),
        type: TxType.expense.value,
        amount: 110000,
        transactionDate: monthStart.add(const Duration(days: 1)),
        description: 'Paket data bulanan',
        createdAt: monthStart.add(const Duration(days: 1)),
      ),
      Transaction(
        id: nextId('transactions'),
        userId: userId,
        accountId: cashId,
        categoryId: catId('Makan'),
        type: TxType.expense.value,
        amount: 32000,
        transactionDate: now.subtract(const Duration(days: 2)),
        description: 'Warteg & ayam geprek',
        createdAt: now.subtract(const Duration(days: 2)),
      ),
      Transaction(
        id: nextId('transactions'),
        userId: userId,
        accountId: walletId,
        categoryId: catId('Ngopi'),
        type: TxType.expense.value,
        amount: 25000,
        transactionDate: now.subtract(const Duration(days: 1)),
        description: 'Kopi susu kerja tugas',
        createdAt: now.subtract(const Duration(days: 1)),
      ),
      Transaction(
        id: nextId('transactions'),
        userId: userId,
        accountId: cashId,
        categoryId: catId('Makan'),
        type: TxType.expense.value,
        amount: 22000,
        transactionDate: now,
        description: 'Makan siang kantin',
        createdAt: now,
      ),
      Transaction(
        id: nextId('transactions'),
        userId: userId,
        accountId: bankId,
        categoryId: catId('Makan'),
        type: TxType.expense.value,
        amount: 620000,
        transactionDate: prevMonth,
        description: 'Total makan bulan lalu',
        createdAt: prevMonth,
      ),
      Transaction(
        id: nextId('transactions'),
        userId: userId,
        accountId: bankId,
        categoryId: catId('Kos'),
        type: TxType.expense.value,
        amount: 750000,
        transactionDate: prevMonth,
        description: 'Kos bulan lalu',
        createdAt: prevMonth,
      ),
    ]);
  }
}
