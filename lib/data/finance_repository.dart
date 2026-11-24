import 'app_database.dart';

class AccountWithBalance {
  const AccountWithBalance({
    required this.account,
    required this.balance,
  });

  final Account account;
  final int balance;

  bool get isNegative => balance < 0;
  bool get isDepleted => balance == 0;
  bool get isLowOrDepleted => balance <= 0;
}

class FinanceRepository {
  FinanceRepository(this._db);

  final AppDatabase _db;

  int _computeAccountBalance(Account acc) {
    int net = 0;
    for (final Transaction t in _db.transactions) {
      if (t.accountId == acc.id) {
        net += t.type == TxType.income.value ? t.amount : -t.amount;
      }
    }
    return acc.openingBalance + net;
  }

  Stream<List<Account>> watchAccounts(int userId) {
    return _db.watch(
      () => _db.accounts
          .where((Account a) => a.userId == userId)
          .toList()
        ..sort((Account a, Account b) => a.id.compareTo(b.id)),
    );
  }

  Stream<int> watchAccountBalance(int accountId) {
    return _db.watch(() {
      final Account? acc =
          _db.accounts.where((Account a) => a.id == accountId).firstOrNull;
      if (acc == null) return 0;
      return _computeAccountBalance(acc);
    });
  }

  Stream<List<AccountWithBalance>> watchAccountsWithBalance(int userId) {
    return _db.watch(() {
      final List<Account> accs = _db.accounts
          .where((Account a) => a.userId == userId)
          .toList()
        ..sort((Account a, Account b) => a.id.compareTo(b.id));
      return accs
          .map(
            (Account a) => AccountWithBalance(
              account: a,
              balance: _computeAccountBalance(a),
            ),
          )
          .toList();
    });
  }

  Stream<int> watchTotalBalance(int userId) {
    return _db.watch(() {
      int total = 0;
      for (final Account a in _db.accounts) {
        if (a.userId == userId) {
          total += _computeAccountBalance(a);
        }
      }
      return total;
    });
  }

  Stream<List<Category>> watchCategories(int userId) {
    return _db.watch(
      () => _db.categories
          .where((Category c) => c.userId == userId)
          .toList()
        ..sort((Category a, Category b) => a.id.compareTo(b.id)),
    );
  }

  Stream<List<Transaction>> watchTransactions(
    int userId, {
    TxType? type,
    int? categoryId,
    int? accountId,
    String? search,
    int? limit,
  }) {
    return _db.watch(() {
      final String q = (search ?? '').trim().toLowerCase();
      final Map<int, String> catNames = <int, String>{
        for (final Category c in _db.categories)
          if (c.userId == userId) c.id: c.name.toLowerCase(),
      };

      final List<Transaction> list = _db.transactions.where((Transaction t) {
        if (t.userId != userId) return false;
        if (type != null && t.type != type.value) return false;
        if (categoryId != null && t.categoryId != categoryId) return false;
        if (accountId != null && t.accountId != accountId) return false;
        if (q.isNotEmpty) {
          final String desc = (t.description ?? '').toLowerCase();
          final String cat = catNames[t.categoryId] ?? '';
          if (!desc.contains(q) && !cat.contains(q)) return false;
        }
        return true;
      }).toList()
        ..sort((Transaction a, Transaction b) {
          final int dt = b.transactionDate.compareTo(a.transactionDate);
          return dt != 0 ? dt : b.id.compareTo(a.id);
        });

      if (limit != null && list.length > limit) {
        return list.take(limit).toList();
      }
      return list;
    });
  }

  Stream<List<SavingsGoal>> watchGoals(int userId) {
    return _db.watch(
      () => _db.savingsGoals
          .where((SavingsGoal g) => g.userId == userId)
          .toList()
        ..sort((SavingsGoal a, SavingsGoal b) => a.id.compareTo(b.id)),
    );
  }

  Future<void> addTransaction({
    required int userId,
    required int accountId,
    required int categoryId,
    required TxType type,
    required int amount,
    required DateTime date,
    String? description,
  }) async {
    await _db.ensureInitialized();
    final String? cleanDesc =
        (description == null || description.trim().isEmpty)
            ? null
            : description.trim();
    _db.transactions.add(
      Transaction(
        id: _db.nextId('transactions'),
        userId: userId,
        accountId: accountId,
        categoryId: categoryId,
        type: type.value,
        amount: amount,
        transactionDate: date,
        description: cleanDesc,
        createdAt: DateTime.now(),
      ),
    );
    await _db.persist();
  }

  Future<void> updateTransaction(
    int id, {
    required int accountId,
    required int categoryId,
    required TxType type,
    required int amount,
    required DateTime date,
    String? description,
  }) async {
    await _db.ensureInitialized();
    final int idx = _db.transactions.indexWhere((Transaction t) => t.id == id);
    if (idx == -1) return;
    final String? cleanDesc =
        (description == null || description.trim().isEmpty)
            ? null
            : description.trim();
    _db.transactions[idx] = _db.transactions[idx].copyWith(
      accountId: accountId,
      categoryId: categoryId,
      type: type.value,
      amount: amount,
      transactionDate: date,
      description: cleanDesc,
    );
    await _db.persist();
  }

  Future<void> deleteTransaction(int id) async {
    await _db.ensureInitialized();
    _db.transactions.removeWhere((Transaction t) => t.id == id);
    await _db.persist();
  }

  Future<void> addAccount(
    int userId, {
    required String name,
    required AccountType type,
    required int openingBalance,
  }) async {
    await _db.ensureInitialized();
    _db.accounts.add(
      Account(
        id: _db.nextId('accounts'),
        userId: userId,
        name: name.trim(),
        type: type.value,
        openingBalance: openingBalance,
        createdAt: DateTime.now(),
      ),
    );
    await _db.persist();
  }

  Future<void> updateAccount(
    int id, {
    required String name,
    required AccountType type,
    required int openingBalance,
  }) async {
    await _db.ensureInitialized();
    final int idx = _db.accounts.indexWhere((Account a) => a.id == id);
    if (idx == -1) return;
    _db.accounts[idx] = _db.accounts[idx].copyWith(
      name: name.trim(),
      type: type.value,
      openingBalance: openingBalance,
    );
    await _db.persist();
  }

  Future<void> deleteAccount(int id) async {
    await _db.ensureInitialized();
    _db.accounts.removeWhere((Account a) => a.id == id);
    _db.transactions.removeWhere((Transaction t) => t.accountId == id);
    await _db.persist();
  }

  Future<void> addCategory(
    int userId, {
    required String name,
    required CategoryType type,
    String icon = 'category',
    int colorIndex = 6,
  }) async {
    await _db.ensureInitialized();
    _db.categories.add(
      Category(
        id: _db.nextId('categories'),
        userId: userId,
        name: name.trim(),
        type: type.value,
        icon: icon,
        colorIndex: colorIndex,
      ),
    );
    await _db.persist();
  }

  Future<void> addGoal(
    int userId, {
    required String name,
    required int targetAmount,
    int currentAmount = 0,
    DateTime? targetDate,
  }) async {
    await _db.ensureInitialized();
    _db.savingsGoals.add(
      SavingsGoal(
        id: _db.nextId('savingsGoals'),
        userId: userId,
        name: name.trim(),
        targetAmount: targetAmount,
        currentAmount: currentAmount,
        targetDate: targetDate,
        createdAt: DateTime.now(),
      ),
    );
    await _db.persist();
  }

  Future<void> updateGoal(
    int id, {
    required String name,
    required int targetAmount,
    required int currentAmount,
    DateTime? targetDate,
  }) async {
    await _db.ensureInitialized();
    final int idx = _db.savingsGoals.indexWhere((SavingsGoal g) => g.id == id);
    if (idx == -1) return;
    _db.savingsGoals[idx] = _db.savingsGoals[idx].copyWith(
      name: name.trim(),
      targetAmount: targetAmount,
      currentAmount: currentAmount,
      targetDate: targetDate,
      clearTargetDate: targetDate == null,
    );
    await _db.persist();
  }

  Future<void> deleteGoal(int id) async {
    await _db.ensureInitialized();
    _db.savingsGoals.removeWhere((SavingsGoal g) => g.id == id);
    await _db.persist();
  }
}
