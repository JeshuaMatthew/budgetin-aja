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

Future<void> showTransactionSheet(
  BuildContext context, {
  Transaction? edit,
  TxType initialType = TxType.expense,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (BuildContext context) => Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: _TransactionSheet(edit: edit, initialType: initialType),
    ),
  );
}

class _TransactionSheet extends ConsumerStatefulWidget {
  const _TransactionSheet({this.edit, this.initialType = TxType.expense});

  final Transaction? edit;
  final TxType initialType;

  @override
  ConsumerState<_TransactionSheet> createState() => _TransactionSheetState();
}

class _TransactionSheetState extends ConsumerState<_TransactionSheet> {
  final GlobalKey<FormState> _key = GlobalKey<FormState>();
  late TxType _type;
  late final TextEditingController _amount = TextEditingController(
    text: widget.edit == null ? '' : '${widget.edit!.amount}',
  );
  late final TextEditingController _note = TextEditingController(
    text: widget.edit?.description ?? '',
  );
  int? _categoryId;
  int? _accountId;
  DateTime _date = DateTime.now();
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _type = widget.edit == null
        ? widget.initialType
        : TxType.fromValue(widget.edit!.type);
    _categoryId = widget.edit?.categoryId;
    _accountId = widget.edit?.accountId;
    _date = widget.edit?.transactionDate ?? DateTime.now();
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save(
    List<Category> filteredCats,
    List<Account> accounts,
  ) async {
    setState(() => _error = null);
    if (!(_key.currentState?.validate() ?? false)) return;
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
    final repo = ref.read(financeRepositoryProvider);
    try {
      if (widget.edit != null) {
        await repo.updateTransaction(
          widget.edit!.id,
          accountId: accId,
          categoryId: catId,
          type: _type,
          amount: amount,
          date: _date,
          description: _note.text,
        );
      } else {
        await repo.addTransaction(
          userId: userId,
          accountId: accId,
          categoryId: catId,
          type: _type,
          amount: amount,
          date: _date,
          description: _note.text,
        );
      }
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.edit != null
                ? 'Transaksi diperbarui.'
                : 'Transaksi dicatat.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    if (widget.edit == null) return;
    await ref.read(financeRepositoryProvider).deleteTransaction(widget.edit!.id);
    if (!mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Transaksi dihapus.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<Category> allCats =
        ref.watch(categoriesProvider).valueOrNull ?? const <Category>[];
    final List<Account> accounts =
        ref.watch(accountsProvider).valueOrNull ?? const <Account>[];
    final List<Category> filteredCats =
        allCats.where((Category c) => c.type == _type.value).toList();

    final int? effectiveCatId =
        filteredCats.any((Category c) => c.id == _categoryId)
            ? _categoryId
            : (filteredCats.isNotEmpty ? filteredCats.first.id : null);
    final int? effectiveAccId = accounts.any((Account a) => a.id == _accountId)
        ? _accountId
        : (accounts.isNotEmpty ? accounts.first.id : null);

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.9,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Form(
          key: _key,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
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
                      widget.edit != null
                          ? 'Ubah transaksi'
                          : 'Catat transaksi',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  if (widget.edit != null)
                    IconButton(
                      onPressed: _delete,
                      icon: const Icon(
                        Icons.delete_outline,
                        color: AppColors.expense,
                      ),
                    ),
                ],
              ),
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
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
                decoration: const InputDecoration(
                  labelText: 'Nominal',
                  prefixText: 'Rp ',
                  hintText: '0',
                ),
                validator: Validators.amount,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _note,
                decoration: const InputDecoration(
                  labelText: 'Catatan (opsional)',
                  hintText: 'Makan siang, kopi, ongkos...',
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
              FilledButton(
                onPressed: _busy ? null : () => _save(filteredCats, accounts),
                child: Text(
                  _busy
                      ? 'Menyimpan...'
                      : widget.edit != null
                          ? 'Simpan perubahan'
                          : 'Simpan transaksi',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
