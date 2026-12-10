import 'app_database.dart';

class AccountWithBalance {
  const AccountWithBalance({
    required this.account,
    required this.balance,
    required this.isNegative,
    required this.isDepleted,
    required this.isLowOrDepleted,
  });

  final AccountModel account;
  final int balance;
  final bool isNegative;
  final bool isDepleted;
  final bool isLowOrDepleted;
}

class FinanceRepository {
  FinanceRepository(this._db);

  final AppDatabase _db;

  int computeAccountBalance(AccountModel acc) {
    var net = 0;
    for (final t in _db.transactions) {
      if (t.accountId == acc.id && t.userId == acc.userId) {
        net += t.type == TxType.income ? t.amount : -t.amount;
      }
    }
    return acc.openingBalance + net;
  }

  List<AccountWithBalance> getAccountsWithBalance(int userId) {
    final list = _db.accounts.where((a) => a.userId == userId).toList()
      ..sort((a, b) => a.id.compareTo(b.id));
    return list.map((account) {
      final balance = computeAccountBalance(account);
      return AccountWithBalance(
        account: account,
        balance: balance,
        isNegative: balance < 0,
        isDepleted: balance == 0,
        isLowOrDepleted: balance <= 0,
      );
    }).toList();
  }

  void addTransaction({
    required int userId,
    required int accountId,
    required int categoryId,
    required String type,
    required int amount,
    required DateTime date,
    String? description,
    List<TransactionItem> items = const [],
  }) {
    final clean = description?.trim();
    final cleanItems = items
        .where((e) => e.name.trim().isNotEmpty && e.price > 0)
        .map((e) => TransactionItem(name: e.name.trim(), price: e.price))
        .toList();
    _db.transactions.add(
      TransactionModel(
        id: _db.nextId('transactions'),
        userId: userId,
        accountId: accountId,
        categoryId: categoryId,
        type: type,
        amount: amount,
        transactionDate: date,
        description: (clean != null && clean.isNotEmpty) ? clean : null,
        items: cleanItems,
        createdAt: DateTime.now(),
      ),
    );
    _db.persist();
  }

  void updateTransaction(
    int id, {
    required int accountId,
    required int categoryId,
    required String type,
    required int amount,
    required DateTime date,
    String? description,
    List<TransactionItem>? items,
  }) {
    final idx = _db.transactions.indexWhere((t) => t.id == id);
    if (idx == -1) return;
    final clean = description?.trim();
    final cleanItems = items
        ?.where((e) => e.name.trim().isNotEmpty && e.price > 0)
        .map((e) => TransactionItem(name: e.name.trim(), price: e.price))
        .toList();
    _db.transactions[idx] = _db.transactions[idx].copyWith(
      accountId: accountId,
      categoryId: categoryId,
      type: type,
      amount: amount,
      transactionDate: date,
      description: (clean != null && clean.isNotEmpty) ? clean : null,
      clearDescription: clean == null || clean.isEmpty,
      items: cleanItems,
    );
    _db.persist();
  }

  void deleteTransaction(int id) {
    _db.transactions.removeWhere((t) => t.id == id);
    _db.persist();
  }

  void addAccount(
    int userId, {
    required String name,
    required AccountType type,
    required int openingBalance,
  }) {
    _db.accounts.add(
      AccountModel(
        id: _db.nextId('accounts'),
        userId: userId,
        name: name.trim(),
        type: type.code,
        openingBalance: openingBalance,
        createdAt: DateTime.now(),
      ),
    );
    _db.persist();
  }

  void updateAccount(
    int id, {
    required String name,
    required AccountType type,
    required int openingBalance,
  }) {
    final idx = _db.accounts.indexWhere((a) => a.id == id);
    if (idx == -1) return;
    _db.accounts[idx] = _db.accounts[idx].copyWith(
      name: name.trim(),
      type: type.code,
      openingBalance: openingBalance,
    );
    _db.persist();
  }

  void deleteAccount(int id) {
    _db.accounts.removeWhere((a) => a.id == id);
    _db.transactions.removeWhere((t) => t.accountId == id);
    _db.persist();
  }

  bool accountHasTransactions(int userId, int accountId) {
    return _db.transactions.any((t) => t.userId == userId && t.accountId == accountId);
  }

  void addCategory(
    int userId, {
    required String name,
    required String type,
    String icon = 'category',
    int colorIndex = 6,
  }) {
    _db.categories.add(
      CategoryModel(
        id: _db.nextId('categories'),
        userId: userId,
        name: name.trim(),
        type: type,
        icon: icon,
        colorIndex: colorIndex,
      ),
    );
    _db.persist();
  }

  bool categoryHasUsage(int userId, int categoryId) {
    final usedInTx = _db.transactions.any(
      (t) => t.userId == userId && t.categoryId == categoryId,
    );
    if (usedInTx) return true;
    return _db.budgets.any(
      (b) => b.userId == userId && b.categoryId == categoryId,
    );
  }

  bool deleteCategory(int userId, int categoryId) {
    if (categoryHasUsage(userId, categoryId)) return false;
    final before = _db.categories.length;
    _db.categories.removeWhere((c) => c.userId == userId && c.id == categoryId);
    if (_db.categories.length != before) {
      _db.persist();
      return true;
    }
    return false;
  }

  void addGoal(
    int userId, {
    required String name,
    required int targetAmount,
    int currentAmount = 0,
    DateTime? targetDate,
  }) {
    _db.savingsGoals.add(
      SavingsGoalModel(
        id: _db.nextId('savingsGoals'),
        userId: userId,
        name: name.trim(),
        targetAmount: targetAmount,
        currentAmount: currentAmount,
        targetDate: targetDate,
        createdAt: DateTime.now(),
      ),
    );
    _db.persist();
  }

  void updateGoal(
    int id, {
    required String name,
    required int targetAmount,
    required int currentAmount,
    DateTime? targetDate,
  }) {
    final idx = _db.savingsGoals.indexWhere((g) => g.id == id);
    if (idx == -1) return;
    _db.savingsGoals[idx] = _db.savingsGoals[idx].copyWith(
      name: name.trim(),
      targetAmount: targetAmount,
      currentAmount: currentAmount,
      targetDate: targetDate,
      clearTargetDate: targetDate == null,
    );
    _db.persist();
  }

  void deleteGoal(int id) {
    _db.savingsGoals.removeWhere((g) => g.id == id);
    _db.persist();
  }
}
