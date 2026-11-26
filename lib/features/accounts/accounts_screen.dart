import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/expressive_motion.dart';
import '../../core/utils/format.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/expressive_shapes.dart';
import '../../data/app_database.dart';
import '../../data/providers.dart';

class AccountsScreen extends ConsumerWidget {
  const AccountsScreen({super.key});

  IconData _iconForType(String type) {
    switch (AccountType.fromCode(type)) {
      case AccountType.bank:
        return Icons.account_balance_outlined;
      case AccountType.ewallet:
        return Icons.smartphone_outlined;
      case AccountType.cash:
      case AccountType.other:
        return Icons.account_balance_wallet_outlined;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accounts = ref.watch(accountsWithBalanceProvider);
    final totalBalance = accounts.fold<int>(0, (sum, a) => sum + a.balance);
    final lowAccounts = accounts.where((a) => a.isLowOrDepleted).toList();
    final anyNegative = lowAccounts.any((a) => a.isNegative);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Dompet & Rekening'),
        leading: IconButton(
          onPressed: () => context.pop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => AccountSheet.show(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Tambah dompet', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        children: [
          Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.primary, AppColors.tertiary],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(30),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x2E2855FF),
                  blurRadius: 24,
                  offset: Offset(0, 10),
                ),
              ],
            ),
            child: Stack(
              children: [
                Positioned(
                  right: -28,
                  top: -28,
                  child: ExpressiveScallopDecor(
                    size: 132,
                    lobes: 8,
                    depth: 0.11,
                    color: Colors.white.withAlpha(24),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Total saldo semua dompet',
                        style: TextStyle(
                          fontSize: 13.5,
                          color: Colors.white.withAlpha(220),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        Format.rupiah(totalBalance),
                        style: const TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: -0.9,
                          fontFeatures: AppTheme.tabularFigures,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (lowAccounts.isNotEmpty) ...[
            const SizedBox(height: 12),
            AppCard(
              backgroundColor: anyNegative ? AppColors.riskSoft : AppColors.warningSoft,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    color: anyNegative ? AppColors.risk : AppColors.warning,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          anyNegative ? 'Ada saldo yang minus' : 'Ada saldo yang kosong',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          lowAccounts
                              .map((a) => '${a.account.name} (${Format.rupiah(a.balance)})')
                              .join(' · '),
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textSecondary,
                            fontFeatures: AppTheme.tabularFigures,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          for (var i = 0; i < accounts.length; i++) ...[
            Builder(
              builder: (context) {
                final item = accounts[i];
                final badgeColor = item.isNegative ? AppColors.risk : AppColors.warning;
                final badgeSoft = item.isNegative ? AppColors.riskSoft : AppColors.warningSoft;
                return Padding(
                  padding: EdgeInsets.only(bottom: i == accounts.length - 1 ? 0 : 6),
                  child: AppCard(
                    borderRadius: expressiveGroupRadius(
                      i,
                      accounts.length,
                      outer: 28,
                      inner: 10,
                    ),
                    onTap: () => AccountSheet.show(context, editAccount: item.account),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 48,
                          height: 48,
                          child: Material(
                            color: AppColors.primarySoft,
                            shape: ContinuousRectangleBorder(
                              borderRadius: BorderRadius.circular(32),
                            ),
                            child: Icon(
                              _iconForType(item.account.type),
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      item.account.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ),
                                  if (item.isNegative || item.isDepleted) ...[
                                    const SizedBox(width: 8),
                                    StatusBadge(
                                      label: item.isNegative ? 'Minus' : 'Habis',
                                      color: badgeColor,
                                      softColor: badgeSoft,
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${AccountType.fromCode(item.account.type).label} · Saldo awal ${Format.rupiah(item.account.openingBalance)}',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: AppColors.textTertiary,
                                  fontFeatures: AppTheme.tabularFigures,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          Format.rupiah(item.balance),
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            fontFeatures: AppTheme.tabularFigures,
                            color: item.isNegative
                                ? AppColors.risk
                                : item.isDepleted
                                    ? AppColors.warning
                                    : AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
          const SizedBox(height: 6),
          const AppCard(
            backgroundColor: AppColors.surfaceContainerLow,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline_rounded, color: AppColors.primary, size: 20),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Info saldo',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      SizedBox(height: 3),
                      Text(
                        'Saldo tiap dompet langsung ngitung otomatis dari saldo awal, uang masuk, dan pengeluaran yang kamu catat.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textSecondary,
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class AccountSheet extends ConsumerStatefulWidget {
  const AccountSheet({super.key, this.editAccount});

  final AccountModel? editAccount;

  static Future<void> show(BuildContext context, {AccountModel? editAccount}) {
    return showExpressiveModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => AccountSheet(editAccount: editAccount),
    );
  }

  @override
  ConsumerState<AccountSheet> createState() => _AccountSheetState();
}

class _AccountSheetState extends ConsumerState<AccountSheet> {
  late TextEditingController _nameCtrl;
  late TextEditingController _balanceCtrl;
  late AccountType _type;
  bool _confirmDelete = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final edit = widget.editAccount;
    if (edit != null) {
      _nameCtrl = TextEditingController(text: edit.name);
      _balanceCtrl = TextEditingController(text: '${edit.openingBalance}');
      _type = AccountType.fromCode(edit.type);
    } else {
      _nameCtrl = TextEditingController();
      _balanceCtrl = TextEditingController();
      _type = AccountType.cash;
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _balanceCtrl.dispose();
    super.dispose();
  }

  void _save() {
    setState(() => _error = null);
    final nameErr = Validators.requiredField(_nameCtrl.text, 'Nama');
    if (nameErr != null) {
      setState(() => _error = nameErr);
      return;
    }
    final balErr = Validators.requiredField(_balanceCtrl.text, 'Saldo awal');
    if (balErr != null) {
      setState(() => _error = balErr);
      return;
    }
    final userId = ref.read(currentUserIdProvider);
    if (userId == null) return;
    final opening = Validators.parseAmountInt(_balanceCtrl.text) ?? 0;
    final repo = ref.read(financeRepoProvider);

    if (widget.editAccount != null) {
      repo.updateAccount(
        widget.editAccount!.id,
        name: _nameCtrl.text,
        type: _type,
        openingBalance: opening,
      );
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Dompet diperbarui.')),
      );
    } else {
      repo.addAccount(
        userId,
        name: _nameCtrl.text,
        type: _type,
        openingBalance: opening,
      );
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Dompet ditambahkan.')),
      );
    }
    Navigator.of(context).pop();
  }

  void _delete() {
    final edit = widget.editAccount;
    if (edit == null) return;
    ref.read(financeRepoProvider).deleteAccount(edit.id);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Dompet dihapus.')),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final edit = widget.editAccount;
    final userId = ref.watch(currentUserIdProvider);
    final hasTx = edit != null && userId != null
        ? ref.read(financeRepoProvider).accountHasTransactions(userId, edit.id)
        : false;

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
                      edit != null ? 'Ubah Dompet' : 'Tambah Dompet',
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                  if (edit != null && !_confirmDelete)
                    IconButton(
                      onPressed: () => setState(() => _confirmDelete = true),
                      icon: const Icon(Icons.delete_outline_rounded, color: AppColors.expense),
                      tooltip: 'Hapus dompet',
                    ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, color: AppColors.textTertiary),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (_confirmDelete && edit != null) ...[
                const Text(
                  'Hapus dompet ini?',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  hasTx
                      ? 'Dompet ini punya riwayat transaksi. Kalau dihapus, catatan transaksinya ikut hilang ya.'
                      : 'Dompet "${edit.name}" akan dihapus.',
                  style: const TextStyle(fontSize: 13.5, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => setState(() => _confirmDelete = false),
                        style: ButtonStyle(
                          shape: expressiveHorizontalGroupShape(0, 2),
                        ),
                        child: const Text('Batal'),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: FilledButton(
                        onPressed: _delete,
                        style: ButtonStyle(
                          backgroundColor: const WidgetStatePropertyAll(AppColors.expense),
                          shape: expressiveHorizontalGroupShape(1, 2),
                        ),
                        child: const Text('Hapus'),
                      ),
                    ),
                  ],
                ),
              ] else ...[
                TextField(
                  controller: _nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nama dompet',
                    hintText: 'Misal: BCA, DANA, Dompet Tunai...',
                    prefixIcon: Icon(Icons.account_balance_wallet_outlined, size: 18),
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _balanceCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: const TextStyle(fontFeatures: AppTheme.tabularFigures),
                  decoration: InputDecoration(
                    labelText: edit != null ? 'Saldo awal (waktu pertama kali ditambah)' : 'Saldo awal',
                    hintText: '0',
                    prefixIcon: const Icon(Icons.payments_outlined, size: 18),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Jenis dompet',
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
                  children: AccountType.values.map((t) {
                    final selected = _type == t;
                    return ChoiceChip(
                      label: Text(t.label),
                      selected: selected,
                      onSelected: (_) => setState(() => _type = t),
                      selectedColor: AppColors.primarySoft,
                      labelStyle: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: selected ? AppColors.primary : AppColors.textSecondary,
                      ),
                    );
                  }).toList(),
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
                  onPressed: _save,
                  child: Text(edit != null ? 'Simpan' : 'Tambah Dompet'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
