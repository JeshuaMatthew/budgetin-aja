import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'default_categories.dart';

class TxType {
  static const String income = 'INCOME';
  static const String expense = 'EXPENSE';
}

class CategoryType {
  static const String income = 'INCOME';
  static const String expense = 'EXPENSE';
}

enum AccountType {
  cash('CASH', 'Tunai'),
  bank('BANK', 'Rekening Bank'),
  ewallet('EWALLET', 'E-Wallet'),
  other('OTHER', 'Lainnya');

  const AccountType(this.code, this.label);
  final String code;
  final String label;

  static AccountType fromCode(String code) {
    return AccountType.values.firstWhere(
      (e) => e.code == code,
      orElse: () => AccountType.other,
    );
  }
}

enum SubscriptionTier {
  free('FREE', 'Gratis'),
  trial('TRIAL', 'Coba Gratis 7 Hari'),
  pending('PENDING', 'Menunggu Dicek'),
  premium('PREMIUM', 'Premium'),
  rejected('REJECTED', 'Perlu Kirim Ulang');

  const SubscriptionTier(this.code, this.label);
  final String code;
  final String label;
}

enum PaymentStatus {
  pending('PENDING', 'Menunggu Dicek'),
  approved('APPROVED', 'Disetujui'),
  rejected('REJECTED', 'Ditolak');

  const PaymentStatus(this.code, this.label);
  final String code;
  final String label;

  static PaymentStatus fromCode(String code) {
    return PaymentStatus.values.firstWhere(
      (e) => e.code == code,
      orElse: () => PaymentStatus.pending,
    );
  }
}

class SubscriptionPlanInfo {
  const SubscriptionPlanInfo({
    required this.id,
    required this.label,
    required this.price,
    required this.durationDays,
    required this.subtitle,
  });

  final String id;
  final String label;
  final int price;
  final int durationDays;
  final String subtitle;

  static const List<SubscriptionPlanInfo> plans = [
    SubscriptionPlanInfo(
      id: 'MONTHLY',
      label: 'Paket Bulanan',
      price: 19000,
      durationDays: 30,
      subtitle: 'Rp19.000 / 30 hari',
    ),
    SubscriptionPlanInfo(
      id: 'SEMESTER',
      label: 'Paket Semesteran',
      price: 89000,
      durationDays: 180,
      subtitle: 'Rp89.000 / 6 bulan (Hemat 22%)',
    ),
  ];

  static SubscriptionPlanInfo byId(String id) {
    return plans.firstWhere((p) => p.id == id, orElse: () => plans.first);
  }
}

class AppUser {
  const AppUser({
    required this.id,
    this.firebaseUid,
    required this.name,
    required this.email,
    required this.passwordHash,
    required this.onboarded,
    this.status,
    required this.monthlyIncome,
    required this.moneySources,
    required this.financialGoals,
    required this.dailyReminder,
    this.reminderHour = 20,
    this.reminderMinute = 0,
    required this.privacyConsentAccepted,
    required this.subscriptionTier,
    required this.trialUsed,
    this.trialStartedAt,
    this.premiumExpiresAt,
    required this.aiQuotaUsedToday,
    this.aiQuotaDateKey,
    this.rejectionReason,
    required this.createdAt,
  });

  final int id;
  final String? firebaseUid;
  final String name;
  final String email;
  final String passwordHash;
  final bool onboarded;
  final String? status;
  final int monthlyIncome;
  final List<String> moneySources;
  final List<String> financialGoals;
  final bool dailyReminder;
  final int reminderHour;
  final int reminderMinute;
  final bool privacyConsentAccepted;
  final String subscriptionTier;
  final bool trialUsed;
  final DateTime? trialStartedAt;
  final DateTime? premiumExpiresAt;
  final int aiQuotaUsedToday;
  final String? aiQuotaDateKey;
  final String? rejectionReason;
  final DateTime createdAt;

  bool get isFirebaseBacked => firebaseUid != null && firebaseUid!.isNotEmpty;

  AppUser copyWith({
    String? firebaseUid,
    String? name,
    String? email,
    String? passwordHash,
    bool? onboarded,
    String? status,
    int? monthlyIncome,
    List<String>? moneySources,
    List<String>? financialGoals,
    bool? dailyReminder,
    int? reminderHour,
    int? reminderMinute,
    bool? privacyConsentAccepted,
    String? subscriptionTier,
    bool? trialUsed,
    DateTime? trialStartedAt,
    DateTime? premiumExpiresAt,
    bool clearPremiumExpiresAt = false,
    int? aiQuotaUsedToday,
    String? aiQuotaDateKey,
    String? rejectionReason,
    bool clearRejectionReason = false,
  }) {
    return AppUser(
      id: id,
      firebaseUid: firebaseUid ?? this.firebaseUid,
      name: name ?? this.name,
      email: email ?? this.email,
      passwordHash: passwordHash ?? this.passwordHash,
      onboarded: onboarded ?? this.onboarded,
      status: status ?? this.status,
      monthlyIncome: monthlyIncome ?? this.monthlyIncome,
      moneySources: moneySources ?? this.moneySources,
      financialGoals: financialGoals ?? this.financialGoals,
      dailyReminder: dailyReminder ?? this.dailyReminder,
      reminderHour: reminderHour ?? this.reminderHour,
      reminderMinute: reminderMinute ?? this.reminderMinute,
      privacyConsentAccepted: privacyConsentAccepted ?? this.privacyConsentAccepted,
      subscriptionTier: subscriptionTier ?? this.subscriptionTier,
      trialUsed: trialUsed ?? this.trialUsed,
      trialStartedAt: trialStartedAt ?? this.trialStartedAt,
      premiumExpiresAt: clearPremiumExpiresAt
          ? null
          : (premiumExpiresAt ?? this.premiumExpiresAt),
      aiQuotaUsedToday: aiQuotaUsedToday ?? this.aiQuotaUsedToday,
      aiQuotaDateKey: aiQuotaDateKey ?? this.aiQuotaDateKey,
      rejectionReason: clearRejectionReason ? null : (rejectionReason ?? this.rejectionReason),
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'firebaseUid': firebaseUid,
        'name': name,
        'email': email,
        'passwordHash': passwordHash,
        'onboarded': onboarded,
        'status': status,
        'monthlyIncome': monthlyIncome,
        'moneySources': moneySources,
        'financialGoals': financialGoals,
        'dailyReminder': dailyReminder,
        'reminderHour': reminderHour,
        'reminderMinute': reminderMinute,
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

  factory AppUser.fromJson(Map<String, dynamic> m) => AppUser(
        id: m['id'] as int,
        firebaseUid: m['firebaseUid'] as String?,
        name: m['name'] as String,
        email: m['email'] as String,
        passwordHash: m['passwordHash'] as String,
        onboarded: m['onboarded'] as bool? ?? false,
        status: m['status'] as String?,
        monthlyIncome: (m['monthlyIncome'] as num?)?.toInt() ?? 0,
        moneySources: List<String>.from(m['moneySources'] as List? ?? const []),
        financialGoals: List<String>.from(m['financialGoals'] as List? ?? const []),
        dailyReminder: m['dailyReminder'] as bool? ?? true,
        reminderHour: (m['reminderHour'] as num?)?.toInt() ?? 20,
        reminderMinute: (m['reminderMinute'] as num?)?.toInt() ?? 0,
        privacyConsentAccepted: m['privacyConsentAccepted'] as bool? ?? false,
        subscriptionTier: m['subscriptionTier'] as String? ?? 'FREE',
        trialUsed: m['trialUsed'] as bool? ?? false,
        trialStartedAt: m['trialStartedAt'] != null
            ? DateTime.tryParse(m['trialStartedAt'] as String)
            : null,
        premiumExpiresAt: m['premiumExpiresAt'] != null
            ? DateTime.tryParse(m['premiumExpiresAt'] as String)
            : null,
        aiQuotaUsedToday: (m['aiQuotaUsedToday'] as num?)?.toInt() ?? 0,
        aiQuotaDateKey: m['aiQuotaDateKey'] as String?,
        rejectionReason: m['rejectionReason'] as String?,
        createdAt: DateTime.tryParse(m['createdAt'] as String? ?? '') ?? DateTime.now(),
      );
}

class AccountModel {
  const AccountModel({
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

  AccountModel copyWith({String? name, String? type, int? openingBalance}) => AccountModel(
        id: id,
        userId: userId,
        name: name ?? this.name,
        type: type ?? this.type,
        openingBalance: openingBalance ?? this.openingBalance,
        createdAt: createdAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'userId': userId,
        'name': name,
        'type': type,
        'openingBalance': openingBalance,
        'createdAt': createdAt.toIso8601String(),
      };

  factory AccountModel.fromJson(Map<String, dynamic> m) => AccountModel(
        id: m['id'] as int,
        userId: m['userId'] as int,
        name: m['name'] as String,
        type: m['type'] as String,
        openingBalance: (m['openingBalance'] as num?)?.toInt() ?? 0,
        createdAt: DateTime.tryParse(m['createdAt'] as String? ?? '') ?? DateTime.now(),
      );
}

class CategoryModel {
  const CategoryModel({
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

  Map<String, dynamic> toJson() => {
        'id': id,
        'userId': userId,
        'name': name,
        'type': type,
        'icon': icon,
        'colorIndex': colorIndex,
      };

  factory CategoryModel.fromJson(Map<String, dynamic> m) => CategoryModel(
        id: m['id'] as int,
        userId: m['userId'] as int,
        name: m['name'] as String,
        type: m['type'] as String,
        icon: m['icon'] as String? ?? 'category',
        colorIndex: (m['colorIndex'] as num?)?.toInt() ?? 0,
      );
}

class TransactionModel {
  const TransactionModel({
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

  TransactionModel copyWith({
    int? accountId,
    int? categoryId,
    String? type,
    int? amount,
    DateTime? transactionDate,
    String? description,
    bool clearDescription = false,
  }) =>
      TransactionModel(
        id: id,
        userId: userId,
        accountId: accountId ?? this.accountId,
        categoryId: categoryId ?? this.categoryId,
        type: type ?? this.type,
        amount: amount ?? this.amount,
        transactionDate: transactionDate ?? this.transactionDate,
        description: clearDescription ? null : (description ?? this.description),
        createdAt: createdAt,
      );

  Map<String, dynamic> toJson() => {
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

  factory TransactionModel.fromJson(Map<String, dynamic> m) => TransactionModel(
        id: m['id'] as int,
        userId: m['userId'] as int,
        accountId: m['accountId'] as int,
        categoryId: m['categoryId'] as int,
        type: m['type'] as String,
        amount: (m['amount'] as num).toInt(),
        transactionDate: DateTime.tryParse(m['transactionDate'] as String? ?? '') ?? DateTime.now(),
        description: m['description'] as String?,
        createdAt: DateTime.tryParse(m['createdAt'] as String? ?? '') ?? DateTime.now(),
      );
}

class BudgetModel {
  const BudgetModel({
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

  BudgetModel copyWith({int? amount}) => BudgetModel(
        id: id,
        userId: userId,
        categoryId: categoryId,
        monthKey: monthKey,
        amount: amount ?? this.amount,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'userId': userId,
        'categoryId': categoryId,
        'monthKey': monthKey,
        'amount': amount,
      };

  factory BudgetModel.fromJson(Map<String, dynamic> m) => BudgetModel(
        id: m['id'] as int,
        userId: m['userId'] as int,
        categoryId: m['categoryId'] as int,
        monthKey: (m['monthKey'] as num).toInt(),
        amount: (m['amount'] as num).toInt(),
      );
}

class SavingsGoalModel {
  const SavingsGoalModel({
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

  SavingsGoalModel copyWith({
    String? name,
    int? targetAmount,
    int? currentAmount,
    DateTime? targetDate,
    bool clearTargetDate = false,
  }) =>
      SavingsGoalModel(
        id: id,
        userId: userId,
        name: name ?? this.name,
        targetAmount: targetAmount ?? this.targetAmount,
        currentAmount: currentAmount ?? this.currentAmount,
        targetDate: clearTargetDate ? null : (targetDate ?? this.targetDate),
        createdAt: createdAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'userId': userId,
        'name': name,
        'targetAmount': targetAmount,
        'currentAmount': currentAmount,
        'targetDate': targetDate?.toIso8601String(),
        'createdAt': createdAt.toIso8601String(),
      };

  factory SavingsGoalModel.fromJson(Map<String, dynamic> m) => SavingsGoalModel(
        id: m['id'] as int,
        userId: m['userId'] as int,
        name: m['name'] as String,
        targetAmount: (m['targetAmount'] as num).toInt(),
        currentAmount: (m['currentAmount'] as num?)?.toInt() ?? 0,
        targetDate: m['targetDate'] != null
            ? DateTime.tryParse(m['targetDate'] as String)
            : null,
        createdAt: DateTime.tryParse(m['createdAt'] as String? ?? '') ?? DateTime.now(),
      );
}

class PaymentSubmissionModel {
  const PaymentSubmissionModel({
    required this.id,
    this.remoteDocId,
    this.firebaseUid,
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
  final String? remoteDocId;
  final String? firebaseUid;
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

  PaymentSubmissionModel copyWith({
    String? remoteDocId,
    String? firebaseUid,
    String? status,
    String? rejectionReason,
    bool clearRejectionReason = false,
    DateTime? reviewedAt,
    String? reviewedBy,
  }) =>
      PaymentSubmissionModel(
        id: id,
        remoteDocId: remoteDocId ?? this.remoteDocId,
        firebaseUid: firebaseUid ?? this.firebaseUid,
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
        rejectionReason: clearRejectionReason ? null : (rejectionReason ?? this.rejectionReason),
        submittedAt: submittedAt,
        reviewedAt: reviewedAt ?? this.reviewedAt,
        reviewedBy: reviewedBy ?? this.reviewedBy,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'remoteDocId': remoteDocId,
        'firebaseUid': firebaseUid,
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

  factory PaymentSubmissionModel.fromJson(Map<String, dynamic> m) => PaymentSubmissionModel(
        id: (m['id'] as num).toInt(),
        remoteDocId: m['remoteDocId'] as String? ?? m['_docId'] as String?,
        firebaseUid: m['firebaseUid'] as String? ?? m['uid'] as String?,
        userId: (m['userId'] as num?)?.toInt() ?? 0,
        userName: m['userName'] as String,
        userEmail: m['userEmail'] as String,
        planId: m['planId'] as String,
        planLabel: m['planLabel'] as String,
        amount: (m['amount'] as num).toInt(),
        paymentMethod: m['paymentMethod'] as String,
        proofImageDataUrl: m['proofImageDataUrl'] as String,
        proofFileName: m['proofFileName'] as String,
        note: m['note'] as String?,
        status: m['status'] as String,
        rejectionReason: m['rejectionReason'] as String?,
        submittedAt: DateTime.tryParse(m['submittedAt'] as String? ?? '') ?? DateTime.now(),
        reviewedAt: m['reviewedAt'] != null
            ? DateTime.tryParse(m['reviewedAt'] as String)
            : null,
        reviewedBy: m['reviewedBy'] as String?,
      );
}

class VerificationAuditLogModel {
  const VerificationAuditLogModel({
    required this.id,
    this.firebaseUid,
    required this.submissionId,
    required this.userId,
    required this.userName,
    required this.action,
    required this.adminLabel,
    this.reason,
    required this.createdAt,
  });

  final int id;
  final String? firebaseUid;
  final int submissionId;
  final int userId;
  final String userName;
  final String action;
  final String adminLabel;
  final String? reason;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'firebaseUid': firebaseUid,
        'submissionId': submissionId,
        'userId': userId,
        'userName': userName,
        'action': action,
        'adminLabel': adminLabel,
        'reason': reason,
        'createdAt': createdAt.toIso8601String(),
      };

  factory VerificationAuditLogModel.fromJson(Map<String, dynamic> m) =>
      VerificationAuditLogModel(
        id: (m['id'] as num).toInt(),
        firebaseUid: m['firebaseUid'] as String? ?? m['uid'] as String?,
        submissionId: int.tryParse('${m['submissionId']}'.replaceFirst('sub_', '')) ?? 0,
        userId: (m['userId'] as num?)?.toInt() ?? 0,
        userName: m['userName'] as String,
        action: m['action'] as String,
        adminLabel: m['adminLabel'] as String,
        reason: m['reason'] as String?,
        createdAt: DateTime.tryParse(m['createdAt'] as String? ?? '') ?? DateTime.now(),
      );
}

String hashPasswordSync(String password) {
  final bytes = utf8.encode(password);
  return sha256.convert(bytes).toString();
}

class AppDatabase extends ChangeNotifier {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  static const String _storageKey = 'budgetin_aja_db_v1';

  List<AppUser> users = [];
  List<AccountModel> accounts = [];
  List<CategoryModel> categories = [];
  List<TransactionModel> transactions = [];
  List<BudgetModel> budgets = [];
  List<SavingsGoalModel> savingsGoals = [];
  List<PaymentSubmissionModel> paymentSubmissions = [];
  List<VerificationAuditLogModel> verificationLogs = [];
  Map<String, int> _seq = {};

  bool _initialized = false;
  Future<void>? _initFuture;
  void Function()? onPersistCallback;

  Future<void> ensureInitialized() {
    if (_initialized) return Future.value();
    return _initFuture ??= _load();
  }

  int nextId(String table) {
    final next = (_seq[table] ?? 0) + 1;
    _seq[table] = next;
    return next;
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw != null && raw.trim().isNotEmpty) {
        final data = jsonDecode(raw) as Map<String, dynamic>;
        users = (data['users'] as List? ?? const [])
            .map((e) => AppUser.fromJson(e as Map<String, dynamic>))
            .toList();
        accounts = (data['accounts'] as List? ?? const [])
            .map((e) => AccountModel.fromJson(e as Map<String, dynamic>))
            .toList();
        categories = (data['categories'] as List? ?? const [])
            .map((e) => CategoryModel.fromJson(e as Map<String, dynamic>))
            .toList();
        transactions = (data['transactions'] as List? ?? const [])
            .map((e) => TransactionModel.fromJson(e as Map<String, dynamic>))
            .toList();
        budgets = (data['budgets'] as List? ?? const [])
            .map((e) => BudgetModel.fromJson(e as Map<String, dynamic>))
            .toList();
        savingsGoals = (data['savingsGoals'] as List? ?? const [])
            .map((e) => SavingsGoalModel.fromJson(e as Map<String, dynamic>))
            .toList();
        paymentSubmissions = (data['paymentSubmissions'] as List? ?? const [])
            .map((e) => PaymentSubmissionModel.fromJson(e as Map<String, dynamic>))
            .toList();
        verificationLogs = (data['verificationLogs'] as List? ?? const [])
            .map((e) => VerificationAuditLogModel.fromJson(e as Map<String, dynamic>))
            .toList();
        final rawSeq = data['seq'] as Map<String, dynamic>? ?? const {};
        _seq = rawSeq.map((k, v) => MapEntry(k, (v as num).toInt()));
      } else {
        _seedDemoData();
        await _saveToStorage();
      }
    } catch (_) {
      if (users.isEmpty) {
        _seedDemoData();
      }
    } finally {
      _initialized = true;
    }
  }

  Future<void> _saveToStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final payload = jsonEncode({
        'users': users.map((e) => e.toJson()).toList(),
        'accounts': accounts.map((e) => e.toJson()).toList(),
        'categories': categories.map((e) => e.toJson()).toList(),
        'transactions': transactions.map((e) => e.toJson()).toList(),
        'budgets': budgets.map((e) => e.toJson()).toList(),
        'savingsGoals': savingsGoals.map((e) => e.toJson()).toList(),
        'paymentSubmissions': paymentSubmissions.map((e) => e.toJson()).toList(),
        'verificationLogs': verificationLogs.map((e) => e.toJson()).toList(),
        'seq': _seq,
      });
      await prefs.setString(_storageKey, payload);
    } catch (_) {
      // Ignore storage failures
    }
  }

  void persist({bool triggerCloudSync = true}) {
    notifyListeners();
    _saveToStorage();
    if (triggerCloudSync) {
      onPersistCallback?.call();
    }
  }

  void _seedDemoData() {
    final now = DateTime.now();
    final demoHash = hashPasswordSync('demo123');

    final userId = nextId('users');
    users.add(
      AppUser(
        id: userId,
        name: 'Budi Santoso',
        email: 'demo@kampus.ac.id',
        passwordHash: demoHash,
        onboarded: true,
        status: 'Mahasiswa',
        monthlyIncome: 2500000,
        moneySources: const ['Orang tua', 'Freelance'],
        financialGoals: const ['Mengontrol pengeluaran', 'Menabung'],
        dailyReminder: true,
        privacyConsentAccepted: false,
        subscriptionTier: SubscriptionTier.free.code,
        trialUsed: false,
        aiQuotaUsedToday: 0,
        createdAt: now.subtract(const Duration(days: 35)),
      ),
    );

    final sitiId = nextId('users');
    users.add(
      AppUser(
        id: sitiId,
        name: 'Siti Aminah',
        email: 'siti@kampus.ac.id',
        passwordHash: demoHash,
        onboarded: true,
        status: 'Mahasiswa + freelance',
        monthlyIncome: 3000000,
        moneySources: const ['Beasiswa', 'Freelance'],
        financialGoals: const ['Menabung'],
        dailyReminder: true,
        privacyConsentAccepted: true,
        subscriptionTier: SubscriptionTier.pending.code,
        trialUsed: true,
        trialStartedAt: now.subtract(const Duration(days: 3)),
        aiQuotaUsedToday: 0,
        createdAt: now.subtract(const Duration(days: 15)),
      ),
    );

    final rizkyId = nextId('users');
    users.add(
      AppUser(
        id: rizkyId,
        name: 'Rizky Pratama',
        email: 'rizky@kampus.ac.id',
        passwordHash: demoHash,
        onboarded: true,
        status: 'Mahasiswa + kerja',
        monthlyIncome: 3500000,
        moneySources: const ['Part-time'],
        financialGoals: const ['Mengatur uang bulanan'],
        dailyReminder: true,
        privacyConsentAccepted: true,
        subscriptionTier: SubscriptionTier.premium.code,
        trialUsed: true,
        trialStartedAt: now.subtract(const Duration(days: 20)),
        premiumExpiresAt: now.add(const Duration(days: 165)),
        aiQuotaUsedToday: 0,
        createdAt: now.subtract(const Duration(days: 25)),
      ),
    );

    final pendingSubId = nextId('paymentSubmissions');
    paymentSubmissions.add(
      PaymentSubmissionModel(
        id: pendingSubId,
        userId: sitiId,
        userName: 'Siti Aminah',
        userEmail: 'siti@kampus.ac.id',
        planId: 'MONTHLY',
        planLabel: 'Paket Bulanan',
        amount: 19000,
        paymentMethod: 'QRIS Statis',
        proofImageDataUrl:
            'receipt://REF-QRIS-20261123-8821|Siti Aminah|Rp19.000|QRIS Statis Budgetin Aja',
        proofFileName: 'bukti_qris_siti.png',
        note: 'Sudah transfer dari GoPay ke QRIS Budgetin Aja',
        status: PaymentStatus.pending.code,
        submittedAt: now.subtract(const Duration(hours: 2)),
      ),
    );

    final approvedSubId = nextId('paymentSubmissions');
    paymentSubmissions.add(
      PaymentSubmissionModel(
        id: approvedSubId,
        userId: rizkyId,
        userName: 'Rizky Pratama',
        userEmail: 'rizky@kampus.ac.id',
        planId: 'SEMESTER',
        planLabel: 'Paket Semesteran',
        amount: 89000,
        paymentMethod: 'Transfer BCA',
        proofImageDataUrl:
            'receipt://TRF-BCA-20261110-4410|Rizky Pratama|Rp89.000|Rekening BCA Tim',
        proofFileName: 'struk_bca_rizky.jpg',
        note: 'Paket semesteran 6 bulan',
        status: PaymentStatus.approved.code,
        submittedAt: now.subtract(const Duration(days: 15)),
        reviewedAt: now.subtract(const Duration(days: 14, hours: 22)),
        reviewedBy: 'Admin Keuangan (Lokal)',
      ),
    );

    verificationLogs.add(
      VerificationAuditLogModel(
        id: nextId('verificationLogs'),
        submissionId: approvedSubId,
        userId: rizkyId,
        userName: 'Rizky Pratama',
        action: PaymentStatus.approved.code,
        adminLabel: 'Admin Keuangan (Lokal)',
        reason: 'Nominal Rp89.000 tervalidasi masuk rekening BCA.',
        createdAt: now.subtract(const Duration(days: 14, hours: 22)),
      ),
    );

    final cashId = nextId('accounts');
    final bankId = nextId('accounts');
    final walletId = nextId('accounts');
    accounts.addAll([
      AccountModel(
        id: cashId,
        userId: userId,
        name: 'Tunai',
        type: AccountType.cash.code,
        openingBalance: 250000,
        createdAt: now.subtract(const Duration(days: 30)),
      ),
      AccountModel(
        id: bankId,
        userId: userId,
        name: 'BCA',
        type: AccountType.bank.code,
        openingBalance: 850000,
        createdAt: now.subtract(const Duration(days: 30)),
      ),
      AccountModel(
        id: walletId,
        userId: userId,
        name: 'DANA',
        type: AccountType.ewallet.code,
        openingBalance: 320000,
        createdAt: now.subtract(const Duration(days: 30)),
      ),
    ]);

    for (final spec in kDefaultCategories) {
      categories.add(
        CategoryModel(
          id: nextId('categories'),
          userId: userId,
          name: spec.name,
          type: spec.type,
          icon: spec.icon,
          colorIndex: spec.colorIndex,
        ),
      );
    }

    int catId(String name) =>
        categories.firstWhere((c) => c.userId == userId && c.name == name).id;

    final monthKey = now.year * 100 + now.month;
    budgets.addAll([
      BudgetModel(id: nextId('budgets'), userId: userId, categoryId: catId('Makan'), monthKey: monthKey, amount: 900000),
      BudgetModel(id: nextId('budgets'), userId: userId, categoryId: catId('Bus'), monthKey: monthKey, amount: 250000),
      BudgetModel(id: nextId('budgets'), userId: userId, categoryId: catId('Internet'), monthKey: monthKey, amount: 150000),
      BudgetModel(id: nextId('budgets'), userId: userId, categoryId: catId('Kos'), monthKey: monthKey, amount: 750000),
    ]);

    savingsGoals.add(
      SavingsGoalModel(
        id: nextId('savingsGoals'),
        userId: userId,
        name: 'Laptop Kuliah',
        targetAmount: 8000000,
        currentAmount: 2400000,
        targetDate: DateTime(now.year + 1, 3, 1),
        createdAt: now.subtract(const Duration(days: 20)),
      ),
    );

    final monthStart = DateTime(now.year, now.month, 1);
    final monthStartPlus1 = DateTime(now.year, now.month, 2);
    final monthStartPlus2 = DateTime(now.year, now.month, 3);
    final prevMonth = DateTime(now.year, now.month - 1, 15);

    transactions.addAll([
      TransactionModel(
        id: nextId('transactions'),
        userId: userId,
        accountId: bankId,
        categoryId: catId('Uang Saku'),
        type: TxType.income,
        amount: 2000000,
        transactionDate: monthStart,
        description: 'Kiriman bulanan orang tua',
        createdAt: monthStart,
      ),
      TransactionModel(
        id: nextId('transactions'),
        userId: userId,
        accountId: walletId,
        categoryId: catId('Freelance'),
        type: TxType.income,
        amount: 450000,
        transactionDate: monthStartPlus2,
        description: 'Desain poster acara kampus',
        createdAt: monthStartPlus2,
      ),
      TransactionModel(
        id: nextId('transactions'),
        userId: userId,
        accountId: bankId,
        categoryId: catId('Kos'),
        type: TxType.expense,
        amount: 750000,
        transactionDate: monthStart,
        description: 'Bayar kos bulan ini',
        createdAt: monthStart,
      ),
      TransactionModel(
        id: nextId('transactions'),
        userId: userId,
        accountId: walletId,
        categoryId: catId('Internet'),
        type: TxType.expense,
        amount: 110000,
        transactionDate: monthStartPlus1,
        description: 'Paket data bulanan',
        createdAt: monthStartPlus1,
      ),
      TransactionModel(
        id: nextId('transactions'),
        userId: userId,
        accountId: cashId,
        categoryId: catId('Makan'),
        type: TxType.expense,
        amount: 32000,
        transactionDate: now.subtract(const Duration(days: 2)),
        description: 'Warteg & ayam geprek',
        createdAt: now.subtract(const Duration(days: 2)),
      ),
      TransactionModel(
        id: nextId('transactions'),
        userId: userId,
        accountId: walletId,
        categoryId: catId('Ngopi'),
        type: TxType.expense,
        amount: 25000,
        transactionDate: now.subtract(const Duration(days: 1)),
        description: 'Kopi susu kerja tugas',
        createdAt: now.subtract(const Duration(days: 1)),
      ),
      TransactionModel(
        id: nextId('transactions'),
        userId: userId,
        accountId: cashId,
        categoryId: catId('Makan'),
        type: TxType.expense,
        amount: 22000,
        transactionDate: now,
        description: 'Makan siang kantin',
        createdAt: now,
      ),
      TransactionModel(
        id: nextId('transactions'),
        userId: userId,
        accountId: bankId,
        categoryId: catId('Makan'),
        type: TxType.expense,
        amount: 620000,
        transactionDate: prevMonth,
        description: 'Total makan bulan lalu',
        createdAt: prevMonth,
      ),
      TransactionModel(
        id: nextId('transactions'),
        userId: userId,
        accountId: bankId,
        categoryId: catId('Kos'),
        type: TxType.expense,
        amount: 750000,
        transactionDate: prevMonth,
        description: 'Kos bulan lalu',
        createdAt: prevMonth,
      ),
    ]);
  }
}
