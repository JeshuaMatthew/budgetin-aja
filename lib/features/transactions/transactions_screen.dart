import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/expressive_shapes.dart';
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
  final _searchCtrl = TextEditingController();
  String _typeFilter = 'ALL';
  int? _accountFilter;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final transactions = ref.watch(transactionsProvider);
    final accounts = ref.watch(accountsProvider);
    final categories = ref.watch(categoriesProvider);

    final catMap = {for (final c in categories) c.id: c};
    final accMap = {for (final a in accounts) a.id: a.name};
    final q = _searchCtrl.text.trim().toLowerCase();

    final filtered = transactions.where((t) {
      if (_typeFilter != 'ALL' && t.type != _typeFilter) return false;
      if (_accountFilter != null && t.accountId != _accountFilter) return false;
      if (q.isNotEmpty) {
        final catName = (catMap[t.categoryId]?.name ?? '').toLowerCase();
        final desc = (t.description ?? '').toLowerCase();
        final accName = (accMap[t.accountId] ?? '').toLowerCase();
        if (!catName.includesOr(q) && !desc.contains(q) && !accName.contains(q)) {
          return false;
        }
      }
      return true;
    }).toList();

    final groups = <(String, List<TransactionModel>)>[];
    final byHeading = <String, List<TransactionModel>>{};
    for (final tx in filtered) {
      final heading = Format.dayHeading(tx.transactionDate);
      final existing = byHeading[heading];
      if (existing != null) {
        existing.add(tx);
      } else {
        final list = [tx];
        byHeading[heading] = list;
        groups.add((heading, list));
      }
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => TransactionSheet.show(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Catat', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          PageHeader(
            title: 'Transaksi',
            subtitle: '${transactions.length} catatan tersimpan',
            trailing: FilledButton.tonalIcon(
              onPressed: () => context.push('/transactions/accounts'),
              icon: const Icon(Icons.account_balance_wallet_rounded, size: 17),
              label: const Text('Dompet'),
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 42),
                padding: const EdgeInsets.symmetric(horizontal: 16),
              ),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _searchCtrl,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Cari kategori, catatan, atau dompet...',
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
              filled: true,
              fillColor: AppColors.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(999),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(999),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(999),
                borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
              ),
            ),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final item in const [
                  ('ALL', 'Semua'),
                  (TxType.expense, 'Pengeluaran'),
                  (TxType.income, 'Pemasukan'),
                ]) ...[
                  ChoiceChip(
                    label: Text(item.$2),
                    selected: _typeFilter == item.$1 && _accountFilter == null,
                    onSelected: (_) {
                      setState(() {
                        _typeFilter = item.$1;
                        if (item.$1 == 'ALL') _accountFilter = null;
                      });
                    },
                    shape: (_typeFilter == item.$1 && _accountFilter == null)
                        ? const StadiumBorder()
                        : RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    selectedColor: AppColors.primarySoft,
                    labelStyle: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: (_typeFilter == item.$1 && _accountFilter == null)
                          ? AppColors.onPrimaryContainer
                          : AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                for (final a in accounts) ...[
                  ChoiceChip(
                    label: Text(a.name),
                    selected: _accountFilter == a.id,
                    onSelected: (_) {
                      setState(() {
                        _accountFilter = _accountFilter == a.id ? null : a.id;
                      });
                    },
                    shape: _accountFilter == a.id
                        ? const StadiumBorder()
                        : RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    selectedColor: AppColors.tertiarySoft,
                    labelStyle: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: _accountFilter == a.id
                          ? AppColors.onTertiaryContainer
                          : AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (groups.isEmpty)
            EmptyState(
              icon: Icons.receipt_long_rounded,
              title: 'Belum ada catatan',
              message:
                  'Belum ada transaksi yang cocok sama filter ini. Yuk catat transaksi baru.',
              actionLabel: 'Catat sekarang',
              onAction: () => TransactionSheet.show(context),
            )
          else
            for (final g in groups) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 4, 6, 8),
                child: Text(
                  g.$1,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              Column(
                children: [
                  for (var i = 0; i < g.$2.length; i++) ...[
                    if (i > 0) const SizedBox(height: 4),
                    AppCard(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      borderRadius: expressiveGroupRadius(
                        i,
                        g.$2.length,
                        outer: 24,
                        inner: 8,
                      ),
                      child: TransactionTile(
                        transaction: g.$2[i],
                        category: catMap[g.$2[i].categoryId],
                        accountName: accMap[g.$2[i].accountId],
                        showDate: false,
                        onTap: () => TransactionSheet.show(
                          context,
                          editTransaction: g.$2[i],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 14),
            ],
        ],
      ),
    );
  }
}

extension on String {
  bool includesOr(String q) => contains(q);
}
