import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/format.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/transaction_tiles.dart';
import '../../data/app_database.dart';
import '../../data/finance_repository.dart';
import '../../data/providers.dart';

class AccountsScreen extends ConsumerWidget {
  const AccountsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<Account> accounts =
        ref.watch(accountsProvider).valueOrNull ?? const <Account>[];
    final List<AccountWithBalance> accountsWithBal =
        ref.watch(accountsWithBalanceProvider).valueOrNull ??
            const <AccountWithBalance>[];
    final List<AccountWithBalance> lowAccounts =
        accountsWithBal.where((a) => a.isLowOrDepleted).toList();
    final AsyncValue<int> balance = ref.watch(totalBalanceProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Akun & Wallet'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showAccountSheet(context),
        icon: const Icon(Icons.add),
        label: const Text('Akun baru'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 110),
        children: [
          AppCard(
            color: AppColors.primarySoft,
            borderColor: Colors.transparent,
            child: Row(
              children: [
                const Icon(Icons.account_balance_wallet_outlined,
                    color: AppColors.primary),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Total saldo semua akun',
                          style: TextStyle(
                              fontSize: 12.5, color: AppColors.textSecondary)),
                      const SizedBox(height: 4),
                      Text(
                        Format.rupiah(balance.valueOrNull ?? 0),
                        style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (lowAccounts.isNotEmpty) ...[
            _AccountsWarningHeader(lowAccounts: lowAccounts),
            const SizedBox(height: 14),
          ],
          if (accounts.isEmpty)
            EmptyState(
              title: 'Belum ada akun',
              message:
                  'Tambahkan sumber uangmu seperti tunai, rekening bank, '
                  'atau e-wallet.',
              actionLabel: 'Tambah akun',
              onAction: () => showAccountSheet(context),
              icon: Icons.account_balance_wallet_outlined,
            )
          else
            for (final Account a in accounts)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _AccountCard(account: a),
              ),
          const SizedBox(height: 8),
          AppCard(
            color: AppColors.surface,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Tentang saldo',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                Text(
                  'Saldo akun dihitung dari saldo awal yang kamu isi saat '
                  'membuat akun, ditambah pemasukan, dikurangi pengeluaran '
                  'yang tercatat pada akun tersebut.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AccountsWarningHeader extends StatelessWidget {
  const _AccountsWarningHeader({required this.lowAccounts});

  final List<AccountWithBalance> lowAccounts;

  @override
  Widget build(BuildContext context) {
    final bool hasNegative =
        lowAccounts.any((AccountWithBalance a) => a.isNegative);
    final Color color = hasNegative ? AppColors.risk : AppColors.warning;
    final Color soft = hasNegative ? AppColors.riskSoft : AppColors.warningSoft;

    return AppCard(
      color: soft,
      borderColor: color.withValues(alpha: 0.35),
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            hasNegative
                ? Icons.error_outline_rounded
                : Icons.warning_amber_rounded,
            color: color,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hasNegative
                      ? 'Peringatan: Saldo Akun Minus'
                      : 'Peringatan: Saldo Akun Habis',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  hasNegative
                      ? 'Ada ${lowAccounts.length} akun dengan pengeluaran melebihi saldo. Segera sesuaikan pencatatan atau lakukan transfer/top-up.'
                      : 'Ada ${lowAccounts.length} akun dengan saldo Rp0. Pastikan mengisi saldo sebelum digunakan.',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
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

class _AccountCard extends ConsumerWidget {
  const _AccountCard({required this.account});

  final Account account;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AccountType type = AccountType.fromValue(account.type);
    return StreamBuilder<int>(
      stream: ref
          .watch(financeRepositoryProvider)
          .watchAccountBalance(account.id),
      builder: (BuildContext context, AsyncSnapshot<int> snap) {
        final int v = snap.data ?? account.openingBalance;
        final bool isNegative = v < 0;
        final bool isDepleted = v == 0;
        final Color? borderColor = isNegative
            ? AppColors.risk.withValues(alpha: 0.4)
            : isDepleted
                ? AppColors.warning.withValues(alpha: 0.35)
                : null;

        return AppCard(
          borderColor: borderColor,
          onTap: () => showAccountSheet(context, edit: account),
          child: Row(
            children: [
              CategoryAvatar(
                icon: switch (type) {
                  AccountType.cash => 'payments',
                  AccountType.bank => 'account_balance',
                  AccountType.eWallet => 'wallet',
                  AccountType.other => 'crop_square',
                },
                colorIndex: switch (type) {
                  AccountType.cash => 0,
                  AccountType.bank => 1,
                  AccountType.eWallet => 3,
                  AccountType.other => 6,
                },
                size: 44,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(account.name,
                        style: const TextStyle(
                            fontSize: 15.5, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 3),
                    Text(type.label,
                        style: const TextStyle(
                            fontSize: 12.5, color: AppColors.textTertiary)),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    Format.rupiah(v),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: isNegative
                          ? AppColors.risk
                          : isDepleted
                              ? AppColors.warning
                              : AppColors.textPrimary,
                    ),
                  ),
                  if (isNegative || isDepleted) ...[
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: isNegative
                            ? AppColors.riskSoft
                            : AppColors.warningSoft,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: (isNegative ? AppColors.risk : AppColors.warning)
                              .withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isNegative
                                ? Icons.error_outline_rounded
                                : Icons.warning_amber_rounded,
                            size: 11,
                            color:
                                isNegative ? AppColors.risk : AppColors.warning,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            isNegative ? 'Minus' : 'Habis',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: isNegative
                                  ? AppColors.risk
                                  : AppColors.warning,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

Future<void> showAccountSheet(BuildContext context, {Account? edit}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (BuildContext context) => Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: _AccountSheet(edit: edit),
    ),
  );
}

class _AccountSheet extends ConsumerStatefulWidget {
  const _AccountSheet({this.edit});

  final Account? edit;

  @override
  ConsumerState<_AccountSheet> createState() => _AccountSheetState();
}

class _AccountSheetState extends ConsumerState<_AccountSheet> {
  final GlobalKey<FormState> _key = GlobalKey<FormState>();
  late final TextEditingController _name =
      TextEditingController(text: widget.edit?.name ?? '');
  late final TextEditingController _balance = TextEditingController(
      text: widget.edit == null
          ? ''
          : Format.number(widget.edit!.openingBalance));
  AccountType _type = AccountType.cash;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (widget.edit != null) {
      _type = AccountType.fromValue(widget.edit!.type);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _balance.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_key.currentState?.validate() ?? false)) return;
    final int? userId = ref.read(currentUserProvider);
    if (userId == null) return;
    setState(() => _busy = true);
    final repo = ref.read(financeRepositoryProvider);
    try {
      if (widget.edit != null) {
        await repo.updateAccount(
          widget.edit!.id,
          name: _name.text,
          type: _type,
          openingBalance: Validators.parseInt(_balance.text) ?? 0,
        );
      } else {
        await repo.addAccount(
          userId,
          name: _name.text,
          type: _type,
          openingBalance: Validators.parseInt(_balance.text) ?? 0,
        );
      }
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(widget.edit != null
                ? 'Akun diperbarui.'
                : 'Akun ditambahkan.')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    final Account? a = widget.edit;
    if (a == null) return;
    final bool hasTx = await ref
        .read(financeRepositoryProvider)
        .watchTransactions(
          ref.read(currentUserProvider)!,
          accountId: a.id,
          limit: 1,
        )
        .first
        .then((List<Transaction> l) => l.isNotEmpty);
    if (!mounted) return;
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Hapus akun?'),
        content: Text(hasTx
            ? 'Akun ini punya riwayat transaksi. Menghapus akun akan '
                'menghapus riwayat transaksinya juga.'
            : 'Akun "${a.name}" akan dihapus.'),
        actions: <Widget>[
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
                backgroundColor: AppColors.expense,
                minimumSize: const Size(0, 44)),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await ref.read(financeRepositoryProvider).deleteAccount(a.id);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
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
                    widget.edit != null ? 'Ubah akun' : 'Tambah akun',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                if (widget.edit != null)
                  IconButton(
                    onPressed: _delete,
                    icon: const Icon(Icons.delete_outline,
                        color: AppColors.expense),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Nama akun',
                hintText: 'BCA, DANA, Tunai...',
                prefixIcon: Icon(Icons.account_balance_wallet_outlined),
              ),
              validator: (String? v) => Validators.required(v, field: 'Nama'),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _balance,
              keyboardType: TextInputType.number,
              inputFormatters: <TextInputFormatter>[
                FilteringTextInputFormatter.digitsOnly,
              ],
              decoration: InputDecoration(
                labelText: widget.edit != null
                    ? 'Saldo awal (sesuai saat akun dibuat)'
                    : 'Saldo awal',
                hintText: 'Rp0',
                prefixIcon: const Icon(Icons.payments_outlined),
              ),
              validator: (String? v) =>
                  Validators.required(v, field: 'Saldo awal'),
            ),
            const SizedBox(height: 18),
            Text('Jenis akun', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: AccountType.values
                  .map(
                    (AccountType t) => ChoiceChip(
                      label: Text(t.label),
                      selected: _type == t,
                      onSelected: (_) => setState(() => _type = t),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 22),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: Text(widget.edit != null ? 'Simpan' : 'Tambah akun'),
            ),
          ],
        ),
      ),
    );
  }
}
