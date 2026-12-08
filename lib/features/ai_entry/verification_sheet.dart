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

class VerificationDraft {
  const VerificationDraft({
    required this.sourceLabel,
    required this.initialType,
    required this.initialAmount,
    required this.initialDescription,
    required this.initialDate,
    this.initialItems = const [],
    this.suggestedCategoryKeyword,
    this.suggestedAccountKeyword,
    this.helperNote,
  });

  final String sourceLabel;
  final String initialType;
  final int initialAmount;
  final String initialDescription;
  final DateTime initialDate;
  final List<TransactionItem> initialItems;
  final String? suggestedCategoryKeyword;
  final String? suggestedAccountKeyword;
  final String? helperNote;
}

class VerificationSheet extends ConsumerStatefulWidget {
  const VerificationSheet({super.key, required this.draft});

  final VerificationDraft draft;

  static Future<void> show(BuildContext context, VerificationDraft draft) {
    return showExpressiveModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => VerificationSheet(draft: draft),
    );
  }

  @override
  ConsumerState<VerificationSheet> createState() => _VerificationSheetState();
}

class _VerificationSheetState extends ConsumerState<VerificationSheet> {
  late String _type;
  late TextEditingController _amountCtrl;
  late TextEditingController _descCtrl;
  late List<TransactionItemRowControllers> _itemRows;
  late DateTime _date;
  int? _accountId;
  int? _categoryId;
  bool _initializedDefaults = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _type = widget.draft.initialType;
    _amountCtrl = TextEditingController(text: '${widget.draft.initialAmount}');
    _descCtrl = TextEditingController(text: widget.draft.initialDescription);
    _itemRows = widget.draft.initialItems
        .map((e) => TransactionItemRowControllers(name: e.name, price: e.price))
        .toList();
    _date = widget.draft.initialDate;
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _descCtrl.dispose();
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
    ref.read(financeRepoProvider).addTransaction(
          userId: userId,
          accountId: effectiveAccId,
          categoryId: effectiveCatId,
          type: _type,
          amount: amount,
          date: _date,
          description: _descCtrl.text,
          items: items,
        );
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Catatan sudah dicek dan tersimpan.')),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final accounts = ref.watch(accountsProvider);
    final categories = ref.watch(categoriesProvider);

    if (!_initializedDefaults) {
      _initializedDefaults = true;
      if (widget.draft.suggestedAccountKeyword != null) {
        final kw = widget.draft.suggestedAccountKeyword!.toLowerCase();
        for (final a in accounts) {
          if (a.name.toLowerCase().contains(kw)) {
            _accountId = a.id;
            break;
          }
        }
      }
      _accountId ??= accounts.isNotEmpty ? accounts.first.id : null;

      final initCats = categories.where((c) => c.type == widget.draft.initialType).toList();
      if (widget.draft.suggestedCategoryKeyword != null) {
        final kw = widget.draft.suggestedCategoryKeyword!.toLowerCase();
        for (final c in initCats) {
          if (c.name.toLowerCase().contains(kw)) {
            _categoryId = c.id;
            break;
          }
        }
      }
      _categoryId ??= initCats.isNotEmpty ? initCats.first.id : null;
    }

    final filteredCats = categories.where((c) => c.type == _type).toList();
    final effectiveAccId = accounts.any((a) => a.id == _accountId)
        ? _accountId
        : (accounts.isNotEmpty ? accounts.first.id : null);
    final effectiveCatId = filteredCats.any((c) => c.id == _categoryId)
        ? _categoryId
        : (filteredCats.isNotEmpty ? filteredCats.first.id : null);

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
                  const Expanded(
                    child: Text(
                      'Cek Sebelum Disimpan',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                  StatusBadge(
                    label: widget.draft.sourceLabel,
                    color: AppColors.primary,
                    softColor: AppColors.primarySoft,
                  ),
                ],
              ),
              if (widget.draft.helperNote != null) ...[
                const SizedBox(height: 12),
                AppCard(
                  padding: const EdgeInsets.all(14),
                  backgroundColor: AppColors.surfaceContainerLow,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.verified_user_rounded, size: 18, color: AppColors.primary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          widget.draft.helperNote!,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textPrimary,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),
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
              const SizedBox(height: 14),
              const Text(
                'Nominalnya sudah pas?',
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
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _descCtrl,
                decoration: const InputDecoration(
                  labelText: 'Nama tempat atau keterangan',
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
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Batal'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: FilledButton.icon(
                      onPressed: () => _save(effectiveAccId, effectiveCatId),
                      icon: const Icon(Icons.check_rounded, size: 18),
                      label: const Text('Simpan Catatan'),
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
