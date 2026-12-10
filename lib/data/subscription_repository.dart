import 'app_database.dart';

const int kFreeDailyAiQuota = 0;
const int kTrialDailyAiQuota = 5;
const int kPremiumDailyAiQuota = 50;
const int kTrialDays = 30;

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
    if (isPremiumActive(u, now)) return kPremiumDailyAiQuota;
    if (isTrialActive(u, now)) return kTrialDailyAiQuota;
    return kFreeDailyAiQuota;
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
      throw Exception('Uji coba gratis 1 bulan hanya dapat diaktifkan 1 kali per akun.');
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
}
