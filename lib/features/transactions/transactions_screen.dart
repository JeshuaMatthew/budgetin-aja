import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/transaction_tiles.dart';
import '../../data/app_database.dart';
import '../../data/providers.dart';
import 'transaction_sheet.dart';

class TransactionsScreen extends ConsumerStatefulWidget {
  const TransactionsScreen({super.key});

  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends ConsumerState<TransactionsScreen> {
  TxType? _typeFilter;
  int? _accountFilter;
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final int? userId = ref.watch(currentUserProvider);
    final List<Category> categories =
        ref.watch(categoriesProvider).valueOrNull ?? const <Category>[];
    final List<Account> accounts =
        ref.watch(accountsProvider).valueOrNull ?? const <Account>[];

    final Map<int, Category> catById = <int, Category>{
      for (final Category c in categories) c.id: c,
    };
    final Map<int, String> accNames = <int, String>{
      for (final Account a in accounts) a.id: a.name,
    };

    final Stream<List<Transaction>> txStream = userId == null
        ? Stream<List<Transaction>>.value(const <Transaction>[])
        : ref.watch(financeRepositoryProvider).watchTransactions(
              userId,
              type: _typeFilter,
              accountId: _accountFilter,
              search: _search,
            );

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showTransactionSheet(context),
        icon: const Icon(Icons.add),
        label: const Text('Catat'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
              child: Column(
                children: [
                  PageHeader(
                    title: 'Transaksi',
                    subtitle: 'Riwayat pemasukan dan pengeluaranmu',
                    trailing: TextButton.icon(
                      onPressed: () => context.go('/transactions/accounts'),
                      icon: const Icon(
                        Icons.account_balance_wallet_outlined,
                        size: 18,
                      ),
                      label: const Text('Akun'),
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    onChanged: (String v) => setState(() => _search = v),
                    decoration: const InputDecoration(
                      hintText: 'Cari catatan atau kategori...',
                      prefixIcon: Icon(Icons.search),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        FilterChip(
                          label: const Text('Semua'),
                          selected: _typeFilter == null,
                          onSelected: (_) => setState(() => _typeFilter = null),
                        ),
                        const SizedBox(width: 8),
                        FilterChip(
                          label: const Text('Pengeluaran'),
                          selected: _typeFilter == TxType.expense,
                          onSelected: (_) => setState(
                            () => _typeFilter = _typeFilter == TxType.expense
                                ? null
                                : TxType.expense,
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilterChip(
                          label: const Text('Pemasukan'),
                          selected: _typeFilter == TxType.income,
                          onSelected: (_) => setState(
                            () => _typeFilter = _typeFilter == TxType.income
                                ? null
                                : TxType.income,
                          ),
                        ),
                        const SizedBox(width: 8),
                        for (final Account a in accounts) ...[
                          FilterChip(
                            label: Text(a.name),
                            selected: _accountFilter == a.id,
                            onSelected: (_) => setState(
                              () => _accountFilter =
                                  _accountFilter == a.id ? null : a.id,
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: StreamBuilder<List<Transaction>>(
                stream: txStream,
                builder: (
                  BuildContext context,
                  AsyncSnapshot<List<Transaction>> snap,
                ) {
                  final List<Transaction> items =
                      snap.data ?? const <Transaction>[];
                  if (items.isEmpty) {
                    return ListView(
                      padding: const EdgeInsets.all(18),
                      children: [
                        EmptyState(
                          title: 'Belum ada transaksi',
                          message:
                              'Tidak ada transaksi yang cocok atau kamu belum mencatat transaksi.',
                          actionLabel: 'Catat transaksi',
                          onAction: () => showTransactionSheet(context),
                        ),
                      ],
                    );
                  }

                  final Map<String, List<Transaction>> grouped =
                      <String, List<Transaction>>{};
                  for (final Transaction t in items) {
                    final String key = Format.dayHeading(t.transactionDate);
                    grouped.putIfAbsent(key, () => <Transaction>[]).add(t);
                  }

                  return ListView(
                    padding: const EdgeInsets.fromLTRB(18, 4, 18, 110),
                    children: [
                      for (final MapEntry<String, List<Transaction>> entry
                          in grouped.entries) ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
                          child: Text(
                            entry.key,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textTertiary,
                            ),
                          ),
                        ),
                        AppCard(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          child: Column(
                            children: [
                              for (final Transaction t in entry.value)
                                TransactionTile(
                                  transaction: t,
                                  category: catById[t.categoryId],
                                  accountName: accNames[t.accountId],
                                  showDate: false,
                                  onTap: () =>
                                      showTransactionSheet(context, edit: t),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
