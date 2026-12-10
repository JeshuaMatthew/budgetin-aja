import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:budgetin_aja/data/app_database.dart';
import 'package:budgetin_aja/data/default_categories.dart';
import 'package:budgetin_aja/data/providers.dart';
import 'package:budgetin_aja/features/accounts/accounts_screen.dart';
import 'package:budgetin_aja/features/transactions/transactions_screen.dart';

void main() {
  testWidgets('Editing transaction wallet updates Dompet A and Dompet B balances',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final db = AppDatabase.instance;
    await db.ensureInitialized();
    db.users.clear();
    db.accounts.clear();
    db.categories.clear();
    db.transactions.clear();

    final user = AppUser(
      id: db.nextId('users'),
      name: 'Tester',
      email: 'tester@kampus.ac.id',
      passwordHash: hashPasswordSync('123456'),
      onboarded: true,
      monthlyIncome: 1000000,
      moneySources: const [],
      financialGoals: const [],
      dailyReminder: false,
      privacyConsentAccepted: true,
      subscriptionTier: SubscriptionTier.free.code,
      trialUsed: false,
      aiQuotaUsedToday: 0,
      createdAt: DateTime.now(),
    );
    db.users.add(user);

    final dompetA = AccountModel(
      id: db.nextId('accounts'),
      userId: user.id,
      name: 'Dompet A',
      type: AccountType.cash.code,
      openingBalance: 10000,
      createdAt: DateTime.now(),
    );
    final dompetB = AccountModel(
      id: db.nextId('accounts'),
      userId: user.id,
      name: 'Dompet B',
      type: AccountType.bank.code,
      openingBalance: 100000,
      createdAt: DateTime.now(),
    );
    db.accounts.addAll([dompetA, dompetB]);

    for (final spec in kDefaultCategories) {
      db.categories.add(
        CategoryModel(
          id: db.nextId('categories'),
          userId: user.id,
          name: spec.name,
          type: spec.type,
          icon: spec.icon,
          colorIndex: spec.colorIndex,
        ),
      );
    }
    final expenseCat = db.categories.firstWhere((c) => c.type == CategoryType.expense);

    final tx = TransactionModel(
      id: db.nextId('transactions'),
      userId: user.id,
      accountId: dompetA.id,
      categoryId: expenseCat.id,
      type: TxType.expense,
      amount: 50000,
      transactionDate: DateTime.now(),
      description: 'Makan',
      createdAt: DateTime.now(),
    );
    db.transactions.add(tx);

    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(currentUserIdProvider.notifier).state = user.id;

    // Initial check: Dompet A = 10000 - 50000 = -40000, Dompet B = 100000
    var balances = container.read(accountsWithBalanceProvider);
    expect(balances.firstWhere((a) => a.account.id == dompetA.id).balance, -40000);
    expect(balances.firstWhere((a) => a.account.id == dompetB.id).balance, 100000);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: Column(
            children: [
              Expanded(child: AccountsScreen()),
              Expanded(child: TransactionsScreen()),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Minus'), findsOneWidget);

    // Tap the transaction in TransactionsScreen to open TransactionSheet
    await tester.tap(find.text('Makan'));
    await tester.pumpAndSettle();

    // Select Dompet B in TransactionSheet
    final dompetBChip = find.widgetWithText(ChoiceChip, 'Dompet B').last;
    await tester.ensureVisible(dompetBChip);
    await tester.tap(dompetBChip);
    await tester.pumpAndSettle();

    // Save changes
    final saveBtn = find.text('Simpan Perubahan');
    await tester.ensureVisible(saveBtn);
    await tester.tap(saveBtn);
    await tester.pumpAndSettle();

    // Check balances in provider and UI
    balances = container.read(accountsWithBalanceProvider);
    expect(balances.firstWhere((a) => a.account.id == dompetA.id).balance, 10000);
    expect(balances.firstWhere((a) => a.account.id == dompetB.id).balance, 50000);
    expect(find.text('Minus'), findsNothing);
    expect(find.text('Rp10.000'), findsWidgets);
    expect(find.text('Rp50.000'), findsWidgets);
  });

  test('syncSequenceFloors prevents ID collisions after restoring higher IDs', () async {
    SharedPreferences.setMockInitialValues({});
    final db = AppDatabase.instance;
    await db.ensureInitialized();
    db.transactions.add(
      TransactionModel(
        id: 42,
        userId: 99,
        accountId: 10,
        categoryId: 1,
        type: TxType.expense,
        amount: 25000,
        transactionDate: DateTime.now(),
        createdAt: DateTime.now(),
      ),
    );
    db.syncSequenceFloors();
    expect(db.nextId('transactions'), greaterThan(42));
  });
}
