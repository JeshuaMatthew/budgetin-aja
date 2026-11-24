import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/format.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/transaction_tiles.dart';
import '../../data/app_database.dart';
import '../../data/providers.dart';
import '../../data/subscription_repository.dart';
import '../../domain/forecast.dart';
import '../../state/dashboard_providers.dart';
import '../../state/notification_providers.dart';
import '../accounts/accounts_screen.dart';

final StreamProvider<User> profileUserProvider = StreamProvider<User>((
  Ref ref,
) {
  final int? userId = ref.watch(currentUserProvider);
  if (userId == null) return const Stream<User>.empty();
  return ref.watch(profileRepositoryProvider).watchUser(userId);
});

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<User> userAsync = ref.watch(profileUserProvider);
    final AsyncValue<DashboardData?> dash = ref.watch(dashboardProvider);
    final User? user = userAsync.valueOrNull;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 32),
          children: [
            const PageHeader(
              title: 'Profil',
              subtitle: 'Akun, kategori, dan pengaturanmu.',
            ),
            const SizedBox(height: 12),

            AppCard(
              child: user == null
                  ? const Center(child: CircularProgressIndicator())
                  : Row(
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: const BoxDecoration(
                            color: AppColors.primarySoft,
                            shape: BoxShape.circle,
                          ),
                          child: Center(
                            child: Text(
                              user.name.isNotEmpty
                                  ? user.name[0].toUpperCase()
                                  : '?',
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                user.name,
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              const SizedBox(height: 3),
                              Text(
                                user.email,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              if (user.status != null) ...[
                                const SizedBox(height: 8),
                                StatusBadge(
                                  label: user.status!,
                                  color: AppColors.primary,
                                  softColor: AppColors.primarySoft,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
            ),

            if (user != null) ...[
              const SizedBox(height: 12),
              AppCard(
                child: Row(
                  children: [
                    const Icon(
                      Icons.payments_outlined,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Pemasukan bulanan',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          Text(
                            Format.rupiah(user.monthlyIncome),
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: () => _editIncome(context, ref, user),
                      child: Text(user.monthlyIncome > 0 ? 'Ubah' : 'Atur'),
                    ),
                  ],
                ),
              ),
            ],

            if (dash.valueOrNull != null) ...[
              const SectionHeader(title: 'Ringkasan keuangan'),
              AppCard(
                child: Column(
                  children: [
                    KeyValueRow(
                      label: 'Total saldo',
                      value: Format.rupiah(dash.valueOrNull!.balance),
                    ),
                    const Divider(),
                    KeyValueRow(
                      label: 'Batas harian',
                      value: Format.rupiah(
                        dash.valueOrNull!.forecast.dailyLimit,
                      ),
                      valueColor: AppColors.primary,
                    ),
                    const Divider(),
                    KeyValueRow(
                      label: 'Status forecast',
                      value: dash.valueOrNull!.forecast.status.label,
                      valueColor: switch (dash.valueOrNull!.forecast.status) {
                        HealthStatus.safe => AppColors.safe,
                        HealthStatus.attention => AppColors.warning,
                        HealthStatus.risk => AppColors.risk,
                      },
                      trailing: Icon(
                        dash.valueOrNull!.forecast.status == HealthStatus.risk
                            ? Icons.error_outline
                            : dash.valueOrNull!.forecast.status ==
                                    HealthStatus.attention
                                ? Icons.info_outline
                                : Icons.check_circle_outline,
                        size: 16,
                        color: switch (dash.valueOrNull!.forecast.status) {
                          HealthStatus.safe => AppColors.safe,
                          HealthStatus.attention => AppColors.warning,
                          HealthStatus.risk => AppColors.risk,
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SectionHeader(title: 'Kelola'),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: <Widget>[
                  _MenuTile(
                    icon: Icons.account_balance_wallet_outlined,
                    title: 'Akun & Wallet',
                    subtitle: 'Tunai, bank, e-wallet',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const AccountsScreen(),
                      ),
                    ),
                  ),
                  const Divider(indent: 16, endIndent: 16),
                  _MenuTile(
                    icon: Icons.category_outlined,
                    title: 'Kategori',
                    subtitle:
                        '${(ref.watch(categoriesProvider).valueOrNull ?? const <Category>[]).length} kategori aktif',
                    onTap: () => _showCategories(context, ref),
                  ),
                  const Divider(indent: 16, endIndent: 16),
                  _MenuTile(
                    icon: Icons.savings_outlined,
                    title: 'Target tabungan',
                    subtitle: 'Lihat dan atur goal',
                    onTap: () => context.go('/budget'),
                  ),
                  const Divider(indent: 16, endIndent: 16),
                  _MenuTile(
                    icon: Icons.notifications_outlined,
                    title: 'Notifikasi',
                    subtitle: 'Pengingat harian & peringatan budget',
                    onTap: () => _showNotifications(context, ref, user),
                  ),
                  const Divider(indent: 16, endIndent: 16),
                  _MenuTile(
                    icon: Icons.sync_rounded,
                    title: 'Sinkronisasi E-Wallet & Bank',
                    subtitle: 'Deteksi notifikasi & impor mutasi',
                    onTap: () => context.push('/sync'),
                  ),
                  const Divider(indent: 16, endIndent: 16),
                  _MenuTile(
                    icon: Icons.workspace_premium_outlined,
                    title: 'Langganan & Kuota AI',
                    subtitle: user == null
                        ? 'Uji coba 7 hari & upload bukti bayar'
                        : '${SubscriptionRepository.effectiveTier(user).label} · Kuota AI ${SubscriptionRepository.remainingQuotaToday(user)}/${SubscriptionRepository.dailyQuotaLimit(user)}',
                    onTap: () => context.push('/subscription'),
                  ),
                  const Divider(indent: 16, endIndent: 16),
                  _MenuTile(
                    icon: Icons.admin_panel_settings_outlined,
                    title: 'Panel Verifikasi Admin (Lokal)',
                    subtitle: 'Antrean bukti bayar, log audit & KPI konversi',
                    onTap: () => context.push('/admin'),
                  ),
                ],
              ),
            ),

            const SectionHeader(title: 'Aplikasi'),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: <Widget>[
                  _MenuTile(
                    icon: Icons.privacy_tip_outlined,
                    title: 'Privasi & data',
                    subtitle: 'Semua data tersimpan di perangkat',
                    onTap: () => _showPrivacy(context),
                  ),
                  const Divider(indent: 16, endIndent: 16),
                  _MenuTile(
                    icon: Icons.lock_outline,
                    title: 'Ganti password',
                    onTap: () => _changePassword(context, ref),
                  ),
                  const Divider(indent: 16, endIndent: 16),
                  _MenuTile(
                    icon: Icons.logout_rounded,
                    title: 'Keluar',
                    destructive: true,
                    onTap: () => _logout(context, ref),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),
            Center(
              child: Text(
                'Budgetin Aja v1.0.0\nCatat · Pahami · Atur · Evaluasi',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _editIncome(
    BuildContext context,
    WidgetRef ref,
    User user,
  ) async {
    final TextEditingController controller = TextEditingController(
      text: Format.number(user.monthlyIncome),
    );
    final int? value = await showDialog<int>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Pemasukan bulanan'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(hintText: 'Rp2.000.000'),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(ctx, Validators.parseInt(controller.text)),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (value == null) return;
    await ref.read(profileRepositoryProvider).setMonthlyIncome(user.id, value);
    ref.invalidate(dashboardProvider);
  }

  void _showCategories(BuildContext context, WidgetRef ref) {
    final List<Category> cats =
        ref.read(categoriesProvider).valueOrNull ?? const <Category>[];
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (BuildContext ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        builder: (BuildContext ctx, ScrollController sc) => ListView(
          controller: sc,
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            Text('Kategori', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 6),
            Text(
              'Kategori bawaan mengikuti struktur PRD. Kamu bisa menambah '
              'kategori sendiri.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            for (final CategoryType type in CategoryType.values) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: 8, top: 8),
                child: Text(
                  type == CategoryType.expense ? 'Pengeluaran' : 'Pemasukan',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: AppColors.textTertiary,
                  ),
                ),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: cats
                    .where((Category c) => c.type == type.value)
                    .map(
                      (Category c) => Chip(
                        avatar: CategoryAvatar(
                          icon: c.icon,
                          colorIndex: c.colorIndex,
                          size: 24,
                        ),
                        label: Text(c.name),
                      ),
                    )
                    .toList(),
              ),
            ],
            const SizedBox(height: 20),
            FilledButton.tonalIcon(
              onPressed: () async {
                Navigator.pop(ctx);
                await _addCategory(context, ref);
              },
              icon: const Icon(Icons.add),
              label: const Text('Tambah kategori'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _addCategory(BuildContext context, WidgetRef ref) async {
    final TextEditingController name = TextEditingController();
    CategoryType type = CategoryType.expense;
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, void Function(void Function()) set) =>
            AlertDialog(
          title: const Text('Kategori baru'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: name,
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'Nama kategori',
                ),
              ),
              const SizedBox(height: 14),
              SegmentedChoice<CategoryType>(
                value: type,
                options: const <(CategoryType, String)>[
                  (CategoryType.expense, 'Pengeluaran'),
                  (CategoryType.income, 'Pemasukan'),
                ],
                onChanged: (CategoryType v) => set(() => type = v),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Tambah'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    if (name.text.trim().isEmpty) return;
    final int? userId = ref.read(currentUserProvider);
    if (userId == null) return;
    await ref
        .read(financeRepositoryProvider)
        .addCategory(userId, name: name.text.trim(), type: type);
  }

  void _showNotifications(BuildContext context, WidgetRef ref, User? user) {
    bool reminder = user?.dailyReminder ?? true;
    bool budgetWarning = true;
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, void Function(void Function()) set) =>
            Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Notifikasi',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 6),
              Text(
                'Pengingat membantu kamu membiasakan mencatat transaksi '
                'setiap hari.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Pengingat harian mencatat'),
                subtitle: const Text('Setiap malam pukul 20.00'),
                value: reminder,
                onChanged: (bool v) {
                  set(() => reminder = v);
                  ref
                      .read(notificationControllerProvider)
                      .setDailyReminder(v);
                },
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Peringatan budget'),
                subtitle: const Text(
                  'Ketika suatu kategori mencapai 85% budgetnya',
                ),
                value: budgetWarning,
                onChanged: (bool v) => set(() => budgetWarning = v),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Selesai'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showPrivacy(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Privasi & data'),
        content: const Text(
          'Semua data keuanganmu — transaksi, akun, budget, dan profil — '
          'disimpan hanya di perangkat ini. Tidak ada data yang dikirim ke '
          'server.\n\nJika kamu menghapus aplikasi, semua data ikut terhapus.',
        ),
        actions: <Widget>[
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Mengerti'),
          ),
        ],
      ),
    );
  }

  Future<void> _changePassword(BuildContext context, WidgetRef ref) async {
    final TextEditingController oldP = TextEditingController();
    final TextEditingController newP = TextEditingController();
    String? error;
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, void Function(void Function()) set) =>
            AlertDialog(
          title: const Text('Ganti password'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: oldP,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Password lama',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: newP,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Password baru (min. 6 karakter)',
                ),
              ),
              if (error != null) ...[
                const SizedBox(height: 10),
                Text(
                  error!,
                  style: const TextStyle(
                    color: AppColors.expense,
                    fontSize: 13,
                  ),
                ),
              ],
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () async {
                final int? userId = ref.read(currentUserProvider);
                if (userId == null) return;
                try {
                  await ref.read(authRepositoryProvider).changePassword(
                        userId: userId,
                        oldPassword: oldP.text,
                        newPassword: newP.text,
                      );
                  if (ctx.mounted) Navigator.pop(ctx, true);
                } catch (e) {
                  set(() => error = e.toString());
                }
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
    if (ok == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password berhasil diganti.')),
      );
    }
  }

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Keluar dari akun?'),
        content: const Text('Data kamu tetap tersimpan di perangkat ini.'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(authRepositoryProvider).clearSession();
    ref.read(currentUserProvider.notifier).setId(null);
    if (context.mounted) context.go('/auth');
  }
}

class _MenuTile extends StatelessWidget {
  const _MenuTile({
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.destructive = false,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      leading: Icon(
        icon,
        color: destructive ? AppColors.expense : AppColors.textSecondary,
      ),
      title: Text(
        title,
        style: TextStyle(
          fontWeight: FontWeight.w600,
          color: destructive ? AppColors.expense : AppColors.textPrimary,
        ),
      ),
      subtitle: subtitle == null
          ? null
          : Text(
              subtitle!,
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.textTertiary,
              ),
            ),
      trailing: destructive
          ? null
          : const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.textTertiary,
            ),
    );
  }
}
