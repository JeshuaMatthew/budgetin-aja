import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/expressive_motion.dart';
import '../../core/utils/format.dart';
import '../../core/utils/validators.dart';
import '../../core/utils/web_file_helper.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/expressive_shapes.dart';
import '../../data/app_database.dart';
import '../../data/providers.dart';
import '../../data/subscription_repository.dart';
import '../../domain/forecast.dart';
import '../../notifications/notification_service.dart';
import '../../state/dashboard_providers.dart';
import '../../state/notification_providers.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _budgetWarningEnabled = true;

  @override
  void initState() {
    super.initState();
    _loadNotificationPrefs();
  }

  Future<void> _loadNotificationPrefs() async {
    final warn = await NotificationService.isBudgetWarningEnabled();
    if (!mounted) return;
    setState(() => _budgetWarningEnabled = warn);
    ref.read(budgetWarningEnabledProvider.notifier).state = warn;
  }

  String _formatClock(int hour, int minute) =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  void _showIncomeDialog(AppUser user) {
    final ctrl = TextEditingController(text: '${user.monthlyIncome}');
    showExpressiveDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Pemasukan bulanan'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(
            labelText: 'Nominal per bulan (Rp)',
            prefixText: 'Rp ',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () {
              final val = Validators.parseAmountInt(ctrl.text);
              if (val == null || val <= 0) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Masukkan nominal pemasukan yang valid.')),
                );
                return;
              }
              ref.read(profileRepoProvider).setMonthlyIncome(user.id, val);
              Navigator.of(ctx).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Pemasukan bulanan diperbarui.')),
              );
            },
            style: ElevatedButton.styleFrom(minimumSize: const Size(96, 42)),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
  }

  void _showCategoriesSheet(AppUser user) {
    final nameCtrl = TextEditingController();
    var newType = CategoryType.expense;

    showExpressiveModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => Consumer(
        builder: (ctx, sheetRef, _) {
          final cats = sheetRef.watch(categoriesProvider);
          return StatefulBuilder(
            builder: (ctx, setSheetState) {
              return SafeArea(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.of(ctx).size.height * 0.85,
                  ),
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      20,
                      14,
                      20,
                      20 + MediaQuery.of(ctx).viewInsets.bottom,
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
                                  'Daftar Kategori',
                                  style: TextStyle(
                                    fontSize: 19,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textPrimary,
                                    letterSpacing: -0.3,
                                  ),
                                ),
                              ),
                              IconButton(
                                onPressed: () => Navigator.of(ctx).pop(),
                                icon: const Icon(Icons.close_rounded, color: AppColors.textTertiary),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: nameCtrl,
                                  decoration: const InputDecoration(
                                    hintText: 'Nama kategori baru...',
                                    contentPadding: EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 10,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              DropdownButton<String>(
                                value: newType,
                                items: const [
                                  DropdownMenuItem(
                                    value: CategoryType.expense,
                                    child: Text('Keluar'),
                                  ),
                                  DropdownMenuItem(
                                    value: CategoryType.income,
                                    child: Text('Masuk'),
                                  ),
                                ],
                                onChanged: (v) {
                                  if (v != null) setSheetState(() => newType = v);
                                },
                              ),
                              const SizedBox(width: 6),
                              FilledButton(
                                onPressed: () {
                                  final clean = nameCtrl.text.trim();
                                  if (clean.isEmpty) return;
                                  sheetRef.read(financeRepoProvider).addCategory(
                                        user.id,
                                        name: clean,
                                        type: newType,
                                      );
                                  nameCtrl.clear();
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('Kategori baru ditambahkan.')),
                                  );
                                },
                                child: const Text('Tambah'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'Pengeluaran',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: cats
                                .where((c) => c.type == CategoryType.expense)
                                .map(
                                  (c) => Chip(
                                    label: Text(c.name),
                                    backgroundColor: AppColors.background,
                                  ),
                                )
                                .toList(),
                          ),
                          const SizedBox(height: 14),
                          const Text(
                            'Pemasukan',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: cats
                                .where((c) => c.type == CategoryType.income)
                                .map(
                                  (c) => Chip(
                                    label: Text(c.name),
                                    backgroundColor: AppColors.incomeSoft,
                                  ),
                                )
                                .toList(),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  void _showNotificationsSheet(AppUser user) {
    showExpressiveModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => Consumer(
        builder: (ctx, sheetRef, _) {
          final latestUser = sheetRef.watch(currentUserProvider) ?? user;
          final activeHour = latestUser.reminderHour;
          final activeMinute = latestUser.reminderMinute;
          final perm = WebFileHelper.browserNotificationPermission;

          return StatefulBuilder(
            builder: (ctx, setSheetState) => SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SheetHandle(),
                    const SizedBox(height: 12),
                    const Text(
                      'Pengaturan Notifikasi',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 12),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Pengingat catat harian',
                        style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        latestUser.dailyReminder
                            ? 'Dijadwalkan setiap hari pukul ${_formatClock(activeHour, activeMinute)}'
                            : 'Tampilkan ringkasan pengingat pencatatan harian',
                        style: const TextStyle(fontSize: 12),
                      ),
                      value: latestUser.dailyReminder,
                      onChanged: (v) {
                        sheetRef.read(profileRepoProvider).setDailyReminder(
                              latestUser.id,
                              v,
                              reminderHour: activeHour,
                              reminderMinute: activeMinute,
                            );
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Pengaturan pengingat disimpan.')),
                        );
                      },
                    ),
                    if (latestUser.dailyReminder)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Jam pengingat: ${_formatClock(activeHour, activeMinute)}',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: () async {
                                final picked = await showTimePicker(
                                  context: ctx,
                                  initialTime: TimeOfDay(
                                    hour: activeHour,
                                    minute: activeMinute,
                                  ),
                                );
                                if (picked == null) return;
                                await NotificationService.setReminderTime(
                                  picked.hour,
                                  picked.minute,
                                );
                                sheetRef.read(profileRepoProvider).setDailyReminder(
                                      latestUser.id,
                                      true,
                                      reminderHour: picked.hour,
                                      reminderMinute: picked.minute,
                                    );
                                if (!ctx.mounted) return;
                                setSheetState(() {});
                              },
                              icon: const Icon(Icons.schedule, size: 16),
                              label: const Text('Ubah Jam'),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 36),
                                padding: const EdgeInsets.symmetric(horizontal: 12),
                              ),
                            ),
                          ],
                        ),
                      ),
                    const Divider(),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Peringatan batas budget',
                        style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                      ),
                      subtitle: const Text(
                        'Beritahu saat pemakaian kategori mendekati 85%',
                        style: TextStyle(fontSize: 12),
                      ),
                      value: _budgetWarningEnabled,
                      onChanged: (v) async {
                        setSheetState(() => _budgetWarningEnabled = v);
                        setState(() => _budgetWarningEnabled = v);
                        sheetRef.read(budgetWarningEnabledProvider.notifier).state = v;
                        await NotificationService.setBudgetWarningEnabled(v);
                      },
                    ),
                    if (WebFileHelper.supportsBrowserNotifications) ...[
                      const Divider(),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Notifikasi Browser',
                          style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          perm == 'granted'
                              ? 'Aktif untuk status langganan & admin'
                              : perm == 'denied'
                                  ? 'Izin notifikasi diblokir browser'
                                  : 'Aktifkan notifikasi pembaruan akun',
                          style: const TextStyle(fontSize: 12),
                        ),
                        trailing: OutlinedButton(
                          onPressed: perm == 'granted'
                              ? null
                              : () async {
                                  await WebFileHelper.requestBrowserNotificationPermission();
                                  setSheetState(() {});
                                },
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 36),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                          ),
                          child: Text(perm == 'granted' ? 'Aktif' : 'Izinkan'),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  void _showPrivacyDialog(AppUser user) {
    final hasCloud =
        SubscriptionRepository.hasPremiumAccess(user) && user.isFirebaseBacked;
    showExpressiveDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Privasi & Penyimpanan Data'),
        content: Text(
          hasCloud
              ? 'Catatan transaksi, dompet, dan budgetmu tersinkron otomatis di Cloud sehingga aman dan bisa dibuka dari HP lain. Data cuma bisa diakses oleh akunmu sendiri.\n\nFoto struk belanja tetap disimpan di HP-mu dan rekaman suara langsung dihapus setelah selesai dicatat.'
              : 'Di akun Gratis, semua catatan transaksi, dompet, dan budget disimpan langsung di HP ini. Kamu bisa coba gratis 7 hari atau pakai Premium kalau mau data otomatis tersimpan di Cloud.\n\nFoto struk tetap aman di HP-mu dan rekaman suara nggak pernah disimpan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  void _showChangePasswordDialog(AppUser user) {
    final oldCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    String? err;

    showExpressiveDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: const Text('Ganti Kata Sandi'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: oldCtrl,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Kata sandi lama'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: newCtrl,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Kata sandi baru (min. 6 karakter)'),
              ),
              if (err != null) ...[
                const SizedBox(height: 10),
                Text(
                  err!,
                  style: const TextStyle(fontSize: 12.5, color: AppColors.expense),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () async {
                try {
                  await ref.read(authRepoProvider).changePassword(
                        userId: user.id,
                        oldPassword: oldCtrl.text,
                        newPassword: newCtrl.text,
                      );
                  if (!ctx.mounted) return;
                  Navigator.of(ctx).pop();
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Kata sandi berhasil diperbarui.')),
                  );
                } catch (e) {
                  setDlgState(() => err = e.toString().replaceFirst('Exception: ', ''));
                }
              },
              style: FilledButton.styleFrom(minimumSize: const Size(120, 42)),
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmLogout() {
    showExpressiveDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar dari akun?'),
        content: const Text(
          'Kamu perlu masuk kembali dengan email dan password untuk mengakses catatan ini.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.of(ctx).pop();
              await ref.read(firebaseSyncProvider.notifier).signOut();
              await ref.read(authRepoProvider).clearSession();
              ref.read(currentUserIdProvider.notifier).state = null;
              if (mounted) context.go('/auth');
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.expense,
              minimumSize: const Size(96, 42),
            ),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = ref.watch(currentUserProvider);
    final dashboard = ref.watch(dashboardProvider);
    final categories = ref.watch(categoriesProvider);
    final cloud = ref.watch(firebaseSyncProvider);

    if (currentUser == null || dashboard == null) {
      return const Center(child: ExpressiveLoadingIndicator());
    }

    final hasCloudAccess = SubscriptionRepository.hasPremiumAccess(currentUser);
    final canOpenAdmin = !cloud.isSignedIn || cloud.isFirebaseAdmin;

    final tier = SubscriptionRepository.effectiveTier(currentUser);
    final parts = currentUser.name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    final initials = parts.take(2).map((p) => p[0].toUpperCase()).join();

    final forecastColor = dashboard.forecast.status == HealthStatus.safe
        ? AppColors.safe
        : dashboard.forecast.status == HealthStatus.attention
            ? AppColors.warning
            : AppColors.risk;

    final remainingQuota = SubscriptionRepository.remainingQuotaToday(currentUser);
    final limitQuota = SubscriptionRepository.dailyQuotaLimit(currentUser);
    final profileMeta = [
      if (currentUser.status != null && currentUser.status!.isNotEmpty) currentUser.status!,
      tier.label,
    ].join(' · ');

    return Scaffold(
      backgroundColor: AppColors.background,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          const PageHeader(title: 'Profil'),
          const SizedBox(height: 8),
          AppCard(
            onTap: () => context.push('/subscription'),
            child: Row(
              children: [
                SizedBox(
                  width: 64,
                  height: 64,
                  child: Material(
                    color: Colors.transparent,
                    shape: const ScallopedShapeBorder(lobes: 8, depth: 0.095),
                    clipBehavior: Clip.antiAlias,
                    child: Ink(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [AppColors.primary, AppColors.tertiary],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                      child: Center(
                        child: Text(
                          initials.isNotEmpty ? initials : 'BA',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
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
                        currentUser.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 17.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        currentUser.email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              profileMeta,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: tier == SubscriptionTier.premium
                                    ? AppColors.income
                                    : AppColors.primary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 16,
                            color: tier == SubscriptionTier.premium
                                ? AppColors.income
                                : AppColors.primary,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          AppCard(
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Uang masuk per bulan',
                        style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        Format.rupiah(currentUser.monthlyIncome),
                        style: const TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                          fontFeatures: AppTheme.tabularFigures,
                        ),
                      ),
                    ],
                  ),
                ),
                FilledButton.tonal(
                  onPressed: () => _showIncomeDialog(currentUser),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 42),
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                  ),
                  child: Text(currentUser.monthlyIncome > 0 ? 'Ubah' : 'Atur'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Ringkasan bulan ini',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 6),
                KeyValueRow(label: 'Total saldo', value: Format.rupiah(dashboard.balance)),
                KeyValueRow(
                  label: 'Jatah harian',
                  value: Format.rupiah(dashboard.forecast.dailyLimit),
                ),
                KeyValueRow(
                  label: 'Kondisi dana',
                  value: dashboard.forecast.status.label,
                  valueColor: forecastColor,
                ),
              ],
            ),
          ),
          const SectionHeader(title: 'Kelola'),
          ...() {
            final manageItems = [
              (
                icon: Icons.account_balance_wallet_outlined,
                title: 'Dompet & Rekening',
                subtitle: '${dashboard.accountCount} dompet aktif',
                onTap: () => context.push('/transactions/accounts'),
              ),
              (
                icon: Icons.label_outlined,
                title: 'Kategori',
                subtitle: '${categories.length} kategori keluar & masuk',
                onTap: () => _showCategoriesSheet(currentUser),
              ),
              (
                icon: Icons.track_changes_outlined,
                title: 'Budget & Tabungan',
                subtitle: 'Atur batas pengeluaran & target',
                onTap: () => context.go('/budget'),
              ),
              (
                icon: Icons.notifications_outlined,
                title: 'Notifikasi',
                subtitle: currentUser.dailyReminder
                    ? 'Pengingat harian jam ${_formatClock(currentUser.reminderHour, currentUser.reminderMinute)}'
                    : 'Pengingat harian mati',
                onTap: () => _showNotificationsSheet(currentUser),
              ),
              (
                icon: Icons.sync_rounded,
                title: 'Hubungkan Bank & E-Wallet',
                subtitle: 'Baca notifikasi bayar & impor mutasi',
                onTap: () => context.push('/sync'),
              ),
              (
                icon: Icons.workspace_premium_outlined,
                title: 'Paket & Kuota',
                subtitle: '${tier.label} · Sisa kuota $remainingQuota/$limitQuota',
                onTap: () => context.push('/subscription'),
              ),
              if (canOpenAdmin)
                (
                  icon: Icons.verified_user_outlined,
                  title: 'Verifikasi Pembayaran',
                  subtitle: 'Cek bukti transfer pengguna',
                  onTap: () => context.push('/admin'),
                ),
            ];
            return [
              for (var i = 0; i < manageItems.length; i++) ...[
                if (i > 0) const SizedBox(height: 4),
                AppCard(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                  borderRadius: expressiveGroupRadius(
                    i,
                    manageItems.length,
                    outer: 24,
                    inner: 8,
                  ),
                  child: _MenuRow(
                    icon: manageItems[i].icon,
                    title: manageItems[i].title,
                    subtitle: manageItems[i].subtitle,
                    onTap: manageItems[i].onTap,
                  ),
                ),
              ],
            ];
          }(),
          const SectionHeader(title: 'Pengaturan & Data'),
          ...() {
            final settingsItems = [
              (
                icon: hasCloudAccess && currentUser.isFirebaseBacked
                    ? Icons.cloud_done_outlined
                    : Icons.smartphone_outlined,
                title: 'Penyimpanan Data',
                subtitle: hasCloudAccess && currentUser.isFirebaseBacked
                    ? (cloud.syncing
                        ? 'Lagi menyinkronkan ke Cloud...'
                        : 'Tersinkron di Cloud (Singapura) · Ketuk untuk perbarui')
                    : hasCloudAccess
                        ? 'Tersimpan di HP (Masuk Google buat aktifkan Cloud)'
                        : 'Tersimpan aman di HP ini',
                danger: false,
                trailing: cloud.syncing
                    ? const ExpressiveLoadingIndicator(size: 26)
                    : null as Widget?,
                onTap: () async {
                  if (hasCloudAccess && currentUser.isFirebaseBacked) {
                    await ref.read(firebaseSyncProvider.notifier).syncCurrentUserToCloud();
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Catatan berhasil disinkronkan ke Cloud.'),
                      ),
                    );
                  } else {
                    context.push('/subscription');
                  }
                },
              ),
              (
                icon: Icons.shield_outlined,
                title: 'Privasi & Keamanan',
                subtitle: hasCloudAccess && currentUser.isFirebaseBacked
                    ? 'Tersinkron otomatis di Cloud'
                    : 'Tersimpan aman di HP ini',
                danger: false,
                trailing: null as Widget?,
                onTap: () => _showPrivacyDialog(currentUser),
              ),
              (
                icon: Icons.key_outlined,
                title: 'Ganti Kata Sandi',
                subtitle: 'Perbarui kata sandi akunmu',
                danger: false,
                trailing: null as Widget?,
                onTap: () => _showChangePasswordDialog(currentUser),
              ),
              (
                icon: Icons.logout_rounded,
                title: 'Keluar',
                subtitle: null as String?,
                danger: true,
                trailing: null as Widget?,
                onTap: _confirmLogout,
              ),
            ];
            return [
              for (var i = 0; i < settingsItems.length; i++) ...[
                if (i > 0) const SizedBox(height: 4),
                AppCard(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                  borderRadius: expressiveGroupRadius(
                    i,
                    settingsItems.length,
                    outer: 24,
                    inner: 8,
                  ),
                  child: _MenuRow(
                    icon: settingsItems[i].icon,
                    title: settingsItems[i].title,
                    subtitle: settingsItems[i].subtitle,
                    danger: settingsItems[i].danger,
                    trailing: settingsItems[i].trailing,
                    onTap: settingsItems[i].onTap,
                  ),
                ),
              ],
            ];
          }(),
        ],
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.icon,
    required this.title,
    this.subtitle,
    required this.onTap,
    this.danger = false,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  final bool danger;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: danger ? AppColors.expenseSoft : AppColors.primarySoft,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(
          icon,
          size: 19,
          color: danger ? AppColors.expense : AppColors.primary,
        ),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 14.5,
          fontWeight: FontWeight.w600,
          color: danger ? AppColors.expense : AppColors.textPrimary,
        ),
      ),
      subtitle: subtitle != null
          ? Text(
              subtitle!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: AppColors.textTertiary),
            )
          : null,
      trailing: trailing ??
          const Icon(Icons.chevron_right, size: 18, color: AppColors.textTertiary),
    );
  }
}
