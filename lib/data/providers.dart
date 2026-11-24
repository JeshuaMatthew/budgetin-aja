import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/utils/format.dart';
import 'app_database.dart';
import 'auth_repository.dart';
import 'budget_repository.dart';
import 'finance_repository.dart';
import 'profile_repository.dart';
import 'subscription_repository.dart';

class CurrentUserNotifier extends StateNotifier<int?> {
  CurrentUserNotifier() : super(null);

  void setId(int? id) {
    state = id;
  }
}

final StateNotifierProvider<CurrentUserNotifier, int?> currentUserProvider =
    StateNotifierProvider<CurrentUserNotifier, int?>(
  (Ref ref) => CurrentUserNotifier(),
);

final Provider<AppDatabase> appDatabaseProvider = Provider<AppDatabase>(
  (Ref ref) => AppDatabase(),
);

final Provider<AuthRepository> authRepositoryProvider = Provider<AuthRepository>(
  (Ref ref) => AuthRepository(ref.watch(appDatabaseProvider)),
);

final Provider<ProfileRepository> profileRepositoryProvider =
    Provider<ProfileRepository>(
  (Ref ref) => ProfileRepository(ref.watch(appDatabaseProvider)),
);

final Provider<FinanceRepository> financeRepositoryProvider =
    Provider<FinanceRepository>(
  (Ref ref) => FinanceRepository(ref.watch(appDatabaseProvider)),
);

final Provider<BudgetRepository> budgetRepositoryProvider =
    Provider<BudgetRepository>(
  (Ref ref) => BudgetRepository(ref.watch(appDatabaseProvider)),
);

final Provider<SubscriptionRepository> subscriptionRepositoryProvider =
    Provider<SubscriptionRepository>(
  (Ref ref) => SubscriptionRepository(ref.watch(appDatabaseProvider)),
);

final StreamProvider<User?> currentUserObjectProvider = StreamProvider<User?>((
  Ref ref,
) {
  final int? userId = ref.watch(currentUserProvider);
  if (userId == null) return Stream<User?>.value(null);
  return ref.watch(profileRepositoryProvider).watchUser(userId);
});

final StreamProvider<List<Account>> accountsProvider =
    StreamProvider<List<Account>>((Ref ref) {
  final int? userId = ref.watch(currentUserProvider);
  if (userId == null) return Stream<List<Account>>.value(const <Account>[]);
  return ref.watch(financeRepositoryProvider).watchAccounts(userId);
});

final StreamProvider<List<AccountWithBalance>> accountsWithBalanceProvider =
    StreamProvider<List<AccountWithBalance>>((Ref ref) {
  final int? userId = ref.watch(currentUserProvider);
  if (userId == null) {
    return Stream<List<AccountWithBalance>>.value(
      const <AccountWithBalance>[],
    );
  }
  return ref.watch(financeRepositoryProvider).watchAccountsWithBalance(userId);
});

final StreamProvider<int> totalBalanceProvider = StreamProvider<int>((Ref ref) {
  final int? userId = ref.watch(currentUserProvider);
  if (userId == null) return Stream<int>.value(0);
  return ref.watch(financeRepositoryProvider).watchTotalBalance(userId);
});

final StreamProvider<List<Category>> categoriesProvider =
    StreamProvider<List<Category>>((Ref ref) {
  final int? userId = ref.watch(currentUserProvider);
  if (userId == null) return Stream<List<Category>>.value(const <Category>[]);
  return ref.watch(financeRepositoryProvider).watchCategories(userId);
});

final Provider<List<Category>> expenseCategoriesProvider =
    Provider<List<Category>>((Ref ref) {
  final List<Category> all =
      ref.watch(categoriesProvider).valueOrNull ?? const <Category>[];
  return all
      .where((Category c) => c.type == CategoryType.expense.value)
      .toList();
});

final StreamProvider<List<Budget>> monthBudgetsProvider =
    StreamProvider<List<Budget>>((Ref ref) {
  final int? userId = ref.watch(currentUserProvider);
  if (userId == null) return Stream<List<Budget>>.value(const <Budget>[]);
  final int monthKey = Month.key(DateTime.now());
  return ref
      .watch(budgetRepositoryProvider)
      .watchMonthBudgets(userId, monthKey);
});

final StreamProvider<List<SavingsGoal>> goalsProvider =
    StreamProvider<List<SavingsGoal>>((Ref ref) {
  final int? userId = ref.watch(currentUserProvider);
  if (userId == null) {
    return Stream<List<SavingsGoal>>.value(const <SavingsGoal>[]);
  }
  return ref.watch(financeRepositoryProvider).watchGoals(userId);
});

final StreamProvider<List<PaymentSubmission>> allPaymentSubmissionsProvider =
    StreamProvider<List<PaymentSubmission>>((Ref ref) {
  return ref.watch(subscriptionRepositoryProvider).watchAllSubmissions();
});

final StreamProvider<List<PaymentSubmission>> userPaymentSubmissionsProvider =
    StreamProvider<List<PaymentSubmission>>((Ref ref) {
  final int? userId = ref.watch(currentUserProvider);
  if (userId == null) {
    return Stream<List<PaymentSubmission>>.value(const <PaymentSubmission>[]);
  }
  return ref
      .watch(subscriptionRepositoryProvider)
      .watchUserSubmissions(userId);
});

final StreamProvider<List<VerificationAuditLog>> verificationLogsProvider =
    StreamProvider<List<VerificationAuditLog>>((Ref ref) {
  return ref.watch(subscriptionRepositoryProvider).watchVerificationLogs();
});

final StreamProvider<SubscriptionKpiSummary> subscriptionKpiProvider =
    StreamProvider<SubscriptionKpiSummary>((Ref ref) {
  return ref.watch(subscriptionRepositoryProvider).watchKpiSummary();
});
