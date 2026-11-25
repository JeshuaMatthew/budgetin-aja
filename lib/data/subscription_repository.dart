import 'app_database.dart';

const int kFreeDailyAiQuota = 5;
const int kPremiumDailyAiQuota = 50;
const int kTrialDays = 7;

class QuotaConsumeResult {
  const QuotaConsumeResult({
    required this.allowed,
    required this.usedToday,
    required this.limit,
    required this.isPremium,
    required this.remaining,
  });

  final bool allowed;
  final int usedToday;
  final int limit;
  final bool isPremium;
  final int remaining;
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

  static String dateKey(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static bool isPremiumActive(AppUser u, [DateTime? now]) {
    final exp = u.premiumExpiresAt;
    if (exp == null) return false;
    return exp.isAfter(now ?? DateTime.now());
  }

  static bool isTrialActive(AppUser u, [DateTime? now]) {
    final start = u.trialStartedAt;
    if (start == null) return false;
    final expiry = start.add(const Duration(days: kTrialDays));
    return (now ?? DateTime.now()).isBefore(expiry);
  }

  static int trialDaysRemaining(AppUser u, [DateTime? now]) {
    final start = u.trialStartedAt;
    if (start == null) return 0;
    final ref = now ?? DateTime.now();
    final expiry = start.add(const Duration(days: kTrialDays));
    if (!ref.isBefore(expiry)) return 0;
    final hours = expiry.difference(ref).inHours;
    return (hours / 24).ceil().clamp(1, kTrialDays);
  }

  static SubscriptionTier effectiveTier(AppUser u, [DateTime? now]) {
    if (isPremiumActive(u, now)) return SubscriptionTier.premium;
    if (u.subscriptionTier == SubscriptionTier.pending.code) return SubscriptionTier.pending;
    if (u.subscriptionTier == SubscriptionTier.rejected.code) return SubscriptionTier.rejected;
    if (isTrialActive(u, now)) return SubscriptionTier.trial;
    return SubscriptionTier.free;
  }

  static bool hasPremiumAccess(AppUser u, [DateTime? now]) {
    return isPremiumActive(u, now) || isTrialActive(u, now);
  }

  static int dailyQuotaLimit(AppUser u, [DateTime? now]) {
    return hasPremiumAccess(u, now) ? kPremiumDailyAiQuota : kFreeDailyAiQuota;
  }

  static int usedQuotaToday(AppUser u, [DateTime? now]) {
    if (u.aiQuotaDateKey != dateKey(now ?? DateTime.now())) return 0;
    return u.aiQuotaUsedToday;
  }

  static int remainingQuotaToday(AppUser u, [DateTime? now]) {
    final limit = dailyQuotaLimit(u, now);
    final used = usedQuotaToday(u, now);
    return (limit - used).clamp(0, limit);
  }

  void acceptPrivacyConsent(int userId) {
    final idx = _db.users.indexWhere((u) => u.id == userId);
    if (idx == -1) return;
    _db.users[idx] = _db.users[idx].copyWith(privacyConsentAccepted: true);
    _db.persist();
  }

  QuotaConsumeResult consumeAiQuota(int userId, [DateTime? now]) {
    final ref = now ?? DateTime.now();
    final idx = _db.users.indexWhere((u) => u.id == userId);
    if (idx == -1) throw Exception('User $userId tidak ditemukan');
    final user = _db.users[idx];
    final isPremium = hasPremiumAccess(user, ref);
    final limit = dailyQuotaLimit(user, ref);
    final key = dateKey(ref);
    final currentUsed = user.aiQuotaDateKey == key ? user.aiQuotaUsedToday : 0;

    if (currentUsed >= limit) {
      return QuotaConsumeResult(
        allowed: false,
        usedToday: currentUsed,
        limit: limit,
        isPremium: isPremium,
        remaining: 0,
      );
    }

    final nextUsed = currentUsed + 1;
    _db.users[idx] = user.copyWith(
      aiQuotaUsedToday: nextUsed,
      aiQuotaDateKey: key,
    );
    _db.persist();

    return QuotaConsumeResult(
      allowed: true,
      usedToday: nextUsed,
      limit: limit,
      isPremium: isPremium,
      remaining: (limit - nextUsed).clamp(0, limit),
    );
  }

  void activateFreeTrial(int userId, [DateTime? now]) {
    final ref = now ?? DateTime.now();
    final idx = _db.users.indexWhere((u) => u.id == userId);
    if (idx == -1) throw Exception('User $userId tidak ditemukan');
    final user = _db.users[idx];
    if (user.trialUsed) {
      throw Exception('Uji coba gratis 7 hari hanya dapat diaktifkan 1 kali per akun.');
    }
    if (isPremiumActive(user, ref)) {
      throw Exception('Akun kamu sudah berstatus Premium aktif.');
    }
    _db.users[idx] = user.copyWith(
      trialUsed: true,
      trialStartedAt: ref,
      subscriptionTier: SubscriptionTier.trial.code,
      clearRejectionReason: true,
    );
    _db.persist();
  }

  PaymentSubmissionModel submitPaymentProof({
    required int userId,
    required SubscriptionPlanInfo plan,
    required String paymentMethod,
    required String proofImageDataUrl,
    required String proofFileName,
    String? note,
    DateTime? now,
  }) {
    final ref = now ?? DateTime.now();
    final idx = _db.users.indexWhere((u) => u.id == userId);
    if (idx == -1) throw Exception('User $userId tidak ditemukan');
    final user = _db.users[idx];

    final cleanNote = note?.trim();
    final sub = PaymentSubmissionModel(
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
      note: (cleanNote != null && cleanNote.isNotEmpty) ? cleanNote : null,
      status: PaymentStatus.pending.code,
      submittedAt: ref,
    );

    _db.paymentSubmissions.insert(0, sub);
    _db.users[idx] = user.copyWith(
      subscriptionTier: SubscriptionTier.pending.code,
      clearRejectionReason: true,
    );
    _db.persist();
    return sub;
  }

  void approveSubmission(
    int submissionId, {
    String adminLabel = 'Admin Keuangan (Lokal)',
    DateTime? now,
  }) {
    final ref = now ?? DateTime.now();
    final sIdx = _db.paymentSubmissions.indexWhere((s) => s.id == submissionId);
    if (sIdx == -1) return;
    final sub = _db.paymentSubmissions[sIdx];
    final plan = SubscriptionPlanInfo.byId(sub.planId);

    _db.paymentSubmissions[sIdx] = sub.copyWith(
      status: PaymentStatus.approved.code,
      clearRejectionReason: true,
      reviewedAt: ref,
      reviewedBy: adminLabel,
    );

    final uIdx = _db.users.indexWhere((u) => u.id == sub.userId);
    if (uIdx != -1) {
      final user = _db.users[uIdx];
      final base = (user.premiumExpiresAt != null && user.premiumExpiresAt!.isAfter(ref))
          ? user.premiumExpiresAt!
          : ref;
      _db.users[uIdx] = user.copyWith(
        subscriptionTier: SubscriptionTier.premium.code,
        premiumExpiresAt: base.add(Duration(days: plan.durationDays)),
        clearRejectionReason: true,
      );
    }

    _db.verificationLogs.insert(
      0,
      VerificationAuditLogModel(
        id: _db.nextId('verificationLogs'),
        submissionId: sub.id,
        userId: sub.userId,
        userName: sub.userName,
        action: PaymentStatus.approved.code,
        adminLabel: adminLabel,
        reason: 'Aktivasi ${sub.planLabel} (${sub.paymentMethod})',
        createdAt: ref,
      ),
    );
    _db.persist();
  }

  void rejectSubmission(
    int submissionId,
    String reason, {
    String adminLabel = 'Admin Keuangan (Lokal)',
    DateTime? now,
  }) {
    final ref = now ?? DateTime.now();
    final sIdx = _db.paymentSubmissions.indexWhere((s) => s.id == submissionId);
    if (sIdx == -1) return;
    final sub = _db.paymentSubmissions[sIdx];
    final cleanReason = reason.trim().isEmpty
        ? 'Bukti pembayaran tidak jelas atau nominal tidak sesuai.'
        : reason.trim();

    _db.paymentSubmissions[sIdx] = sub.copyWith(
      status: PaymentStatus.rejected.code,
      rejectionReason: cleanReason,
      reviewedAt: ref,
      reviewedBy: adminLabel,
    );

    final uIdx = _db.users.indexWhere((u) => u.id == sub.userId);
    if (uIdx != -1) {
      final user = _db.users[uIdx];
      _db.users[uIdx] = user.copyWith(
        subscriptionTier: isPremiumActive(user, ref)
            ? SubscriptionTier.premium.code
            : SubscriptionTier.rejected.code,
        rejectionReason: cleanReason,
      );
    }

    _db.verificationLogs.insert(
      0,
      VerificationAuditLogModel(
        id: _db.nextId('verificationLogs'),
        submissionId: sub.id,
        userId: sub.userId,
        userName: sub.userName,
        action: PaymentStatus.rejected.code,
        adminLabel: adminLabel,
        reason: cleanReason,
        createdAt: ref,
      ),
    );
    _db.persist();
  }

  SubscriptionKpiSummary computeKpiSummary([DateTime? now]) {
    var freeUsers = 0;
    var trialUsers = 0;
    var trialEverUsedCount = 0;
    var premiumUsers = 0;

    for (final u in _db.users) {
      if (u.trialUsed) trialEverUsedCount++;
      final tier = effectiveTier(u, now);
      if (tier == SubscriptionTier.premium) {
        premiumUsers++;
      } else if (tier == SubscriptionTier.trial) {
        trialUsers++;
      } else {
        freeUsers++;
      }
    }

    final pendingSubmissions =
        _db.paymentSubmissions.where((s) => s.status == PaymentStatus.pending.code).length;
    final approvedSubmissions =
        _db.paymentSubmissions.where((s) => s.status == PaymentStatus.approved.code).length;
    final rejectedSubmissions =
        _db.paymentSubmissions.where((s) => s.status == PaymentStatus.rejected.code).length;

    final conversion = trialEverUsedCount == 0 ? 0.0 : (premiumUsers / trialEverUsedCount) * 100;

    return SubscriptionKpiSummary(
      totalUsers: _db.users.length,
      freeUsers: freeUsers,
      trialUsers: trialUsers,
      trialEverUsedCount: trialEverUsedCount,
      premiumUsers: premiumUsers,
      pendingSubmissions: pendingSubmissions,
      approvedSubmissions: approvedSubmissions,
      rejectedSubmissions: rejectedSubmissions,
      trialToPremiumConversionPercent: conversion,
    );
  }
}
