import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/format.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/common.dart';
import '../../data/app_database.dart';
import '../../data/budget_repository.dart';
import '../../data/providers.dart';

const List<String> _kStatusOptions = <String>[
  'Mahasiswa',
  'Mahasiswa + kerja',
  'Mahasiswa + freelance',
];

const List<String> _kMoneySources = <String>[
  'Orang tua',
  'Beasiswa',
  'Freelance',
  'Part-time',
  'Bisnis',
  'Lainnya',
];

const List<String> _kFinancialGoals = <String>[
  'Mengontrol pengeluaran',
  'Menabung',
  'Menghindari kehabisan uang',
  'Mengatur uang bulanan',
  'Membayar kebutuhan kuliah',
];

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  int _step = 0;
  String _status = _kStatusOptions.first;
  final TextEditingController _incomeCtrl = TextEditingController();
  final Set<String> _sources = <String>{'Orang tua'};
  final Set<String> _goals = <String>{'Mengontrol pengeluaran'};

  bool _addExtraWallet = false;
  final TextEditingController _walletNameCtrl =
      TextEditingController(text: 'DANA');
  final TextEditingController _walletBalanceCtrl = TextEditingController();
  AccountType _walletType = AccountType.eWallet;

  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _incomeCtrl.dispose();
    _walletNameCtrl.dispose();
    _walletBalanceCtrl.dispose();
    super.dispose();
  }

  void _next() {
    setState(() => _error = null);
    if (_step == 1) {
      final int? income = Validators.parseInt(_incomeCtrl.text);
      if (income == null || income <= 0) {
        setState(() => _error = 'Isi estimasi pemasukan bulananmu.');
        return;
      }
    }
    if (_step == 2 && _sources.isEmpty) {
      setState(() => _error = 'Pilih minimal 1 sumber uang.');
      return;
    }
    if (_step < 3) {
      setState(() => _step++);
    } else {
      _finish();
    }
  }

  Future<void> _finish() async {
    final int? userId = ref.read(currentUserProvider);
    if (userId == null) return;
    setState(() => _busy = true);
    try {
      final int income = Validators.parseInt(_incomeCtrl.text) ?? 0;
      await ref.read(profileRepositoryProvider).saveOnboarding(
            userId,
            status: _status,
            monthlyIncome: income,
            moneySources: _sources.toList(),
            financialGoals: _goals.toList(),
          );
      if (_addExtraWallet && _walletNameCtrl.text.trim().isNotEmpty) {
        await ref.read(financeRepositoryProvider).addAccount(
              userId,
              name: _walletNameCtrl.text.trim(),
              type: _walletType,
              openingBalance:
                  Validators.parseInt(_walletBalanceCtrl.text) ?? 0,
            );
      }
      if (!mounted) return;
      context.go('/home');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final int income = Validators.parseInt(_incomeCtrl.text) ?? 0;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Row(
                  children: [
                    if (_step > 0)
                      IconButton(
                        onPressed: () => setState(() => _step--),
                        icon: const Icon(Icons.arrow_back),
                      )
                    else
                      const SizedBox(width: 48),
                    Expanded(
                      child: LabeledProgress(
                        percent: ((_step + 1) / 4) * 100,
                        color: AppColors.primary,
                        height: 8,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      '${_step + 1} / 4',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                if (_step == 0) ...[
                  Text(
                    'Apa aktivitasmu saat ini?',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Kami akan menyesuaikan rekomendasi budget dengan kesibukanmu.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 20),
                  for (final String opt in _kStatusOptions)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: AppCard(
                        borderColor: _status == opt
                            ? AppColors.primary
                            : AppColors.border,
                        color: _status == opt
                            ? AppColors.primarySoft
                            : AppColors.surface,
                        onTap: () => setState(() => _status = opt),
                        child: Row(
                          children: [
                            Icon(
                              _status == opt
                                  ? Icons.check_circle_rounded
                                  : Icons.circle_outlined,
                              color: _status == opt
                                  ? AppColors.primary
                                  : AppColors.textTertiary,
                            ),
                            const SizedBox(width: 12),
                            Text(
                              opt,
                              style: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ] else if (_step == 1) ...[
                  Text(
                    'Berapa pemasukan bulananmu?',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Masukkan total uang saku, gaji, atau pemasukan rutin per bulan.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 20),
                  TextFormField(
                    controller: _incomeCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: <TextInputFormatter>[
                      FilteringTextInputFormatter.digitsOnly,
                    ],
                    onChanged: (_) => setState(() {}),
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Estimasi pemasukan bulanan',
                      prefixText: 'Rp ',
                      hintText: '2000000',
                      prefixIcon: Icon(Icons.payments_outlined),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final int preset in <int>[
                        1000000,
                        1500000,
                        2000000,
                        3000000,
                        5000000,
                      ])
                        ActionChip(
                          label: Text(Format.rupiah(preset)),
                          onPressed: () => setState(() {
                            _incomeCtrl.text = '$preset';
                          }),
                        ),
                    ],
                  ),
                ] else if (_step == 2) ...[
                  Text(
                    'Sumber dana & targetmu',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Pilih sumber pemasukan dan tujuan keuangan utamamu.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Sumber uang',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final String s in _kMoneySources)
                        FilterChip(
                          label: Text(s),
                          selected: _sources.contains(s),
                          onSelected: (bool sel) => setState(() {
                            if (sel) {
                              _sources.add(s);
                            } else {
                              _sources.remove(s);
                            }
                          }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Target keuangan',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final String g in _kFinancialGoals)
                        FilterChip(
                          label: Text(g),
                          selected: _goals.contains(g),
                          onSelected: (bool sel) => setState(() {
                            if (sel) {
                              _goals.add(g);
                            } else {
                              _goals.remove(g);
                            }
                          }),
                        ),
                    ],
                  ),
                ] else ...[
                  Text(
                    'Siapkan dompet & budget',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Akun Tunai sudah dibuat otomatis. Kamu bisa menambahkan e-wallet atau rekening sekarang.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 16),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SwitchListTile.adaptive(
                          contentPadding: EdgeInsets.zero,
                          title: const Text(
                            'Tambah rekening / e-wallet awal',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          value: _addExtraWallet,
                          onChanged: (bool v) =>
                              setState(() => _addExtraWallet = v),
                        ),
                        if (_addExtraWallet) ...[
                          const SizedBox(height: 10),
                          TextField(
                            controller: _walletNameCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Nama akun',
                              hintText: 'DANA / BCA / GoPay',
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _walletBalanceCtrl,
                            keyboardType: TextInputType.number,
                            inputFormatters: <TextInputFormatter>[
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            decoration: const InputDecoration(
                              labelText: 'Saldo saat ini',
                              prefixText: 'Rp ',
                            ),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            children: [
                              for (final AccountType t in AccountType.values)
                                ChoiceChip(
                                  label: Text(t.label),
                                  selected: _walletType == t,
                                  onSelected: (_) =>
                                      setState(() => _walletType = t),
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (income > 0) ...[
                    const SizedBox(height: 14),
                    AppCard(
                      color: AppColors.primarySoft,
                      borderColor: Colors.transparent,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(
                                Icons.auto_awesome_outlined,
                                size: 18,
                                color: AppColors.primary,
                              ),
                              SizedBox(width: 8),
                              Text(
                                'Rekomendasi pembagian budget',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          for (final r in BudgetRepository.recommend(income))
                            KeyValueRow(
                              label: r.label,
                              value: Format.rupiah(r.amount),
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
                if (_error != null) ...[
                  const SizedBox(height: 14),
                  Text(
                    _error!,
                    style: const TextStyle(
                      color: AppColors.expense,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _busy ? null : _next,
                  child: Text(
                    _busy
                        ? 'Menyimpan...'
                        : _step < 3
                            ? 'Lanjut'
                            : 'Mulai pakai Budgetin Aja',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
