import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/expressive_motion.dart';
import '../../core/utils/format.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/transaction_tiles.dart';
import '../../data/app_database.dart';
import '../../data/providers.dart';

class TransactionSheet extends ConsumerStatefulWidget {
  const TransactionSheet({
    super.key,
    this.editTransaction,
    this.initialType = TxType.expense,
  });

  final TransactionModel? editTransaction;
  final String initialType;

  static Future<void> show(
    BuildContext context, {
    TransactionModel? editTransaction,
    String initialType = TxType.expense,
  }) {
    return showExpressiveModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => TransactionSheet(
        editTransaction: editTransaction,
        initialType: initialType,
      ),
    );
  }

  @override
  ConsumerState<TransactionSheet> createState() => _TransactionSheetState();
}

class _TransactionSheetState extends ConsumerState<TransactionSheet> {
  late String _type;
  late TextEditingController _amountCtrl;
  late TextEditingController _noteCtrl;
  late List<TransactionItemRowControllers> _itemRows;
  int? _categoryId;
  int? _accountId;
  late DateTime _date;
  String? _error;

  @override
  void initState() {
    super.initState();
    final edit = widget.editTransaction;
    if (edit != null) {
      _type = edit.type == TxType.income ? TxType.income : TxType.expense;
      _amountCtrl = TextEditingController(text: '${edit.amount}');
      _noteCtrl = TextEditingController(text: edit.description ?? '');
      _itemRows = edit.items
          .map((e) => TransactionItemRowControllers(name: e.name, price: e.price))
          .toList();
      _categoryId = edit.categoryId;
      _accountId = edit.accountId;
      _date = edit.transactionDate;
    } else {
      _type = widget.initialType;
      _amountCtrl = TextEditingController();
      _noteCtrl = TextEditingController();
      _itemRows = [];
      _date = DateTime.now();
    }
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    for (final r in _itemRows) {
      r.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      setState(() => _date = DateTime(picked.year, picked.month, picked.day, 12));
    }
  }

  void _save(int? effectiveAccId, int? effectiveCatId) {
    setState(() => _error = null);
    final err = Validators.amount(_amountCtrl.text);
    if (err != null) {
      setState(() => _error = err);
      return;
    }
    final userId = ref.read(currentUserIdProvider);
    if (userId == null || effectiveAccId == null || effectiveCatId == null) {
      setState(() => _error = 'Pilih dompet dan kategori dulu ya.');
      return;
    }
    final amount = Validators.parseAmountInt(_amountCtrl.text) ?? 0;
    final items = _itemRows.map((r) => r.toItem()).toList();
    final repo = ref.read(financeRepoProvider);

    if (widget.editTransaction != null) {
      repo.updateTransaction(
        widget.editTransaction!.id,
        accountId: effectiveAccId,
        categoryId: effectiveCatId,
        type: _type,
        amount: amount,
        date: _date,
        description: _noteCtrl.text,
        items: items,
      );
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Catatan diperbarui.')),
      );
    } else {
      repo.addTransaction(
        userId: userId,
        accountId: effectiveAccId,
        categoryId: effectiveCatId,
        type: _type,
        amount: amount,
        date: _date,
        description: _noteCtrl.text,
        items: items,
      );
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Catatan tersimpan.')),
      );
    }
    Navigator.of(context).pop();
  }

  void _delete() {
    final edit = widget.editTransaction;
    if (edit == null) return;
    ref.read(financeRepoProvider).deleteTransaction(edit.id);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Catatan dihapus.')),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final accounts = ref.watch(accountsProvider);
    final categories = ref.watch(categoriesProvider);
    final filteredCats = categories.where((c) => c.type == _type).toList();

    final effectiveCatId = filteredCats.any((c) => c.id == _categoryId)
        ? _categoryId
        : (filteredCats.isNotEmpty ? filteredCats.first.id : null);
    final effectiveAccId = accounts.any((a) => a.id == _accountId)
        ? _accountId
        : (accounts.isNotEmpty ? accounts.first.id : null);

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          14,
          20,
          20 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SheetHandle(),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.editTransaction != null ? 'Ubah Catatan' : 'Catat Transaksi',
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                  if (widget.editTransaction != null)
                    IconButton(
                      onPressed: _delete,
                      icon: const Icon(Icons.delete_outline_rounded, color: AppColors.expense),
                      tooltip: 'Hapus catatan',
                    ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, color: AppColors.textTertiary),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SegmentedChoice<String>(
                value: _type,
                options: const [
                  (TxType.expense, 'Pengeluaran'),
                  (TxType.income, 'Pemasukan'),
                ],
                onChanged: (next) {
                  setState(() {
                    _type = next;
                    _categoryId = null;
                  });
                },
              ),
              const SizedBox(height: 16),
              const Text(
                'Nominal',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _amountCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                  fontFeatures: AppTheme.tabularFigures,
                ),
                decoration: const InputDecoration(
                  prefixText: 'Rp ',
                  prefixStyle: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textTertiary,
                  ),
                  hintText: '0',
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _noteCtrl,
                decoration: const InputDecoration(
                  labelText: 'Catatan tambahan (opsional)',
                  hintText: 'Misal: makan siang, kopi, ongkos ojol...',
                  prefixIcon: Icon(Icons.notes_rounded, size: 18),
                ),
              ),
              const SizedBox(height: 14),
              TransactionItemsEditor(
                rows: _itemRows,
                onAddRow: () => setState(() => _itemRows.add(TransactionItemRowControllers())),
                onRemoveRow: (i) => setState(() {
                  _itemRows[i].dispose();
                  _itemRows.removeAt(i);
                }),
                onChanged: () => setState(() {}),
                onApplyTotal: (total) => setState(() {
                  _amountCtrl.text = '$total';
                }),
              ),
              const SizedBox(height: 16),
              const Text(
                'Pakai dompet mana?',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: accounts.map((a) {
                  final selected = effectiveAccId == a.id;
                  return ChoiceChip(
                    label: Text(a.name),
                    selected: selected,
                    onSelected: (_) => setState(() => _accountId = a.id),
                    selectedColor: AppColors.primarySoft,
                    labelStyle: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: selected ? AppColors.primary : AppColors.textSecondary,
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              const Text(
                'Pilih kategori',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: filteredCats.map((c) {
                  final selected = effectiveCatId == c.id;
                  return ChoiceChip(
                    avatar: CategoryAvatar(icon: c.icon, colorIndex: c.colorIndex, size: 22),
                    label: Text(c.name),
                    selected: selected,
                    onSelected: (_) => setState(() => _categoryId = c.id),
                    selectedColor: AppColors.primarySoft,
                    labelStyle: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: selected ? AppColors.primary : AppColors.textSecondary,
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton.tonalIcon(
                  onPressed: _pickDate,
                  icon: const Icon(Icons.calendar_today_rounded, size: 16),
                  label: Text('Tanggal: ${Format.date(_date)}'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                  ),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.expense,
                  ),
                ),
              ],
              const SizedBox(height: 18),
              FilledButton(
                onPressed: () => _save(effectiveAccId, effectiveCatId),
                child: Text(
                  widget.editTransaction != null ? 'Simpan Perubahan' : 'Simpan Catatan',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
