import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/format.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/expressive_shapes.dart';
import '../../data/app_database.dart';
import '../../data/budget_repository.dart';
import '../../data/providers.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  static const List<String> _statuses = [
    'Mahasiswa',
    'Mahasiswa + kerja',
    'Mahasiswa + freelance',
  ];
  static const List<String> _moneySources = [
    'Orang tua',
    'Beasiswa',
    'Part-time',
    'Freelance',
  ];
  static const List<String> _financialGoals = [
    'Mengatur uang bulanan',
    'Mengontrol pengeluaran',
    'Menabung',
    'Melihat arus kas',
  ];
  static const List<int> _incomePresets = [
    1000000,
    1500000,
    2000000,
    3000000,
    5000000,
  ];

  int _step = 0;
  String _status = 'Mahasiswa';
  final _incomeCtrl = TextEditingController(text: '2000000');
  final Set<String> _sources = {'Orang tua'};
  final Set<String> _goals = {'Mengontrol pengeluaran'};

  bool _addAccount = true;
  final _accountNameCtrl = TextEditingController(text: 'BCA');
  AccountType _accountType = AccountType.bank;
  final _openingBalanceCtrl = TextEditingController(text: '500000');

  @override
  void dispose() {
    _incomeCtrl.dispose();
    _accountNameCtrl.dispose();
    _openingBalanceCtrl.dispose();
    super.dispose();
  }

  int get _income => Validators.parseAmountInt(_incomeCtrl.text) ?? 0;

  void _toggleSet(Set<String> target, String value) {
    setState(() {
      if (target.contains(value)) {
        target.remove(value);
      } else {
        target.add(value);
      }
    });
  }

  void _finish() {
    final userId = ref.read(currentUserIdProvider);
    if (userId == null) return;

    final validIncome = _income > 0 ? _income : 1500000;
    ref.read(profileRepoProvider).saveOnboarding(
          userId,
          status: _status,
          monthlyIncome: validIncome,
          moneySources: _sources.toList(),
          financialGoals: _goals.toList(),
        );

    if (_addAccount && _accountNameCtrl.text.trim().isNotEmpty) {
      final opening = Validators.parseAmountInt(_openingBalanceCtrl.text) ?? 0;
      ref.read(financeRepoProvider).addAccount(
            userId,
            name: _accountNameCtrl.text.trim(),
            type: _accountType,
            openingBalance: opening,
          );
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Profilmu beres! Yuk mulai atur keuangan.')),
    );
    context.go('/home');
  }

  void _next() {
    if (_step == 2 && _income <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Isi dulu perkiraan pemasukan bulananmu ya.')),
      );
      return;
    }
    if (_step < 4) {
      setState(() => _step += 1);
    } else {
      _finish();
    }
  }

  @override
  Widget build(BuildContext context) {
    final recs = BudgetRepository.recommend(_income > 0 ? _income : 1500000);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        minimum: const EdgeInsets.only(top: 12),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      if (_step > 0)
                        IconButton(
                          onPressed: () => setState(() => _step = (_step - 1).clamp(0, 4)),
                          icon: const Icon(Icons.arrow_back_rounded, color: AppColors.textPrimary),
                          tooltip: 'Kembali',
                        ),
                      Expanded(
                        child: Text(
                          _step == 0 ? 'Halo, Selamat Datang!' : 'Siapkan Profilmu',
                          style: const TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      Text(
                        '${_step + 1} / 5',
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primary,
                          fontFeatures: AppTheme.tabularFigures,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ExpressiveWavyProgress(
                    value: (_step + 1) / 5,
                    color: AppColors.primary,
                    height: 14,
                  ),
                  const SizedBox(height: 24),
                  Expanded(
                    child: SingleChildScrollView(
                      child: _buildStepBody(recs),
                    ),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: _next,
                    child: Text(_step < 4 ? 'Lanjut' : 'Mulai Pakai Budgetin Aja'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStepBody(List<BudgetRecommendation> recs) {
    switch (_step) {
      case 0:
        return const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Atur uang kuliah tanpa ribet',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
                letterSpacing: -0.85,
                height: 1.12,
              ),
            ),
            SizedBox(height: 8),
            Text(
              'Kenalan sebentar sama cara kerja Budgetin Aja sebelum masuk ke beranda.',
              style: TextStyle(fontSize: 14.5, color: AppColors.textSecondary, height: 1.45),
            ),
            SizedBox(height: 20),
            _IntroFeatureCard(
              icon: Icons.camera_alt_outlined,
              iconColor: AppColors.primary,
              iconBg: AppColors.primarySoft,
              title: '1. Foto Struk Belanja',
              body:
                  'Foto struk belanjamu langsung dari HP. Fotonya tetap aman di HP-mu, lalu rincian belanjanya otomatis disusun biar tinggal kamu cek.',
            ),
            SizedBox(height: 12),
            _IntroFeatureCard(
              icon: Icons.mic_none_outlined,
              iconColor: AppColors.income,
              iconBg: AppColors.incomeSoft,
              title: '2. Catat Pakai Suara',
              body:
                  'Lagi buru-buru? Tinggal bilang aja, misalnya "Beli ayam geprek 15 ribu pakai QRIS", langsung jadi draf catatan. Suaramu nggak pernah disimpan.',
            ),
            SizedBox(height: 12),
            _IntroFeatureCard(
              icon: Icons.shield_outlined,
              iconColor: AppColors.warning,
              iconBg: AppColors.warningSoft,
              title: '3. Data Aman di HP atau Cloud',
              body:
                  'Untuk akun Gratis, catatanmu tersimpan rapi di HP ini. Kalau pakai Coba Gratis 1 Bulan atau Premium, datamu ikut tersinkron aman ke cloud.',
            ),
          ],
        );

      case 1:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Lagi sibuk apa sekarang?',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Biar Budgetin Aja bisa menyesuaikan saran keuangan harianmu.',
              style: TextStyle(fontSize: 14.5, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 20),
            for (final s in _statuses) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: AppCard(
                  backgroundColor: _status == s ? AppColors.primarySoft : AppColors.surface,
                  borderColor: _status == s ? AppColors.primary : null,
                  radius: 20,
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
                  onTap: () => setState(() => _status = s),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          s,
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: _status == s ? FontWeight.w800 : FontWeight.w600,
                            color: _status == s ? AppColors.onPrimaryContainer : AppColors.textPrimary,
                          ),
                        ),
                      ),
                      Icon(
                        _status == s ? Icons.check_circle_rounded : Icons.radio_button_off,
                        color: _status == s ? AppColors.primary : AppColors.textTertiary,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        );

      case 2:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Pemasukan per bulan berapa?',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Gabungin aja uang saku, beasiswa, atau hasil kerja sampingan rata-rata tiap bulan.',
              style: TextStyle(fontSize: 14.5, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _incomeCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              onChanged: (_) => setState(() {}),
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
                fontFeatures: AppTheme.tabularFigures,
              ),
              decoration: const InputDecoration(
                labelText: 'Pemasukan per bulan',
                prefixText: 'Rp ',
                hintText: '2000000',
              ),
            ),
            if (_income > 0) ...[
              const SizedBox(height: 8),
              Text(
                '${Format.rupiah(_income)} / bulan',
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                  fontFeatures: AppTheme.tabularFigures,
                ),
              ),
            ],
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _incomePresets.map((preset) {
                final selected = _income == preset;
                return ChoiceChip(
                  label: Text(Format.rupiah(preset)),
                  selected: selected,
                  onSelected: (_) => setState(() => _incomeCtrl.text = '$preset'),
                  selectedColor: AppColors.primarySoft,
                  labelStyle: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: selected ? AppColors.primary : AppColors.textSecondary,
                  ),
                );
              }).toList(),
            ),
          ],
        );

      case 3:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Sumber uang & targetmu',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Boleh pilih lebih dari satu, sesuai kondisimu sekarang.',
              style: TextStyle(fontSize: 14.5, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 20),
            const Text(
              'Sumber uang',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _moneySources.map((s) {
                final selected = _sources.contains(s);
                return FilterChip(
                  label: Text(s),
                  selected: selected,
                  onSelected: (_) => _toggleSet(_sources, s),
                  selectedColor: AppColors.primarySoft,
                  labelStyle: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: selected ? AppColors.primary : AppColors.textSecondary,
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 22),
            const Text(
              'Targetmu bulan ini',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _financialGoals.map((g) {
                final selected = _goals.contains(g);
                return FilterChip(
                  label: Text(g),
                  selected: selected,
                  onSelected: (_) => _toggleSet(_goals, g),
                  selectedColor: AppColors.primarySoft,
                  labelStyle: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: selected ? AppColors.primary : AppColors.textSecondary,
                  ),
                );
              }).toList(),
            ),
          ],
        );

      default:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Dompet awal & perkiraan budget',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 18),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Tambah rekening / e-wallet awal',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    value: _addAccount,
                    onChanged: (v) => setState(() => _addAccount = v),
                  ),
                  if (_addAccount) ...[
                    const Divider(height: 16),
                    TextField(
                      controller: _accountNameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Nama dompet / rekening',
                        hintText: 'BCA, DANA, GoPay',
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<AccountType>(
                            initialValue: _accountType,
                            decoration: const InputDecoration(labelText: 'Jenisnya'),
                            items: AccountType.values
                                .map(
                                  (t) => DropdownMenuItem<AccountType>(
                                    value: t,
                                    child: Text(t.label),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) {
                              if (v != null) setState(() => _accountType = v);
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: _openingBalanceCtrl,
                            keyboardType: TextInputType.number,
                            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                            decoration: const InputDecoration(labelText: 'Saldo sekarang (Rp)'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Perkiraan pembagian budget bulanan',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  for (final r in recs)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${r.label} (${(r.ratio * 100).round()}%)',
                            style: const TextStyle(fontSize: 13.5, color: AppColors.textSecondary),
                          ),
                          Text(
                            Format.rupiah(r.amount),
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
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
        );
    }
  }
}

class _IntroFeatureCard extends StatelessWidget {
  const _IntroFeatureCard({
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 48,
            height: 48,
            child: Material(
              color: iconBg,
              shape: const ScallopedShapeBorder(lobes: 8, depth: 0.10),
              child: Icon(icon, size: 22, color: iconColor),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  body,
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: AppColors.textSecondary,
                    height: 1.45,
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
