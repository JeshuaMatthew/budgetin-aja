import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/utils/format.dart';
import '../services/firebase/firebase_sync_service.dart';
import 'app_database.dart';
import 'auth_repository.dart';
import 'budget_repository.dart';
import 'finance_repository.dart';
import 'profile_repository.dart';
import 'subscription_repository.dart';

final _dbRevisionProvider = ChangeNotifierProvider<ValueNotifier<int>>((ref) {
  final notifier = ValueNotifier<int>(0);
  void onChanged() => notifier.value++;
  AppDatabase.instance.addListener(onChanged);
  ref.onDispose(() => AppDatabase.instance.removeListener(onChanged));
  return notifier;
});

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  return AppDatabase.instance;
});

final authRepoProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(ref.watch(appDatabaseProvider));
});

final profileRepoProvider = Provider<ProfileRepository>((ref) {
  return ProfileRepository(ref.watch(appDatabaseProvider));
});

final financeRepoProvider = Provider<FinanceRepository>((ref) {
  return FinanceRepository(ref.watch(appDatabaseProvider));
});

final budgetRepoProvider = Provider<BudgetRepository>((ref) {
  return BudgetRepository(ref.watch(appDatabaseProvider));
});

final subscriptionRepoProvider = Provider<SubscriptionRepository>((ref) {
  return SubscriptionRepository(ref.watch(appDatabaseProvider));
});

final firebaseSyncProvider = StateNotifierProvider<FirebaseSyncService, CloudSyncState>((ref) {
  return FirebaseSyncService(ref);
});

final currentUserIdProvider = StateProvider<int?>((ref) => null);

final currentUserProvider = Provider<AppUser?>((ref) {
  ref.watch(_dbRevisionProvider);
  final db = ref.watch(appDatabaseProvider);
  final userId = ref.watch(currentUserIdProvider);
  if (userId == null) return null;
  for (final u in db.users) {
    if (u.id == userId) return u;
  }
  return null;
});

final accountsProvider = Provider<List<AccountModel>>((ref) {
  ref.watch(_dbRevisionProvider);
  final db = ref.watch(appDatabaseProvider);
  final userId = ref.watch(currentUserIdProvider);
  if (userId == null) return const [];
  return db.accounts.where((a) => a.userId == userId).toList()
    ..sort((a, b) => a.id.compareTo(b.id));
});

final accountsWithBalanceProvider = Provider<List<AccountWithBalance>>((ref) {
  ref.watch(_dbRevisionProvider);
  final repo = ref.watch(financeRepoProvider);
  final userId = ref.watch(currentUserIdProvider);
  if (userId == null) return const [];
  return repo.getAccountsWithBalance(userId);
});

final categoriesProvider = Provider<List<CategoryModel>>((ref) {
  ref.watch(_dbRevisionProvider);
  final db = ref.watch(appDatabaseProvider);
  final userId = ref.watch(currentUserIdProvider);
  if (userId == null) return const [];
  return db.categories.where((c) => c.userId == userId).toList()
    ..sort((a, b) => a.id.compareTo(b.id));
});

final expenseCategoriesProvider = Provider<List<CategoryModel>>((ref) {
  return ref.watch(categoriesProvider).where((c) => c.type == CategoryType.expense).toList();
});

final monthBudgetsProvider = Provider<List<BudgetModel>>((ref) {
  ref.watch(_dbRevisionProvider);
  final db = ref.watch(appDatabaseProvider);
  final userId = ref.watch(currentUserIdProvider);
  if (userId == null) return const [];
  final mk = Month.key(DateTime.now());
  return db.budgets
      .where((b) => b.userId == userId && b.monthKey == mk)
      .toList()
    ..sort((a, b) => a.categoryId.compareTo(b.categoryId));
});

final goalsProvider = Provider<List<SavingsGoalModel>>((ref) {
  ref.watch(_dbRevisionProvider);
  final db = ref.watch(appDatabaseProvider);
  final userId = ref.watch(currentUserIdProvider);
  if (userId == null) return const [];
  return db.savingsGoals.where((g) => g.userId == userId).toList()
    ..sort((a, b) => a.id.compareTo(b.id));
});

final transactionsProvider = Provider<List<TransactionModel>>((ref) {
  ref.watch(_dbRevisionProvider);
  final db = ref.watch(appDatabaseProvider);
  final userId = ref.watch(currentUserIdProvider);
  if (userId == null) return const [];
  return db.transactions.where((t) => t.userId == userId).toList()
    ..sort((a, b) {
      final dt = b.transactionDate.compareTo(a.transactionDate);
      return dt != 0 ? dt : b.id.compareTo(a.id);
    });
});

final allSubmissionsProvider = Provider<List<PaymentSubmissionModel>>((ref) {
  final cloud = ref.watch(firebaseSyncProvider);
  if (cloud.isSignedIn) {
    return [...cloud.remoteSubmissions]
      ..sort((a, b) => b.submittedAt.compareTo(a.submittedAt));
  }
  ref.watch(_dbRevisionProvider);
  final db = ref.watch(appDatabaseProvider);
  return [...db.paymentSubmissions]
    ..sort((a, b) => b.submittedAt.compareTo(a.submittedAt));
});

final userSubmissionsProvider = Provider<List<PaymentSubmissionModel>>((ref) {
  final cloud = ref.watch(firebaseSyncProvider);
  if (cloud.isSignedIn && cloud.firebaseUser != null) {
    final uid = cloud.firebaseUser!.uid;
    return ref
        .watch(allSubmissionsProvider)
        .where((s) => s.firebaseUid == uid)
        .toList();
  }
  final userId = ref.watch(currentUserIdProvider);
  if (userId == null) return const [];
  return ref.watch(allSubmissionsProvider).where((s) => s.userId == userId).toList();
});

final verificationLogsProvider = Provider<List<VerificationAuditLogModel>>((ref) {
  final cloud = ref.watch(firebaseSyncProvider);
  if (cloud.isSignedIn) {
    return [...cloud.remoteLogs]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }
  ref.watch(_dbRevisionProvider);
  final db = ref.watch(appDatabaseProvider);
  return [...db.verificationLogs]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
});

final kpiSummaryProvider = Provider<SubscriptionKpiSummary>((ref) {
  final cloud = ref.watch(firebaseSyncProvider);
  if (cloud.isSignedIn && cloud.isFirebaseAdmin) {
    final users = cloud.remoteUsers;
    final subs = cloud.remoteSubmissions;
    var freeUsers = 0;
    var trialUsers = 0;
    var trialEverUsedCount = 0;
    var premiumUsers = 0;
    for (final u in users) {
      if (u.trialUsed) trialEverUsedCount++;
      final tier = SubscriptionRepository.effectiveTier(u);
      if (tier == SubscriptionTier.premium) {
        premiumUsers++;
      } else if (tier == SubscriptionTier.trial) {
        trialUsers++;
      } else {
        freeUsers++;
      }
    }
    final pendingSubmissions =
        subs.where((s) => s.status == PaymentStatus.pending.code).length;
    final approvedSubmissions =
        subs.where((s) => s.status == PaymentStatus.approved.code).length;
    final rejectedSubmissions =
        subs.where((s) => s.status == PaymentStatus.rejected.code).length;
    final conversion =
        trialEverUsedCount == 0 ? 0.0 : (premiumUsers / trialEverUsedCount) * 100;

    return SubscriptionKpiSummary(
      totalUsers: users.length,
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
  ref.watch(_dbRevisionProvider);
  return ref.watch(subscriptionRepoProvider).computeKpiSummary();
});
