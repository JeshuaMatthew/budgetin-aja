import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/expressive_motion.dart';
import '../../core/utils/format.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/charts.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/expressive_shapes.dart';
import '../../core/widgets/transaction_tiles.dart';
import '../../data/app_database.dart';
import '../../data/budget_repository.dart';
import '../../data/providers.dart';
import '../../state/dashboard_providers.dart';

class BudgetScreen extends ConsumerWidget {
  const BudgetScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboard = ref.watch(dashboardProvider);
    final currentUser = ref.watch(currentUserProvider);
    final goals = ref.watch(goalsProvider);

    if (dashboard == null) {
      return const Center(child: ExpressiveLoadingIndicator());
    }

    final income = (currentUser?.monthlyIncome ?? 0) > 0
        ? currentUser!.monthlyIncome
        : (dashboard.income > 0 ? dashboard.income : 2000000);
    final recommended = BudgetRepository.recommend(income);

    final usageColor = dashboard.budgetUsagePercent > 100
        ? AppColors.expense
        : dashboard.budgetUsagePercent > 80
            ? AppColors.warning
            : AppColors.income;
    final usageSoft = dashboard.budgetUsagePercent > 100
        ? AppColors.expenseSoft
        : dashboard.budgetUsagePercent > 80
            ? AppColors.warningSoft
            : AppColors.incomeSoft;

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _BudgetSheet.show(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Atur Budget', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          PageHeader(title: 'Budget & Target', subtitle: Format.monthYear(DateTime.now())),
          const SizedBox(height: 8),
          if (dashboard.budgets.isEmpty)
            AppCard(
              backgroundColor: AppColors.primarySoft,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.auto_awesome_rounded, color: AppColors.primary, size: 20),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Rekomendasi pembagian',
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                            letterSpacing: -0.2,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Dari pemasukan ${Format.rupiah(income)}/bulan, pembagian ini paling pas buat kamu:',
                    style: const TextStyle(fontSize: 13.5, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 12),
                  const Divider(height: 1),
                  const SizedBox(height: 10),
                  for (final r in recommended)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${r.label} (${(r.ratio * 100).round()}%)',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13.5, color: AppColors.textSecondary),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            Format.rupiah(r.amount),
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                              fontFeatures: AppTheme.tabularFigures,
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 14),
                  FilledButton(
                    onPressed: () => _BudgetSheet.show(context, prefill: recommended),
                    child: const Text('Pakai pembagian ini'),
                  ),
                ],
              ),
            )
          else
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Expanded(
                        child: Text(
                          'Sejauh mana budgetmu terpakai',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                            letterSpacing: -0.2,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      StatusBadge(
                        label: Format.percent(dashboard.budgetUsagePercent),
                        color: usageColor,
                        softColor: usageSoft,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  for (var i = 0; i < dashboard.budgets.length; i++) ...[
                    if (i > 0) const Divider(height: 1),
                    BudgetVsActualBar(
                      label: dashboard.budgets[i].category.name,
                      budget: dashboard.budgets[i].budget,
                      actual: dashboard.budgets[i].actual,
                      color: AppColors.colorAt(dashboard.budgets[i].category.colorIndex),
                    ),
                  ],
                  const SizedBox(height: 12),
                  FilledButton.tonal(
                    onPressed: () => _BudgetSheet.show(context),
                    child: const Text('Atur budget'),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 14),
          ExpressiveGrainyCard(
            padding: const EdgeInsets.all(20),
            gradientColors: const [
              Color(0xFF065F46),
              Color(0xFF0D9488),
              Color(0xFF2855FF),
            ],
            shadowColor: const Color(0x2E0D9488),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Jatah pengeluaran harian',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.white.withAlpha(220),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  Format.rupiah(dashboard.forecast.dailyLimit),
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    letterSpacing: -0.8,
                    fontFeatures: AppTheme.tabularFigures,
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.only(top: 12),
                  decoration: BoxDecoration(
                    border: Border(top: BorderSide(color: Colors.white.withAlpha(44))),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Sudah keluar hari ini',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.white.withAlpha(200),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              Format.rupiah(dashboard.todayExpense),
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: dashboard.forecast.dailyLimit > 0 &&
                                        dashboard.todayExpense > dashboard.forecast.dailyLimit
                                    ? const Color(0xFFFECACA)
                                    : const Color(0xFFA7F3D0),
                                fontFeatures: AppTheme.tabularFigures,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            'Sisa bulan ini',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.white.withAlpha(200),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${dashboard.forecast.remainingDays} hari',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                              fontFeatures: AppTheme.tabularFigures,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SectionHeader(
            title: 'Tabungan impian',
            actionLabel: 'Tambah',
            onAction: () => _GoalSheet.show(context),
          ),
          if (goals.isEmpty)
            EmptyState(
              icon: Icons.track_changes_rounded,
              title: 'Belum ada target tabungan',
              message:
                  'Yuk pasang target, misalnya beli laptop baru, dana darurat, atau buat keperluan kuliah.',
              actionLabel: 'Tambah target',
              onAction: () => _GoalSheet.show(context),
            )
          else
            for (var i = 0; i < goals.length; i++) ...[
              Builder(
                builder: (context) {
                  final g = goals[i];
                  final pct = g.targetAmount <= 0 ? 0.0 : (g.currentAmount / g.targetAmount) * 100;
                  final done = pct >= 100;
                  return Padding(
                    padding: EdgeInsets.only(bottom: i == goals.length - 1 ? 0 : 6),
                    child: AppCard(
                      backgroundColor: done ? AppColors.incomeSoft : null,
                      borderRadius: expressiveGroupRadius(
                        i,
                        goals.length,
                        outer: 28,
                        inner: 10,
                      ),
                      onTap: () => _GoalSheet.show(context, editGoal: g),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  g.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ),
                              StatusBadge(
                                label: Format.percent(pct),
                                color: done ? AppColors.income : AppColors.primary,
                                softColor: done ? AppColors.incomeSoft : AppColors.primarySoft,
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          LabeledProgress(
                            percent: pct,
                            color: done ? AppColors.income : AppColors.primary,
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Terkumpul',
                                      style: TextStyle(fontSize: 12, color: AppColors.textTertiary),
                                    ),
                                    Text(
                                      Format.rupiah(g.currentAmount),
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
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Target',
                                      style: TextStyle(fontSize: 12, color: AppColors.textTertiary),
                                    ),
                                    Text(
                                      Format.rupiah(g.targetAmount),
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
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  const Text(
                                    'Tenggat',
                                    style: TextStyle(fontSize: 12, color: AppColors.textTertiary),
                                  ),
                                  Text(
                                    g.targetDate != null ? Format.date(g.targetDate!) : '-',
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textPrimary,
                                      fontFeatures: AppTheme.tabularFigures,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
        ],
      ),
    );
  }
}

class _BudgetSheet extends ConsumerStatefulWidget {
  const _BudgetSheet({this.prefill});

  final List<BudgetRecommendation>? prefill;

  static Future<void> show(BuildContext context, {List<BudgetRecommendation>? prefill}) {
    return showExpressiveModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => _BudgetSheet(prefill: prefill),
    );
  }

  @override
  ConsumerState<_BudgetSheet> createState() => _BudgetSheetState();
}

class _BudgetSheetState extends ConsumerState<_BudgetSheet> {
  static const Map<String, String> _preferredNames = {
    'Food': 'Makan',
    'Transportation': 'Bus',
    'Education': 'Buku',
    'Bills': 'Internet',
    'Lifestyle': 'Entertainment',
    'Housing': 'Kos',
    'Others': 'Other',
  };

  static const Map<String, int> _preferredColorIndex = {
    'Food': 0,
    'Transportation': 1,
    'Education': 2,
    'Bills': 3,
    'Lifestyle': 4,
    'Housing': 5,
    'Others': 6,
  };

  final Map<int, TextEditingController> _controllers = {};
  bool _initialized = false;

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _initControllers(List<CategoryModel> expenseCats, List<BudgetModel> monthBudgets) {
    if (_initialized) return;
    _initialized = true;

    final byCat = {for (final b in monthBudgets) b.categoryId: b.amount};
    for (final c in expenseCats) {
      final existing = byCat[c.id];
      _controllers[c.id] = TextEditingController(text: existing != null ? '$existing' : '');
    }

    final prefill = widget.prefill;
    if (prefill != null) {
      for (final item in prefill) {
        final prefName = _preferredNames[item.label];
        final prefColor = _preferredColorIndex[item.label];
        final target = expenseCats.where((c) => c.name == prefName).firstOrNull ??
            (prefColor != null
                ? expenseCats.where((c) => c.colorIndex == prefColor).firstOrNull
                : null);
        if (target != null && _controllers.containsKey(target.id)) {
          _controllers[target.id]!.text = '${item.amount}';
        }
      }
    }
  }

  void _save(List<CategoryModel> expenseCats, List<BudgetModel> monthBudgets) {
    final userId = ref.read(currentUserIdProvider);
    if (userId == null) return;
    final repo = ref.read(budgetRepoProvider);
    final mk = Month.key(DateTime.now());
    final byCat = {for (final b in monthBudgets) b.categoryId: b};

    for (final c in expenseCats) {
      final raw = _controllers[c.id]?.text ?? '';
      final amount = Validators.parseAmountInt(raw);
      final existing = byCat[c.id];
      if (amount == null || amount <= 0) {
        if (existing != null) repo.delete(existing.id);
        continue;
      }
      repo.upsert(userId: userId, categoryId: c.id, monthKey: mk, amount: amount);
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Budget tersimpan.')),
    );
    Navigator.of(context).pop();
  }

  void _clearAll(List<BudgetModel> monthBudgets) {
    final repo = ref.read(budgetRepoProvider);
    for (final b in monthBudgets) {
      repo.delete(b.id);
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Semua budget bulan ini dihapus.')),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final expenseCats = ref.watch(expenseCategoriesProvider);
    final monthBudgets = ref.watch(monthBudgetsProvider);
    _initControllers(expenseCats, monthBudgets);

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.88),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            14,
            20,
            20 + MediaQuery.of(context).viewInsets.bottom,
          ),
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
                      'Budget ${Format.monthYear(DateTime.now())}',
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, color: AppColors.textTertiary),
                  ),
                ],
              ),
              const Text(
                'Atur jatah pengeluaran tiap kategori bulan ini. Kosongkan aja kalau kategori itu nggak perlu batas.',
                style: TextStyle(fontSize: 13.5, color: AppColors.textSecondary, height: 1.4),
              ),
              const SizedBox(height: 14),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: expenseCats.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (_, idx) {
                    final c = expenseCats[idx];
                    return Row(
                      children: [
                        CategoryAvatar(icon: c.icon, colorIndex: c.colorIndex, size: 36),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            c.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        SizedBox(
                          width: 142,
                          child: TextField(
                            controller: _controllers[c.id],
                            keyboardType: TextInputType.number,
                            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                            textAlign: TextAlign.right,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              fontFeatures: AppTheme.tabularFigures,
                            ),
                            decoration: const InputDecoration(
                              prefixText: 'Rp ',
                              hintText: '0',
                              contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => _save(expenseCats, monthBudgets),
                child: const Text('Simpan Budget'),
              ),
              if (monthBudgets.isNotEmpty) ...[
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => _clearAll(monthBudgets),
                  child: const Text('Hapus semua budget bulan ini'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _GoalSheet extends ConsumerStatefulWidget {
  const _GoalSheet({this.editGoal});

  final SavingsGoalModel? editGoal;

  static Future<void> show(BuildContext context, {SavingsGoalModel? editGoal}) {
    return showExpressiveModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => _GoalSheet(editGoal: editGoal),
    );
  }

  @override
  ConsumerState<_GoalSheet> createState() => _GoalSheetState();
}

class _GoalSheetState extends ConsumerState<_GoalSheet> {
  static const List<String> _goalPresets = [
    'HP',
    'Laptop',
    'Liburan',
    'Uang kuliah',
    'Dana darurat',
    'Motor',
    'Lainnya',
  ];

  late TextEditingController _nameCtrl;
  late TextEditingController _targetCtrl;
  late TextEditingController _currentCtrl;
  DateTime? _targetDate;
  String? _error;

  @override
  void initState() {
    super.initState();
    final edit = widget.editGoal;
    if (edit != null) {
      _nameCtrl = TextEditingController(text: edit.name);
      _targetCtrl = TextEditingController(text: '${edit.targetAmount}');
      _currentCtrl = TextEditingController(text: '${edit.currentAmount}');
      _targetDate = edit.targetDate;
    } else {
      _nameCtrl = TextEditingController();
      _targetCtrl = TextEditingController();
      _currentCtrl = TextEditingController();
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _targetCtrl.dispose();
    _currentCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _targetDate ?? DateTime(now.year, now.month + 3, now.day),
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 15),
    );
    if (picked != null) {
      setState(() => _targetDate = DateTime(picked.year, picked.month, picked.day, 12));
    }
  }

  void _save() {
    setState(() => _error = null);
    final nameErr = Validators.requiredField(_nameCtrl.text, 'Nama');
    if (nameErr != null) {
      setState(() => _error = nameErr);
      return;
    }
    final targetErr = Validators.amount(_targetCtrl.text);
    if (targetErr != null) {
      setState(() => _error = targetErr);
      return;
    }
    final userId = ref.read(currentUserIdProvider);
    if (userId == null) return;
    final targetAmount = Validators.parseAmountInt(_targetCtrl.text) ?? 0;
    final currentAmount = Validators.parseAmountInt(_currentCtrl.text) ?? 0;
    final repo = ref.read(financeRepoProvider);

    if (widget.editGoal != null) {
      repo.updateGoal(
        widget.editGoal!.id,
        name: _nameCtrl.text,
        targetAmount: targetAmount,
        currentAmount: currentAmount,
        targetDate: _targetDate,
      );
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Target diperbarui.')),
      );
    } else {
      repo.addGoal(
        userId,
        name: _nameCtrl.text,
        targetAmount: targetAmount,
        currentAmount: currentAmount,
        targetDate: _targetDate,
      );
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Target tabungan dibuat.')),
      );
    }
    Navigator.of(context).pop();
  }

  void _delete() {
    final edit = widget.editGoal;
    if (edit == null) return;
    ref.read(financeRepoProvider).deleteGoal(edit.id);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Target dihapus.')),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final edit = widget.editGoal;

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
                      edit != null ? 'Ubah Target Tabungan' : 'Target Tabungan Baru',
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                  if (edit != null)
                    IconButton(
                      onPressed: _delete,
                      icon: const Icon(Icons.delete_outline_rounded, color: AppColors.expense),
                      tooltip: 'Hapus target',
                    ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, color: AppColors.textTertiary),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _goalPresets.map((t) {
                  final selected = _nameCtrl.text == t;
                  return ChoiceChip(
                    label: Text(t),
                    selected: selected,
                    onSelected: (_) => setState(() => _nameCtrl.text = t),
                    selectedColor: AppColors.primarySoft,
                    labelStyle: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: selected ? AppColors.primary : AppColors.textSecondary,
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _nameCtrl,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Mau nabung buat apa?',
                  hintText: 'Misal: Beli Laptop',
                  prefixIcon: Icon(Icons.flag_outlined, size: 18),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _targetCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: const TextStyle(fontFeatures: AppTheme.tabularFigures),
                decoration: const InputDecoration(
                  labelText: 'Target dana (Rp)',
                  hintText: '8000000',
                  prefixIcon: Icon(Icons.savings_outlined, size: 18),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _currentCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: const TextStyle(fontFeatures: AppTheme.tabularFigures),
                decoration: const InputDecoration(
                  labelText: 'Sudah terkumpul (Rp)',
                  hintText: '0',
                  prefixIcon: Icon(Icons.trending_up_rounded, size: 18),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  FilledButton.tonalIcon(
                    onPressed: _pickDate,
                    icon: const Icon(Icons.calendar_today_rounded, size: 16),
                    label: Text(
                      _targetDate != null
                          ? 'Tenggat: ${Format.date(_targetDate!)}'
                          : 'Pilih tenggat (opsional)',
                    ),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 44),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                    ),
                  ),
                  if (_targetDate != null)
                    IconButton(
                      onPressed: () => setState(() => _targetDate = null),
                      icon: const Icon(Icons.clear_rounded, size: 18),
                      tooltip: 'Hapus tenggat',
                    ),
                ],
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
                child: Text(edit != null ? 'Simpan' : 'Buat Target'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
