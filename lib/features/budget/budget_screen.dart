import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/format.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/charts.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/transaction_tiles.dart';
import '../../data/app_database.dart';
import '../../data/budget_repository.dart';
import '../../data/providers.dart';
import '../../state/dashboard_providers.dart';

class BudgetScreen extends ConsumerWidget {
  const BudgetScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<DashboardData?> dash = ref.watch(dashboardProvider);
    final AsyncValue<List<SavingsGoal>> goals = ref.watch(goalsProvider);
    final User? user = ref.watch(_userProvider).valueOrNull;

    final DashboardData? d = dash.valueOrNull;

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showBudgetSheet(context),
        icon: const Icon(Icons.add),
        label: const Text('Budget'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 110),
          children: [
            PageHeader(
              title: 'Budget',
              subtitle: Format.monthYear(DateTime.now()),
            ),
            const SizedBox(height: 12),

            if (d != null && d.budgets.isEmpty)
              AppCard(
                color: AppColors.primarySoft,
                borderColor: Colors.transparent,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.auto_awesome_outlined,
                            color: AppColors.primary, size: 18),
                        const SizedBox(width: 8),
                        Text('Rekomendasi untukmu',
                            style: Theme.of(context).textTheme.titleMedium),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      user == null || user.monthlyIncome <= 0
                          ? 'Isi pemasukan bulananmu di Profil supaya kami '
                              'bisa merekomendasikan pembagian budget.'
                          : 'Berdasarkan pemasukan '
                              '${Format.rupiah(user.monthlyIncome)} per bulan.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    if (user != null && user.monthlyIncome > 0) ...[
                      const SizedBox(height: 12),
                      for (final ({String label, double ratio, int amount})
                          r in BudgetRepository.recommend(user.monthlyIncome))
                        KeyValueRow(
                          label: r.label,
                          value: Format.rupiah(r.amount),
                        ),
                      const SizedBox(height: 8),
                      FilledButton.tonal(
                        onPressed: () => showBudgetSheet(
                          context,
                          prefill:
                              BudgetRepository.recommend(user.monthlyIncome),
                        ),
                        child: const Text('Gunakan rekomendasi ini'),
                      ),
                    ],
                  ],
                ),
              ),

            if (d != null && d.budgets.isNotEmpty) ...[
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text('Pemakaian budget bulan ini',
                              style: Theme.of(context).textTheme.titleMedium),
                        ),
                        StatusBadge(
                          label:
                              '${Format.percent(d.budgetUsagePercent)} terpakai',
                          color: d.budgetUsagePercent >= 100
                              ? AppColors.risk
                              : d.budgetUsagePercent >= 85
                                  ? AppColors.warning
                                  : AppColors.safe,
                          softColor: d.budgetUsagePercent >= 100
                              ? AppColors.riskSoft
                              : d.budgetUsagePercent >= 85
                                  ? AppColors.warningSoft
                                  : AppColors.safeSoft,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    ...d.budgets.map(
                      (BudgetProgress b) => BudgetVsActualBar(
                        label: b.category.name,
                        budget: b.budget,
                        actual: b.actual,
                        color: AppColors.colorAt(b.category.colorIndex),
                      ),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () => showBudgetSheet(context),
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: const Text('Atur budget'),
                      style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 46)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Batas pengeluaran harian',
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            Format.rupiah(d.forecast.dailyLimit),
                            style: const TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primary),
                          ),
                        ),
                        Text('/ hari',
                            style: Theme.of(context).textTheme.bodyMedium),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Dihitung dari saldo ${Format.rupiah(d.balance)} '
                      'dibagi ${d.forecast.remainingDays} hari tersisa. '
                      'Hari ini sudah terpakai ${Format.rupiah(d.todayExpense)}.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 12),
                    LabeledProgress(
                      percent: d.forecast.dailyLimit == 0
                          ? 0
                          : (d.todayExpense / d.forecast.dailyLimit) * 100,
                      color: d.todayExpense > d.forecast.dailyLimit
                          ? AppColors.warning
                          : AppColors.primary,
                    ),
                  ],
                ),
              ),
            ] else if (d != null) ...[
              const SizedBox(height: 12),
              EmptyState(
                title: 'Belum ada budget',
                message:
                    'Tentukan berapa yang boleh dipakai tiap kategori bulan ini '
                    'supaya pengeluaranmu lebih terkendali.',
                actionLabel: 'Buat budget',
                onAction: () => showBudgetSheet(context),
                icon: Icons.pie_chart_outline,
              ),
            ],

            SectionHeader(
              title: 'Target tabungan',
              actionLabel: 'Tambah',
              onAction: () => showGoalSheet(context),
            ),
            if ((goals.valueOrNull ?? const <SavingsGoal>[]).isEmpty)
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Belum ada target tabungan',
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 6),
                    Text(
                      'Punya rencana beli HP, laptop, atau dana darurat? '
                      'Buat target supaya progressnya kelihatan.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 14),
                    FilledButton.tonal(
                      onPressed: () => showGoalSheet(context),
                      child: const Text('Buat target'),
                    ),
                  ],
                ),
              )
            else
              for (final SavingsGoal g
                  in goals.valueOrNull ?? const <SavingsGoal>[])
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _GoalCard(goal: g),
                ),
          ],
        ),
      ),
    );
  }
}

final StreamProvider<User> _userProvider = StreamProvider<User>((Ref ref) {
  final int? userId = ref.watch(currentUserProvider);
  if (userId == null) return const Stream<User>.empty();
  return ref.watch(profileRepositoryProvider).watchUser(userId);
});

class _GoalCard extends StatelessWidget {
  const _GoalCard({required this.goal});

  final SavingsGoal goal;

  @override
  Widget build(BuildContext context) {
    final double pct = goal.targetAmount == 0
        ? 0
        : (goal.currentAmount / goal.targetAmount) * 100;
    return AppCard(
      onTap: () => showGoalSheet(context, edit: goal),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.flag_outlined, color: AppColors.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(goal.name,
                    style: const TextStyle(
                        fontSize: 15.5, fontWeight: FontWeight.w700)),
              ),
              Text(Format.percent(pct, decimalDigits: 1),
                  style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary)),
            ],
          ),
          const SizedBox(height: 12),
          LabeledProgress(percent: pct, color: AppColors.primary),
          const SizedBox(height: 10),
          Row(
            children: [
              Text('Terkumpul ${Format.rupiah(goal.currentAmount)}',
                  style: const TextStyle(
                      fontSize: 12.5, color: AppColors.textSecondary)),
              const Spacer(),
              Text('Target ${Format.rupiah(goal.targetAmount)}',
                  style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary)),
            ],
          ),
          if (goal.targetDate != null) ...[
            const SizedBox(height: 6),
            Text('Tenggat ${Format.date(goal.targetDate!)}',
                style: const TextStyle(
                    fontSize: 12, color: AppColors.textTertiary)),
          ],
        ],
      ),
    );
  }
}

Future<void> showBudgetSheet(
  BuildContext context, {
  List<({String label, double ratio, int amount})>? prefill,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (BuildContext context) => Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: _BudgetSheet(prefill: prefill),
    ),
  );
}

class _BudgetSheet extends ConsumerStatefulWidget {
  const _BudgetSheet({this.prefill});

  final List<({String label, double ratio, int amount})>? prefill;

  @override
  ConsumerState<_BudgetSheet> createState() => _BudgetSheetState();
}

class _BudgetSheetState extends ConsumerState<_BudgetSheet> {
  final Map<int, TextEditingController> _controllers =
      <int, TextEditingController>{};
  bool _busy = false;
  bool _prefillApplied = false;

  @override
  void dispose() {
    for (final TextEditingController c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _applyPrefillIfNeeded(List<Category> shown) {
    if (_prefillApplied || widget.prefill == null) return;
    _prefillApplied = true;
    const Map<String, String> preferredNames = <String, String>{
      'Food': 'Makan',
      'Transportation': 'Bus',
      'Education': 'Buku',
      'Bills': 'Internet',
      'Lifestyle': 'Entertainment',
      'Housing': 'Kos',
      'Others': 'Other',
    };
    const Map<String, int> preferredColorIndex = <String, int>{
      'Food': 0,
      'Transportation': 1,
      'Education': 2,
      'Bills': 3,
      'Lifestyle': 4,
      'Housing': 5,
      'Others': 6,
    };

    for (final item in widget.prefill!) {
      final String? name = preferredNames[item.label];
      final int? colorIdx = preferredColorIndex[item.label];
      Category? target =
          shown.where((Category c) => c.name == name).firstOrNull;
      if (target == null && colorIdx != null) {
        target = shown.where((Category c) => c.colorIndex == colorIdx).firstOrNull;
      }
      if (target != null) {
        _controllers.putIfAbsent(
          target.id,
          () => TextEditingController(),
        ).text = Format.number(item.amount);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<Category> shown = ref.watch(expenseCategoriesProvider);
    final List<Budget> existing =
        ref.watch(monthBudgetsProvider).valueOrNull ?? const <Budget>[];
    final Map<int, Budget> byCategory = <int, Budget>{
      for (final Budget b in existing) b.categoryId: b,
    };
    _applyPrefillIfNeeded(shown);

    return ConstrainedBox(
      constraints:
          BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.9),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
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
            Text('Budget ${Format.monthYear(DateTime.now())}',
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 6),
            Text(
              'Isi nominal yang boleh dipakai bulan ini. Biarkan kosong '
              'untuk kategori tanpa budget.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 18),
            for (final Category c in shown) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  children: [
                    CategoryAvatar(
                        icon: c.icon, colorIndex: c.colorIndex, size: 34),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(c.name,
                          style: const TextStyle(
                              fontSize: 14.5, fontWeight: FontWeight.w600)),
                    ),
                    SizedBox(
                      width: 140,
                      child: TextFormField(
                        controller: _controllers.putIfAbsent(
                          c.id,
                          () => TextEditingController(
                            text: byCategory[c.id] == null
                                ? ''
                                : Format.number(byCategory[c.id]!.amount),
                          ),
                        ),
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.right,
                        inputFormatters: <TextInputFormatter>[
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w700),
                        decoration: const InputDecoration(
                          hintText: 'Rp0',
                          isDense: true,
                          prefixText: 'Rp ',
                          prefixStyle: TextStyle(
                              fontSize: 13, color: AppColors.textTertiary),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _busy ? null : () => _save(shown, byCategory),
              child: Text(_busy ? 'Menyimpan...' : 'Simpan budget'),
            ),
            if (existing.isNotEmpty) ...[
              const SizedBox(height: 10),
              TextButton(
                onPressed: _busy ? null : _clearAll,
                child: const Text('Hapus semua budget bulan ini'),
              ),
            ],
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _save(
    List<Category> shown,
    Map<int, Budget> byCategory,
  ) async {
    final int? userId = ref.read(currentUserProvider);
    if (userId == null) return;
    final int monthKey = Month.key(DateTime.now());
    setState(() => _busy = true);
    final repo = ref.read(budgetRepositoryProvider);
    try {
      for (final Category c in shown) {
        final String raw = _controllers[c.id]?.text ?? '';
        final int? amount = Validators.parseInt(raw);
        final Budget? current = byCategory[c.id];
        if (amount == null || amount <= 0) {
          if (current != null) await repo.delete(current.id);
          continue;
        }
        await repo.upsert(
          userId: userId,
          categoryId: c.id,
          monthKey: monthKey,
          amount: amount,
        );
      }
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Budget tersimpan.')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _clearAll() async {
    final List<Budget> existing =
        ref.read(monthBudgetsProvider).valueOrNull ?? const <Budget>[];
    final repo = ref.read(budgetRepositoryProvider);
    for (final Budget b in existing) {
      await repo.delete(b.id);
    }
    if (mounted) Navigator.of(context).pop();
  }
}

const List<String> kGoalTypes = <String>[
  'HP',
  'Laptop',
  'Liburan',
  'Uang kuliah',
  'Dana darurat',
  'Motor',
  'Lainnya',
];

Future<void> showGoalSheet(BuildContext context, {SavingsGoal? edit}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (BuildContext context) => Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: _GoalSheet(edit: edit),
    ),
  );
}

class _GoalSheet extends ConsumerStatefulWidget {
  const _GoalSheet({this.edit});

  final SavingsGoal? edit;

  @override
  ConsumerState<_GoalSheet> createState() => _GoalSheetState();
}

class _GoalSheetState extends ConsumerState<_GoalSheet> {
  final GlobalKey<FormState> _key = GlobalKey<FormState>();
  late final TextEditingController _name =
      TextEditingController(text: widget.edit?.name ?? '');
  late final TextEditingController _target = TextEditingController(
      text: widget.edit == null
          ? ''
          : Format.number(widget.edit!.targetAmount));
  late final TextEditingController _current = TextEditingController(
      text: widget.edit == null
          ? ''
          : Format.number(widget.edit!.currentAmount));
  DateTime? _targetDate;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _targetDate = widget.edit?.targetDate;
  }

  @override
  void dispose() {
    _name.dispose();
    _target.dispose();
    _current.dispose();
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
        await repo.updateGoal(
          widget.edit!.id,
          name: _name.text,
          targetAmount: Validators.parseInt(_target.text) ?? 0,
          currentAmount: Validators.parseInt(_current.text) ?? 0,
          targetDate: _targetDate,
        );
      } else {
        await repo.addGoal(
          userId,
          name: _name.text,
          targetAmount: Validators.parseInt(_target.text) ?? 0,
          currentAmount: Validators.parseInt(_current.text) ?? 0,
          targetDate: _targetDate,
        );
      }
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(widget.edit != null
                ? 'Target diperbarui.'
                : 'Target tabungan dibuat.')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    if (widget.edit == null) return;
    await ref.read(financeRepositoryProvider).deleteGoal(widget.edit!.id);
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
                    widget.edit != null
                        ? 'Ubah target tabungan'
                        : 'Target tabungan baru',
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
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              children: kGoalTypes
                  .map(
                    (String t) => ChoiceChip(
                      label: Text(t),
                      selected: _name.text == t,
                      onSelected: (_) => setState(() => _name.text = t),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(
                labelText: 'Nama target',
                hintText: 'Beli Laptop',
                prefixIcon: Icon(Icons.flag_outlined),
              ),
              validator: (String? v) => Validators.required(v, field: 'Nama'),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _target,
              keyboardType: TextInputType.number,
              inputFormatters: <TextInputFormatter>[
                FilteringTextInputFormatter.digitsOnly,
              ],
              decoration: const InputDecoration(
                labelText: 'Target',
                hintText: 'Rp8.000.000',
                prefixIcon: Icon(Icons.savings_outlined),
              ),
              validator: (String? v) => Validators.amount(v),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _current,
              keyboardType: TextInputType.number,
              inputFormatters: <TextInputFormatter>[
                FilteringTextInputFormatter.digitsOnly,
              ],
              decoration: const InputDecoration(
                labelText: 'Sudah terkumpul',
                hintText: 'Rp0',
                prefixIcon: Icon(Icons.trending_up_rounded),
              ),
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: () async {
                final DateTime? picked = await showDatePicker(
                  context: context,
                  initialDate: _targetDate ??
                      DateTime.now().add(const Duration(days: 180)),
                  firstDate: DateTime.now(),
                  lastDate: DateTime(2040),
                  locale: const Locale('id'),
                );
                if (picked != null) setState(() => _targetDate = picked);
              },
              icon: const Icon(Icons.calendar_today_outlined, size: 18),
              label: Text(_targetDate == null
                  ? 'Pilih target tanggal (opsional)'
                  : 'Tenggat: ${Format.date(_targetDate!)}'),
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
            ),
            const SizedBox(height: 22),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: Text(widget.edit != null ? 'Simpan' : 'Buat target'),
            ),
          ],
        ),
      ),
    );
  }
}
