import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/format.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/transaction_tiles.dart';
import '../../data/app_database.dart';
import '../../data/providers.dart';
import '../../state/dashboard_providers.dart';

Future<void> showVerificationSheet(
  BuildContext context, {
  required String sourceLabel,
  required TxType initialType,
  required int initialAmount,
  required String initialDescription,
  required DateTime initialDate,
  String? suggestedCategoryKeyword,
  String? suggestedAccountKeyword,
  String? helperNote,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (BuildContext ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
      child: _VerificationSheet(
        sourceLabel: sourceLabel,
        initialType: initialType,
        initialAmount: initialAmount,
        initialDescription: initialDescription,
        initialDate: initialDate,
        suggestedCategoryKeyword: suggestedCategoryKeyword,
        suggestedAccountKeyword: suggestedAccountKeyword,
        helperNote: helperNote,
      ),
    ),
  );
}

class _VerificationSheet extends ConsumerStatefulWidget {
  const _VerificationSheet({
    required this.sourceLabel,
    required this.initialType,
    required this.initialAmount,
    required this.initialDescription,
    required this.initialDate,
    this.suggestedCategoryKeyword,
    this.suggestedAccountKeyword,
    this.helperNote,
  });

  final String sourceLabel;
  final TxType initialType;
  final int initialAmount;
  final String initialDescription;
  final DateTime initialDate;
  final String? suggestedCategoryKeyword;
  final String? suggestedAccountKeyword;
  final String? helperNote;

  @override
  ConsumerState<_VerificationSheet> createState() => _VerificationSheetState();
}

class _VerificationSheetState extends ConsumerState<_VerificationSheet> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late TxType _type = widget.initialType;
  late final TextEditingController _amount = TextEditingController(
    text: '${widget.initialAmount}',
  );
  late final TextEditingController _description = TextEditingController(
    text: widget.initialDescription,
  );
  late DateTime _date = widget.initialDate;

  int? _accountId;
  int? _categoryId;
  bool _initializedDefaults = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    _description.dispose();
    super.dispose();
  }

  void _ensureSuggestedSelections(
    List<Account> accounts,
    List<Category> filteredCats,
  ) {
    if (_initializedDefaults) return;
    _initializedDefaults = true;

    if (accounts.isNotEmpty) {
      final String? accKw = widget.suggestedAccountKeyword?.toLowerCase();
      if (accKw != null && accKw.isNotEmpty) {
        for (final Account a in accounts) {
          if (a.name.toLowerCase().contains(accKw)) {
            _accountId = a.id;
            break;
          }
        }
      }
      _accountId ??= accounts.first.id;
    }

    if (filteredCats.isNotEmpty) {
      final String? catKw = widget.suggestedCategoryKeyword?.toLowerCase();
      if (catKw != null && catKw.isNotEmpty) {
        for (final Category c in filteredCats) {
          if (c.name.toLowerCase().contains(catKw)) {
            _categoryId = c.id;
            break;
          }
        }
      }
      _categoryId ??= filteredCats.first.id;
    }
  }

  Future<void> _save(
    List<Category> filteredCats,
    List<Account> accounts,
  ) async {
    setState(() => _error = null);
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final int? userId = ref.read(currentUserProvider);
    if (userId == null) return;

    final int? catId = _categoryId ??
        (filteredCats.isNotEmpty ? filteredCats.first.id : null);
    final int? accId =
        _accountId ?? (accounts.isNotEmpty ? accounts.first.id : null);
    if (catId == null || accId == null) {
      setState(() => _error = 'Pilih akun dan kategori terlebih dahulu.');
      return;
    }

    final int amount = Validators.parseInt(_amount.text) ?? 0;
    setState(() => _busy = true);
    try {
      await ref.read(financeRepositoryProvider).addTransaction(
            userId: userId,
            accountId: accId,
            categoryId: catId,
            type: _type,
            amount: amount,
            date: _date,
            description: _description.text,
          );
      ref.invalidate(dashboardProvider);
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.income,
          content: Text('Transaksi terverifikasi dan berhasil disimpan.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<Category> allCats =
        ref.watch(categoriesProvider).valueOrNull ?? const <Category>[];
    final List<Account> accounts =
        ref.watch(accountsProvider).valueOrNull ?? const <Account>[];
    final List<Category> filteredCats =
        allCats.where((Category c) => c.type == _type.value).toList();

    _ensureSuggestedSelections(accounts, filteredCats);

    final int? effectiveCatId =
        filteredCats.any((Category c) => c.id == _categoryId)
            ? _categoryId
            : (filteredCats.isNotEmpty ? filteredCats.first.id : null);
    final int? effectiveAccId = accounts.any((Account a) => a.id == _accountId)
        ? _accountId
        : (accounts.isNotEmpty ? accounts.first.id : null);

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.92,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Layar Verifikasi Transaksi',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  StatusBadge(
                    label: widget.sourceLabel,
                    color: AppColors.primary,
                    softColor: AppColors.primarySoft,
                  ),
                ],
              ),
              if (widget.helperNote != null) ...[
                const SizedBox(height: 10),
                AppCard(
                  color: AppColors.primarySoft,
                  borderColor: AppColors.primary.withValues(alpha: 0.25),
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.verified_user_outlined,
                        size: 18,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          widget.helperNote!,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),
              SegmentedChoice<TxType>(
                value: _type,
                options: const <(TxType, String)>[
                  (TxType.expense, 'Pengeluaran'),
                  (TxType.income, 'Pemasukan'),
                ],
                onChanged: (TxType next) => setState(() {
                  _type = next;
                  _categoryId = null;
                }),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _amount,
                keyboardType: TextInputType.number,
                inputFormatters: <TextInputFormatter>[
                  FilteringTextInputFormatter.digitsOnly,
                ],
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
                decoration: const InputDecoration(
                  labelText: 'Nominal (periksa sebelum simpan)',
                  prefixText: 'Rp ',
                ),
                validator: Validators.amount,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _description,
                decoration: const InputDecoration(
                  labelText: 'Deskripsi / Nama Merchant',
                  prefixIcon: Icon(Icons.notes_outlined),
                ),
              ),
              const SizedBox(height: 14),
              Text('Akun', style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final Account a in accounts)
                    ChoiceChip(
                      label: Text(a.name),
                      selected: effectiveAccId == a.id,
                      onSelected: (_) => setState(() => _accountId = a.id),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Text('Kategori', style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final Category c in filteredCats)
                    ChoiceChip(
                      avatar: CategoryAvatar(
                        icon: c.icon,
                        colorIndex: c.colorIndex,
                        size: 22,
                      ),
                      label: Text(c.name),
                      selected: effectiveCatId == c.id,
                      onSelected: (_) => setState(() => _categoryId = c.id),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: () async {
                  final DateTime? picked = await showDatePicker(
                    context: context,
                    initialDate: _date,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2040),
                    locale: const Locale('id'),
                  );
                  if (picked != null) setState(() => _date = picked);
                },
                icon: const Icon(Icons.calendar_today_outlined, size: 18),
                label: Text('Tanggal: ${Format.date(_date)}'),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  style: const TextStyle(color: AppColors.expense, fontSize: 13),
                ),
              ],
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _busy ? null : () => Navigator.of(context).pop(),
                      child: const Text('Batal'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: FilledButton.icon(
                      onPressed:
                          _busy ? null : () => _save(filteredCats, accounts),
                      icon: const Icon(Icons.check_rounded, size: 18),
                      label: Text(_busy ? 'Menyimpan...' : 'Simpan Transaksi'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
