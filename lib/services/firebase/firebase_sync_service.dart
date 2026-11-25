import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/utils/web_file_helper.dart';
import '../../data/app_database.dart';
import '../../data/providers.dart';
import '../../data/subscription_repository.dart';
import 'firebase_bridge.dart';

class CloudSyncState {
  const CloudSyncState({
    this.firebaseAvailable = false,
    this.firebaseUser,
    this.isFirebaseAdmin = false,
    this.syncing = false,
    this.lastSyncedAt,
    this.errorMessage,
    this.remoteSubmissions = const [],
    this.remoteLogs = const [],
    this.remoteUsers = const [],
  });

  final bool firebaseAvailable;
  final FirebaseAuthUserInfo? firebaseUser;
  final bool isFirebaseAdmin;
  final bool syncing;
  final DateTime? lastSyncedAt;
  final String? errorMessage;
  final List<PaymentSubmissionModel> remoteSubmissions;
  final List<VerificationAuditLogModel> remoteLogs;
  final List<AppUser> remoteUsers;

  bool get isSignedIn => firebaseUser != null;

  CloudSyncState copyWith({
    bool? firebaseAvailable,
    FirebaseAuthUserInfo? firebaseUser,
    bool clearFirebaseUser = false,
    bool? isFirebaseAdmin,
    bool? syncing,
    DateTime? lastSyncedAt,
    String? errorMessage,
    bool clearError = false,
    List<PaymentSubmissionModel>? remoteSubmissions,
    List<VerificationAuditLogModel>? remoteLogs,
    List<AppUser>? remoteUsers,
  }) {
    return CloudSyncState(
      firebaseAvailable: firebaseAvailable ?? this.firebaseAvailable,
      firebaseUser: clearFirebaseUser ? null : (firebaseUser ?? this.firebaseUser),
      isFirebaseAdmin: isFirebaseAdmin ?? this.isFirebaseAdmin,
      syncing: syncing ?? this.syncing,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      remoteSubmissions: remoteSubmissions ?? this.remoteSubmissions,
      remoteLogs: remoteLogs ?? this.remoteLogs,
      remoteUsers: remoteUsers ?? this.remoteUsers,
    );
  }
}

class FirebaseSyncService extends StateNotifier<CloudSyncState> {
  FirebaseSyncService(this._ref) : super(const CloudSyncState());

  final Ref _ref;
  String? _activeUid;
  int _lastPendingCount = -1;
  String? _lastKnownTier;
  Timer? _debounceTimer;
  bool _suppressAutoPush = false;

  Future<void> initialize() async {
    final available = await FirebaseBridge.isConfigured();
    if (!mounted) return;
    state = state.copyWith(firebaseAvailable: available);
    if (!available) return;

    final fbUser = await FirebaseBridge.getCurrentUser();
    if (!mounted || fbUser == null) return;

    final authRepo = _ref.read(authRepoProvider);
    final localUser = await authRepo.signInOrLinkFirebaseUser(fbUser);
    if (!mounted) return;
    _ref.read(currentUserIdProvider.notifier).state = localUser.id;
    await _attachSession(fbUser, localUser);
  }

  Future<AppUser> signInWithGoogle() async {
    state = state.copyWith(syncing: true, clearError: true);
    try {
      final fbUser = await FirebaseBridge.signInWithGoogle();
      if (fbUser == null) {
        throw Exception('Login Google dibatalkan atau dialihkan.');
      }
      final authRepo = _ref.read(authRepoProvider);
      final localUser = await authRepo.signInOrLinkFirebaseUser(fbUser);
      _ref.read(currentUserIdProvider.notifier).state = localUser.id;
      await _attachSession(fbUser, localUser);
      final signedIn = _ref.read(currentUserProvider) ?? localUser;
      return signedIn;
    } catch (e) {
      state = state.copyWith(
        syncing: false,
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
      );
      rethrow;
    }
  }

  Future<void> _attachSession(FirebaseAuthUserInfo fbUser, AppUser localUser) async {
    _activeUid = fbUser.uid;
    final isAdmin = await FirebaseBridge.checkIsAdmin();
    if (!mounted) return;

    state = state.copyWith(
      firebaseUser: fbUser,
      isFirebaseAdmin: isAdmin,
      syncing: true,
      clearError: true,
    );

    final db = AppDatabase.instance;
    db.onPersistCallback = _scheduleCloudSync;

    try {
      final docPath = 'users/${fbUser.uid}';
      final existing = await FirebaseBridge.getDocument(docPath);
      if (existing == null) {
        await FirebaseBridge.setDocument(
          docPath,
          _buildInitialUserDoc(localUser, fbUser),
          merge: false,
        );
      } else {
        _applyRemoteUserDoc(localUser.id, existing);
      }

      // Subscribe to real-time user document changes (status, trial, premium, rejection reason)
      FirebaseBridge.subscribeDocument(
        'user_${fbUser.uid}',
        docPath,
        onData: (doc) {
          if (doc == null) return;
          final currentId = _ref.read(currentUserIdProvider);
          if (currentId != null) {
            _applyRemoteUserDoc(currentId, doc);
          }
        },
        onError: (err) {
          if (mounted) state = state.copyWith(errorMessage: err);
        },
      );

      // Subscribe to user's own payment submissions or all submissions for admin
      if (isAdmin) {
        FirebaseBridge.subscribeCollection(
          'admin_submissions',
          'paymentSubmissions',
          onData: (rows) {
            if (!mounted) return;
            final list = rows
                .map((r) => PaymentSubmissionModel.fromJson(_normalizeSubmissionRow(r)))
                .toList()
              ..sort((a, b) => b.submittedAt.compareTo(a.submittedAt));
            final pendingNow =
                list.where((s) => s.status == PaymentStatus.pending.code).length;
            if (_lastPendingCount >= 0 && pendingNow > _lastPendingCount) {
              WebFileHelper.showBrowserNotification(
                title: 'Budgetin Aja Admin',
                body: '$pendingNow bukti bayar baru menunggu verifikasi.',
              );
            }
            _lastPendingCount = pendingNow;
            state = state.copyWith(remoteSubmissions: list);
          },
          onError: (err) {
            if (mounted) state = state.copyWith(errorMessage: err);
          },
        );

        FirebaseBridge.subscribeCollection(
          'admin_logs',
          'verificationLogs',
          onData: (rows) {
            if (!mounted) return;
            final logs = rows
                .map((r) => VerificationAuditLogModel.fromJson(_normalizeLogRow(r)))
                .toList()
              ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
            state = state.copyWith(remoteLogs: logs);
          },
        );

        FirebaseBridge.subscribeCollection(
          'admin_users',
          'users',
          onData: (rows) {
            if (!mounted) return;
            final users = <AppUser>[];
            for (var i = 0; i < rows.length; i++) {
              final r = rows[i];
              users.add(_remoteUserToAppUser(i + 1, r));
            }
            state = state.copyWith(remoteUsers: users);
          },
        );
      } else {
        FirebaseBridge.subscribeCollection(
          'user_submissions_${fbUser.uid}',
          'paymentSubmissions',
          whereField: 'uid',
          whereValue: fbUser.uid,
          onData: (rows) {
            if (!mounted) return;
            final list = rows
                .map((r) => PaymentSubmissionModel.fromJson(_normalizeSubmissionRow(r)))
                .toList()
              ..sort((a, b) => b.submittedAt.compareTo(a.submittedAt));
            state = state.copyWith(remoteSubmissions: list);
          },
          onError: (err) {
            if (mounted) state = state.copyWith(errorMessage: err);
          },
        );
      }

      final latestUser = _ref.read(currentUserProvider) ?? localUser;
      _lastKnownTier = SubscriptionRepository.effectiveTier(latestUser).code;
      if (SubscriptionRepository.hasPremiumAccess(latestUser)) {
        await pullHybridVault(latestUser);
      }

      if (mounted) {
        state = state.copyWith(
          syncing: false,
          lastSyncedAt: DateTime.now(),
        );
      }
    } catch (e) {
      if (mounted) {
        state = state.copyWith(
          syncing: false,
          errorMessage: e.toString().replaceFirst('Exception: ', ''),
        );
      }
    }
  }

  Map<String, dynamic> _normalizeSubmissionRow(Map<String, dynamic> r) {
    return {
      ...r,
      'remoteDocId': r['_docId'] ?? 'sub_${r['id']}',
      'firebaseUid': r['uid'],
      'userId': (r['userId'] as num?)?.toInt() ?? 0,
    };
  }

  Map<String, dynamic> _normalizeLogRow(Map<String, dynamic> r) {
    return {
      ...r,
      'firebaseUid': r['uid'],
      'userId': (r['userId'] as num?)?.toInt() ?? 0,
    };
  }

  AppUser _remoteUserToAppUser(int syntheticId, Map<String, dynamic> m) {
    return AppUser(
      id: syntheticId,
      firebaseUid: m['uid'] as String? ?? m['_docId'] as String?,
      name: m['name'] as String? ?? 'Mahasiswa',
      email: m['email'] as String? ?? '',
      passwordHash: '',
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

  void _applyRemoteUserDoc(int localUserId, Map<String, dynamic> doc) {
    final db = AppDatabase.instance;
    final idx = db.users.indexWhere((u) => u.id == localUserId);
    if (idx == -1) return;
    final cur = db.users[idx];

    final nextTier = doc['subscriptionTier'] as String? ?? cur.subscriptionTier;
    final nextExp = doc['premiumExpiresAt'] != null
        ? DateTime.tryParse(doc['premiumExpiresAt'] as String)
        : null;
    final nextReason = doc['rejectionReason'] as String?;

    final updated = cur.copyWith(
      firebaseUid: doc['uid'] as String? ?? cur.firebaseUid,
      name: doc['name'] as String? ?? cur.name,
      onboarded: doc['onboarded'] as bool? ?? cur.onboarded,
      status: doc['status'] as String? ?? cur.status,
      monthlyIncome: (doc['monthlyIncome'] as num?)?.toInt() ?? cur.monthlyIncome,
      moneySources: doc['moneySources'] is List
          ? List<String>.from(doc['moneySources'] as List)
          : cur.moneySources,
      financialGoals: doc['financialGoals'] is List
          ? List<String>.from(doc['financialGoals'] as List)
          : cur.financialGoals,
      dailyReminder: doc['dailyReminder'] as bool? ?? cur.dailyReminder,
      reminderHour: (doc['reminderHour'] as num?)?.toInt() ?? cur.reminderHour,
      reminderMinute: (doc['reminderMinute'] as num?)?.toInt() ?? cur.reminderMinute,
      privacyConsentAccepted:
          doc['privacyConsentAccepted'] as bool? ?? cur.privacyConsentAccepted,
      subscriptionTier: nextTier,
      trialUsed: doc['trialUsed'] as bool? ?? cur.trialUsed,
      trialStartedAt: doc['trialStartedAt'] != null
          ? DateTime.tryParse(doc['trialStartedAt'] as String)
          : cur.trialStartedAt,
      premiumExpiresAt: nextExp,
      clearPremiumExpiresAt: nextExp == null && cur.premiumExpiresAt != null,
      aiQuotaUsedToday: (doc['aiQuotaUsedToday'] as num?)?.toInt() ?? cur.aiQuotaUsedToday,
      aiQuotaDateKey: doc['aiQuotaDateKey'] as String? ?? cur.aiQuotaDateKey,
      rejectionReason: nextReason,
      clearRejectionReason: nextReason == null,
    );

    if (_lastKnownTier != null && _lastKnownTier != nextTier) {
      if (nextTier == SubscriptionTier.premium.code) {
        WebFileHelper.showBrowserNotification(
          title: 'Budgetin Aja Premium Aktif',
          body: 'Pembayaranmu disetujui Admin. Kuota AI 50/hari & Cloud Sync aktif!',
        );
      } else if (nextTier == SubscriptionTier.rejected.code) {
        WebFileHelper.showBrowserNotification(
          title: 'Bukti Pembayaran Ditolak',
          body: nextReason ?? 'Silakan unggah ulang bukti transfer di halaman Langganan.',
        );
      }
    }
    _lastKnownTier = nextTier;

    _suppressAutoPush = true;
    db.users[idx] = updated;
    db.persist(triggerCloudSync: false);
    _suppressAutoPush = false;
  }

  Map<String, dynamic> _buildInitialUserDoc(AppUser u, FirebaseAuthUserInfo fbUser) {
    final nowIso = DateTime.now().toIso8601String();
    return {
      'uid': fbUser.uid,
      'name': u.name,
      'email': fbUser.email.isNotEmpty ? fbUser.email : u.email,
      'onboarded': u.onboarded,
      if (u.status != null) 'status': u.status,
      'monthlyIncome': u.monthlyIncome,
      'moneySources': u.moneySources.take(10).toList(),
      'financialGoals': u.financialGoals.take(10).toList(),
      'dailyReminder': u.dailyReminder,
      'reminderHour': u.reminderHour,
      'reminderMinute': u.reminderMinute,
      'privacyConsentAccepted': u.privacyConsentAccepted,
      'subscriptionTier': 'FREE',
      'trialUsed': false,
      'aiQuotaUsedToday': u.aiQuotaUsedToday.clamp(0, 50),
      if (u.aiQuotaDateKey != null) 'aiQuotaDateKey': u.aiQuotaDateKey,
      'createdAt': u.createdAt.toIso8601String(),
      'updatedAt': nowIso,
    };
  }

  void _scheduleCloudSync() {
    if (_suppressAutoPush || _activeUid == null) return;
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 450), () {
      syncCurrentUserToCloud();
    });
  }

  Future<void> syncCurrentUserToCloud() async {
    final user = _ref.read(currentUserProvider);
    final uid = _activeUid;
    if (user == null || uid == null || user.firebaseUid != uid) return;

    state = state.copyWith(syncing: true, clearError: true);
    try {
      await FirebaseBridge.updateDocument('users/$uid', {
        'name': user.name,
        'onboarded': user.onboarded,
        if (user.status != null) 'status': user.status,
        'monthlyIncome': user.monthlyIncome,
        'moneySources': user.moneySources.take(10).toList(),
        'financialGoals': user.financialGoals.take(10).toList(),
        'dailyReminder': user.dailyReminder,
        'reminderHour': user.reminderHour,
        'reminderMinute': user.reminderMinute,
        'privacyConsentAccepted': user.privacyConsentAccepted,
        'aiQuotaUsedToday': user.aiQuotaUsedToday.clamp(0, 50),
        if (user.aiQuotaDateKey != null) 'aiQuotaDateKey': user.aiQuotaDateKey,
        'updatedAt': DateTime.now().toIso8601String(),
      });

      if (SubscriptionRepository.hasPremiumAccess(user)) {
        await _pushHybridVault(uid, user);
      }

      if (mounted) {
        state = state.copyWith(syncing: false, lastSyncedAt: DateTime.now());
      }
    } catch (e) {
      if (mounted) {
        state = state.copyWith(
          syncing: false,
          errorMessage: e.toString().replaceFirst('Exception: ', ''),
        );
      }
    }
  }

  Future<void> activateTrialInCloud(AppUser user) async {
    final uid = user.firebaseUid;
    if (uid == null || uid.isEmpty) return;
    await FirebaseBridge.updateDocument('users/$uid', {
      'trialUsed': true,
      'trialStartedAt': (user.trialStartedAt ?? DateTime.now()).toIso8601String(),
      'subscriptionTier': SubscriptionTier.trial.code,
      'rejectionReason': null,
      'updatedAt': DateTime.now().toIso8601String(),
    });
    await _pushHybridVault(uid, user);
  }

  Future<void> submitPaymentProofToCloud(AppUser user, PaymentSubmissionModel sub) async {
    final uid = user.firebaseUid;
    if (uid == null || uid.isEmpty) return;

    final docId = 'sub_${sub.id}';
    await FirebaseBridge.setDocument('paymentSubmissions/$docId', {
      'id': sub.id,
      'uid': uid,
      'userName': sub.userName,
      'userEmail': sub.userEmail,
      'planId': sub.planId,
      'planLabel': sub.planLabel,
      'amount': sub.amount,
      'paymentMethod': sub.paymentMethod,
      'proofImageDataUrl': sub.proofImageDataUrl,
      'proofFileName': sub.proofFileName,
      if (sub.note != null && sub.note!.isNotEmpty) 'note': sub.note,
      'status': PaymentStatus.pending.code,
      'submittedAt': sub.submittedAt.toIso8601String(),
    }, merge: false);

    await FirebaseBridge.updateDocument('users/$uid', {
      'subscriptionTier': SubscriptionTier.pending.code,
      'rejectionReason': null,
      'updatedAt': DateTime.now().toIso8601String(),
    });
  }

  Future<void> adminApproveSubmission(PaymentSubmissionModel sub, String adminLabel) async {
    final adminUid = state.firebaseUser?.uid;
    final targetUid = sub.firebaseUid;
    if (adminUid == null || targetUid == null || !state.isFirebaseAdmin) return;

    final now = DateTime.now();
    final plan = SubscriptionPlanInfo.byId(sub.planId);
    final docId = sub.remoteDocId ?? 'sub_${sub.id}';

    await FirebaseBridge.updateDocument('paymentSubmissions/$docId', {
      'status': PaymentStatus.approved.code,
      'rejectionReason': null,
      'reviewedAt': now.toIso8601String(),
      'reviewedBy': adminLabel,
    });

    final userDoc = await FirebaseBridge.getDocument('users/$targetUid');
    final existingExpStr = userDoc?['premiumExpiresAt'] as String?;
    final existingExp = existingExpStr != null ? DateTime.tryParse(existingExpStr) : null;
    final base = (existingExp != null && existingExp.isAfter(now)) ? existingExp : now;
    final nextExp = base.add(Duration(days: plan.durationDays));

    await FirebaseBridge.updateDocument('users/$targetUid', {
      'subscriptionTier': SubscriptionTier.premium.code,
      'premiumExpiresAt': nextExp.toIso8601String(),
      'rejectionReason': null,
      'updatedAt': now.toIso8601String(),
    });

    final logId = now.millisecondsSinceEpoch;
    await FirebaseBridge.setDocument('verificationLogs/log_$logId', {
      'id': logId,
      'submissionId': docId,
      'uid': targetUid,
      'userName': sub.userName,
      'action': PaymentStatus.approved.code,
      'adminUid': adminUid,
      'adminLabel': adminLabel,
      'reason': 'Aktivasi ${sub.planLabel} (${sub.paymentMethod})',
      'createdAt': now.toIso8601String(),
    }, merge: false);
  }

  Future<void> adminRejectSubmission(
    PaymentSubmissionModel sub,
    String reason,
    String adminLabel,
  ) async {
    final adminUid = state.firebaseUser?.uid;
    final targetUid = sub.firebaseUid;
    if (adminUid == null || targetUid == null || !state.isFirebaseAdmin) return;

    final now = DateTime.now();
    final cleanReason = reason.trim().isEmpty
        ? 'Bukti pembayaran tidak jelas atau nominal tidak sesuai.'
        : reason.trim();
    final docId = sub.remoteDocId ?? 'sub_${sub.id}';

    await FirebaseBridge.updateDocument('paymentSubmissions/$docId', {
      'status': PaymentStatus.rejected.code,
      'rejectionReason': cleanReason,
      'reviewedAt': now.toIso8601String(),
      'reviewedBy': adminLabel,
    });

    await FirebaseBridge.updateDocument('users/$targetUid', {
      'subscriptionTier': SubscriptionTier.rejected.code,
      'rejectionReason': cleanReason,
      'updatedAt': now.toIso8601String(),
    });

    final logId = now.millisecondsSinceEpoch;
    await FirebaseBridge.setDocument('verificationLogs/log_$logId', {
      'id': logId,
      'submissionId': docId,
      'uid': targetUid,
      'userName': sub.userName,
      'action': PaymentStatus.rejected.code,
      'adminUid': adminUid,
      'adminLabel': adminLabel,
      'reason': cleanReason,
      'createdAt': now.toIso8601String(),
    }, merge: false);
  }

  Future<void> adminRegisterAdminUid({
    required String uid,
    required String email,
    required String label,
  }) async {
    if (!state.isFirebaseAdmin) return;
    await FirebaseBridge.setDocument('admins/$uid', {
      'uid': uid.trim(),
      'email': email.trim(),
      'label': label.trim(),
      'createdAt': DateTime.now().toIso8601String(),
    }, merge: false);
  }

  Future<void> _pushHybridVault(String uid, AppUser user) async {
    final db = AppDatabase.instance;

    final accList = db.accounts.where((a) => a.userId == user.id).toList();
    for (final a in accList) {
      await FirebaseBridge.setDocument('users/$uid/accounts/acc_${a.id}', {
        'id': a.id,
        'uid': uid,
        'name': a.name,
        'type': a.type,
        'openingBalance': a.openingBalance,
        'createdAt': a.createdAt.toIso8601String(),
      });
    }

    final catList = db.categories.where((c) => c.userId == user.id).toList();
    for (final c in catList) {
      await FirebaseBridge.setDocument('users/$uid/categories/cat_${c.id}', {
        'id': c.id,
        'uid': uid,
        'name': c.name,
        'type': c.type,
        'icon': c.icon,
        'colorIndex': c.colorIndex,
      });
    }

    final txList = db.transactions.where((t) => t.userId == user.id).toList();
    for (final t in txList) {
      await FirebaseBridge.setDocument('users/$uid/transactions/tx_${t.id}', {
        'id': t.id,
        'uid': uid,
        'accountId': t.accountId,
        'categoryId': t.categoryId,
        'type': t.type,
        'amount': t.amount,
        'transactionDate': t.transactionDate.toIso8601String(),
        if (t.description != null) 'description': t.description,
        'createdAt': t.createdAt.toIso8601String(),
      });
    }

    final budgetList = db.budgets.where((b) => b.userId == user.id).toList();
    for (final b in budgetList) {
      await FirebaseBridge.setDocument('users/$uid/budgets/b_${b.id}', {
        'id': b.id,
        'uid': uid,
        'categoryId': b.categoryId,
        'monthKey': b.monthKey,
        'amount': b.amount,
      });
    }

    final goalList = db.savingsGoals.where((g) => g.userId == user.id).toList();
    for (final g in goalList) {
      await FirebaseBridge.setDocument('users/$uid/savingsGoals/g_${g.id}', {
        'id': g.id,
        'uid': uid,
        'name': g.name,
        'targetAmount': g.targetAmount,
        'currentAmount': g.currentAmount,
        if (g.targetDate != null) 'targetDate': g.targetDate!.toIso8601String(),
        'createdAt': g.createdAt.toIso8601String(),
      });
    }
  }

  Future<void> pullHybridVault(AppUser user) async {
    final uid = user.firebaseUid;
    if (uid == null || uid.isEmpty) return;
    final db = AppDatabase.instance;

    final remoteAccs = await FirebaseBridge.queryCollection('users/$uid/accounts');
    final remoteCats = await FirebaseBridge.queryCollection('users/$uid/categories');
    final remoteTxs = await FirebaseBridge.queryCollection('users/$uid/transactions');
    final remoteBudgets = await FirebaseBridge.queryCollection('users/$uid/budgets');
    final remoteGoals = await FirebaseBridge.queryCollection('users/$uid/savingsGoals');

    if (remoteAccs.isEmpty && remoteTxs.isEmpty && remoteBudgets.isEmpty && remoteGoals.isEmpty) {
      // First time upgrading on this device -> push local records up to Firestore
      await _pushHybridVault(uid, user);
      return;
    }

    _suppressAutoPush = true;
    try {
      if (remoteAccs.isNotEmpty) {
        db.accounts.removeWhere((a) => a.userId == user.id);
        for (final r in remoteAccs) {
          db.accounts.add(AccountModel.fromJson({...r, 'userId': user.id}));
        }
      }
      if (remoteCats.isNotEmpty) {
        db.categories.removeWhere((c) => c.userId == user.id);
        for (final r in remoteCats) {
          db.categories.add(CategoryModel.fromJson({...r, 'userId': user.id}));
        }
      }
      if (remoteTxs.isNotEmpty) {
        db.transactions.removeWhere((t) => t.userId == user.id);
        for (final r in remoteTxs) {
          db.transactions.add(TransactionModel.fromJson({...r, 'userId': user.id}));
        }
      }
      if (remoteBudgets.isNotEmpty) {
        db.budgets.removeWhere((b) => b.userId == user.id);
        for (final r in remoteBudgets) {
          db.budgets.add(BudgetModel.fromJson({...r, 'userId': user.id}));
        }
      }
      if (remoteGoals.isNotEmpty) {
        db.savingsGoals.removeWhere((g) => g.userId == user.id);
        for (final r in remoteGoals) {
          db.savingsGoals.add(SavingsGoalModel.fromJson({...r, 'userId': user.id}));
        }
      }
      db.persist(triggerCloudSync: false);
    } finally {
      _suppressAutoPush = false;
    }
  }

  Future<void> signOut() async {
    final uid = _activeUid;
    _debounceTimer?.cancel();
    if (uid != null) {
      FirebaseBridge.unsubscribe('user_$uid');
      FirebaseBridge.unsubscribe('user_submissions_$uid');
    }
    FirebaseBridge.unsubscribe('admin_submissions');
    FirebaseBridge.unsubscribe('admin_logs');
    FirebaseBridge.unsubscribe('admin_users');
    _activeUid = null;
    _lastKnownTier = null;
    _lastPendingCount = -1;
    AppDatabase.instance.onPersistCallback = null;
    state = state.copyWith(
      clearFirebaseUser: true,
      isFirebaseAdmin: false,
      remoteSubmissions: const [],
      remoteLogs: const [],
      remoteUsers: const [],
      clearError: true,
    );
  }
}
