import 'app_database.dart';

class QuotaConsumeResult {
  const QuotaConsumeResult({
    required this.allowed,
    required this.usedToday,
    required this.limit,
    required this.isPremium,
  });

  final bool allowed;
  final int usedToday;
  final int limit;
  final bool isPremium;

  int get remaining => (limit - usedToday).clamp(0, limit);
}

class SubscriptionKpiSummary {
  const SubscriptionKpiSummary({
    required this.totalUsers,
    required this.freeUsers,
    required this.trialUsers,
    required this.trialEverUsedCount,
    required this.premiumUsers,
    required this.pendingSubmissions,
    required this.approvedSubmissions,
    required this.rejectedSubmissions,
    required this.trialToPremiumConversionPercent,
  });

  final int totalUsers;
  final int freeUsers;
  final int trialUsers;
  final int trialEverUsedCount;
  final int premiumUsers;
  final int pendingSubmissions;
  final int approvedSubmissions;
  final int rejectedSubmissions;
  final double trialToPremiumConversionPercent;
}

class SubscriptionRepository {
  SubscriptionRepository(this._db);

  final AppDatabase _db;

  static const int freeDailyAiQuota = 5;
  static const int premiumDailyAiQuota = 50;
  static const int trialDays = 7;

  static String dateKey(DateTime dt) {
    final String y = dt.year.toString().padLeft(4, '0');
    final String m = dt.month.toString().padLeft(2, '0');
    final String d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static bool isPremiumActive(User u, {DateTime? now}) {
    final DateTime ref = now ?? DateTime.now();
    return u.premiumExpiresAt != null && u.premiumExpiresAt!.isAfter(ref);
  }

  static bool isTrialActive(User u, {DateTime? now}) {
    final DateTime ref = now ?? DateTime.now();
    if (u.trialStartedAt == null) return false;
    final DateTime expiry = u.trialStartedAt!.add(const Duration(days: trialDays));
    return ref.isBefore(expiry);
  }

  static int trialDaysRemaining(User u, {DateTime? now}) {
    final DateTime ref = now ?? DateTime.now();
    if (u.trialStartedAt == null) return 0;
    final DateTime expiry = u.trialStartedAt!.add(const Duration(days: trialDays));
    if (!ref.isBefore(expiry)) return 0;
    final int hours = expiry.difference(ref).inHours;
    return (hours / 24).ceil().clamp(1, trialDays);
  }

  static SubscriptionTier effectiveTier(User u, {DateTime? now}) {
    final DateTime ref = now ?? DateTime.now();
    if (isPremiumActive(u, now: ref)) return SubscriptionTier.premium;
    final SubscriptionTier stored =
        SubscriptionTier.fromValue(u.subscriptionTier);
    if (stored == SubscriptionTier.pending) return SubscriptionTier.pending;
    if (stored == SubscriptionTier.rejected) return SubscriptionTier.rejected;
    if (isTrialActive(u, now: ref)) return SubscriptionTier.trial;
    return SubscriptionTier.free;
  }

  static bool hasPremiumAccess(User u, {DateTime? now}) {
    final DateTime ref = now ?? DateTime.now();
    return isPremiumActive(u, now: ref) || isTrialActive(u, now: ref);
  }

  static int dailyQuotaLimit(User u, {DateTime? now}) {
    return hasPremiumAccess(u, now: now)
        ? premiumDailyAiQuota
        : freeDailyAiQuota;
  }

  static int usedQuotaToday(User u, {DateTime? now}) {
    final DateTime ref = now ?? DateTime.now();
    if (u.aiQuotaDateKey != dateKey(ref)) return 0;
    return u.aiQuotaUsedToday;
  }

  static int remainingQuotaToday(User u, {DateTime? now}) {
    final int limit = dailyQuotaLimit(u, now: now);
    final int used = usedQuotaToday(u, now: now);
    return (limit - used).clamp(0, limit);
  }

  Future<void> acceptPrivacyConsent(int userId) async {
    await _db.ensureInitialized();
    final int idx = _db.users.indexWhere((User u) => u.id == userId);
    if (idx == -1) return;
    _db.users[idx] = _db.users[idx].copyWith(privacyConsentAccepted: true);
    await _db.persist();
  }

  Future<QuotaConsumeResult> consumeAiQuota(
    int userId, {
    DateTime? now,
  }) async {
    await _db.ensureInitialized();
    final DateTime ref = now ?? DateTime.now();
    final int idx = _db.users.indexWhere((User u) => u.id == userId);
    if (idx == -1) {
      throw StateError('User $userId not found');
    }
    final User user = _db.users[idx];
    final bool isPrem = hasPremiumAccess(user, now: ref);
    final int limit = dailyQuotaLimit(user, now: ref);
    final String key = dateKey(ref);
    final int currentUsed =
        user.aiQuotaDateKey == key ? user.aiQuotaUsedToday : 0;

    if (currentUsed >= limit) {
      return QuotaConsumeResult(
        allowed: false,
        usedToday: currentUsed,
        limit: limit,
        isPremium: isPrem,
      );
    }

    final int nextUsed = currentUsed + 1;
    _db.users[idx] = user.copyWith(
      aiQuotaUsedToday: nextUsed,
      aiQuotaDateKey: key,
    );
    await _db.persist();

    return QuotaConsumeResult(
      allowed: true,
      usedToday: nextUsed,
      limit: limit,
      isPremium: isPrem,
    );
  }

  Future<void> activateFreeTrial(int userId, {DateTime? now}) async {
    await _db.ensureInitialized();
    final DateTime ref = now ?? DateTime.now();
    final int idx = _db.users.indexWhere((User u) => u.id == userId);
    if (idx == -1) {
      throw StateError('User $userId not found');
    }
    final User user = _db.users[idx];
    if (user.trialUsed) {
      throw StateError(
        'Uji coba gratis 7 hari hanya dapat diaktifkan 1 kali per akun.',
      );
    }
    if (isPremiumActive(user, now: ref)) {
      throw StateError('Akun kamu sudah berstatus Premium aktif.');
    }

    _db.users[idx] = user.copyWith(
      trialUsed: true,
      trialStartedAt: ref,
      subscriptionTier: SubscriptionTier.trial.value,
      clearRejectionReason: true,
    );
    await _db.persist();
  }

  Future<PaymentSubmission> submitPaymentProof({
    required int userId,
    required SubscriptionPlan plan,
    required String paymentMethod,
    required String proofImageDataUrl,
    required String proofFileName,
    String? note,
    DateTime? now,
  }) async {
    await _db.ensureInitialized();
    final DateTime ref = now ?? DateTime.now();
    final int idx = _db.users.indexWhere((User u) => u.id == userId);
    if (idx == -1) {
      throw StateError('User $userId not found');
    }
    final User user = _db.users[idx];

    final PaymentSubmission submission = PaymentSubmission(
      id: _db.nextId('paymentSubmissions'),
      userId: user.id,
      userName: user.name,
      userEmail: user.email,
      planId: plan.id,
      planLabel: plan.label,
      amount: plan.price,
      paymentMethod: paymentMethod.trim(),
      proofImageDataUrl: proofImageDataUrl,
      proofFileName: proofFileName,
      note: (note == null || note.trim().isEmpty) ? null : note.trim(),
      status: PaymentStatus.pending.value,
      submittedAt: ref,
    );

    _db.paymentSubmissions.insert(0, submission);
    _db.users[idx] = user.copyWith(
      subscriptionTier: SubscriptionTier.pending.value,
      clearRejectionReason: true,
    );
    await _db.persist();
    return submission;
  }

  Future<void> approveSubmission(
    int submissionId, {
    String adminLabel = 'Admin Keuangan (Lokal)',
    DateTime? now,
  }) async {
    await _db.ensureInitialized();
    final DateTime ref = now ?? DateTime.now();
    final int sIdx = _db.paymentSubmissions
        .indexWhere((PaymentSubmission s) => s.id == submissionId);
    if (sIdx == -1) return;

    final PaymentSubmission sub = _db.paymentSubmissions[sIdx];
    final SubscriptionPlan plan = SubscriptionPlan.fromId(sub.planId);

    _db.paymentSubmissions[sIdx] = sub.copyWith(
      status: PaymentStatus.approved.value,
      clearRejectionReason: true,
      reviewedAt: ref,
      reviewedBy: adminLabel,
    );

    final int uIdx = _db.users.indexWhere((User u) => u.id == sub.userId);
    if (uIdx != -1) {
      final User user = _db.users[uIdx];
      final DateTime baseExpiry =
          (user.premiumExpiresAt != null && user.premiumExpiresAt!.isAfter(ref))
              ? user.premiumExpiresAt!
              : ref;
      _db.users[uIdx] = user.copyWith(
        subscriptionTier: SubscriptionTier.premium.value,
        premiumExpiresAt: baseExpiry.add(Duration(days: plan.durationDays)),
        clearRejectionReason: true,
      );
    }

    _db.verificationLogs.insert(
      0,
      VerificationAuditLog(
        id: _db.nextId('verificationLogs'),
        submissionId: sub.id,
        userId: sub.userId,
        userName: sub.userName,
        action: PaymentStatus.approved.value,
        adminLabel: adminLabel,
        reason: 'Aktivasi ${sub.planLabel} (${sub.paymentMethod})',
        createdAt: ref,
      ),
    );
    await _db.persist();
  }

  Future<void> rejectSubmission(
    int submissionId, {
    required String reason,
    String adminLabel = 'Admin Keuangan (Lokal)',
    DateTime? now,
  }) async {
    await _db.ensureInitialized();
    final DateTime ref = now ?? DateTime.now();
    final int sIdx = _db.paymentSubmissions
        .indexWhere((PaymentSubmission s) => s.id == submissionId);
    if (sIdx == -1) return;

    final PaymentSubmission sub = _db.paymentSubmissions[sIdx];
    final String cleanReason = reason.trim().isEmpty
        ? 'Bukti pembayaran tidak jelas atau nominal tidak sesuai.'
        : reason.trim();

    _db.paymentSubmissions[sIdx] = sub.copyWith(
      status: PaymentStatus.rejected.value,
      rejectionReason: cleanReason,
      reviewedAt: ref,
      reviewedBy: adminLabel,
    );

    final int uIdx = _db.users.indexWhere((User u) => u.id == sub.userId);
    if (uIdx != -1) {
      final User user = _db.users[uIdx];
      _db.users[uIdx] = user.copyWith(
        subscriptionTier: isPremiumActive(user, now: ref)
            ? SubscriptionTier.premium.value
            : SubscriptionTier.rejected.value,
        rejectionReason: cleanReason,
      );
    }

    _db.verificationLogs.insert(
      0,
      VerificationAuditLog(
        id: _db.nextId('verificationLogs'),
        submissionId: sub.id,
        userId: sub.userId,
        userName: sub.userName,
        action: PaymentStatus.rejected.value,
        adminLabel: adminLabel,
        reason: cleanReason,
        createdAt: ref,
      ),
    );
    await _db.persist();
  }

  Stream<List<PaymentSubmission>> watchAllSubmissions() {
    return _db.watch(
      () => List<PaymentSubmission>.from(_db.paymentSubmissions)
        ..sort((PaymentSubmission a, PaymentSubmission b) =>
            b.submittedAt.compareTo(a.submittedAt)),
    );
  }

  Stream<List<PaymentSubmission>> watchUserSubmissions(int userId) {
    return _db.watch(
      () => _db.paymentSubmissions
          .where((PaymentSubmission s) => s.userId == userId)
          .toList()
        ..sort((PaymentSubmission a, PaymentSubmission b) =>
            b.submittedAt.compareTo(a.submittedAt)),
    );
  }

  Stream<List<VerificationAuditLog>> watchVerificationLogs() {
    return _db.watch(
      () => List<VerificationAuditLog>.from(_db.verificationLogs)
        ..sort((VerificationAuditLog a, VerificationAuditLog b) =>
            b.createdAt.compareTo(a.createdAt)),
    );
  }

  SubscriptionKpiSummary computeKpiSummary({DateTime? now}) {
    final DateTime ref = now ?? DateTime.now();
    int freeUsers = 0;
    int trialUsers = 0;
    int trialEverUsed = 0;
    int premiumUsers = 0;

    for (final User u in _db.users) {
      if (u.trialUsed) trialEverUsed++;
      final SubscriptionTier tier = effectiveTier(u, now: ref);
      switch (tier) {
        case SubscriptionTier.premium:
          premiumUsers++;
        case SubscriptionTier.trial:
          trialUsers++;
        case SubscriptionTier.free:
        case SubscriptionTier.pending:
        case SubscriptionTier.rejected:
          freeUsers++;
      }
    }

    final int pendingCount = _db.paymentSubmissions
        .where((PaymentSubmission s) => s.status == PaymentStatus.pending.value)
        .length;
    final int approvedCount = _db.paymentSubmissions
        .where(
            (PaymentSubmission s) => s.status == PaymentStatus.approved.value)
        .length;
    final int rejectedCount = _db.paymentSubmissions
        .where(
            (PaymentSubmission s) => s.status == PaymentStatus.rejected.value)
        .length;

    final double conversion = trialEverUsed == 0
        ? 0
        : (premiumUsers / trialEverUsed) * 100.0;

    return SubscriptionKpiSummary(
      totalUsers: _db.users.length,
      freeUsers: freeUsers,
      trialUsers: trialUsers,
      trialEverUsedCount: trialEverUsed,
      premiumUsers: premiumUsers,
      pendingSubmissions: pendingCount,
      approvedSubmissions: approvedCount,
      rejectedSubmissions: rejectedCount,
      trialToPremiumConversionPercent: conversion,
    );
  }

  Stream<SubscriptionKpiSummary> watchKpiSummary() {
    return _db.watch(() => computeKpiSummary());
  }
}
