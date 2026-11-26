import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/expressive_motion.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/proof_preview_card.dart';
import '../../data/app_database.dart';
import '../../data/providers.dart';

enum _AdminTab { pending, approved, rejected, logs }

class AdminScreen extends ConsumerStatefulWidget {
  const AdminScreen({super.key});

  @override
  ConsumerState<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends ConsumerState<AdminScreen> {
  _AdminTab _tab = _AdminTab.pending;
  bool _busy = false;

  Future<void> _approve(PaymentSubmissionModel sub) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final cloud = ref.read(firebaseSyncProvider);
      if (cloud.isSignedIn && cloud.isFirebaseAdmin) {
        final adminLabel = cloud.firebaseUser?.email.isNotEmpty == true
            ? cloud.firebaseUser!.email
            : 'Admin Cloud';
        await ref.read(firebaseSyncProvider.notifier).adminApproveSubmission(sub, adminLabel);
      } else {
        ref.read(subscriptionRepoProvider).approveSubmission(sub.id);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Pengajuan ${sub.userName} disetujui & Premium aktif.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showRejectDialog(PaymentSubmissionModel sub) {
    final reasonCtrl = TextEditingController(
      text: 'Nominal atau bukti transfer tidak sesuai, silakan unggah ulang.',
    );
    showExpressiveDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tolak Bukti Pembayaran'),
        content: TextField(
          controller: reasonCtrl,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'Alasan penolakan'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () async {
              final reason = reasonCtrl.text;
              Navigator.of(ctx).pop();
              if (_busy) return;
              setState(() => _busy = true);
              try {
                final cloud = ref.read(firebaseSyncProvider);
                if (cloud.isSignedIn && cloud.isFirebaseAdmin) {
                  final adminLabel = cloud.firebaseUser?.email.isNotEmpty == true
                      ? cloud.firebaseUser!.email
                      : 'Admin Cloud';
                  await ref
                      .read(firebaseSyncProvider.notifier)
                      .adminRejectSubmission(sub, reason, adminLabel);
                } else {
                  ref.read(subscriptionRepoProvider).rejectSubmission(sub.id, reason);
                }
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Pengajuan ${sub.userName} ditolak.')),
                );
              } catch (e) {
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
                );
              } finally {
                if (mounted) setState(() => _busy = false);
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.expense,
              minimumSize: const Size(120, 42),
            ),
            child: const Text('Konfirmasi Tolak'),
          ),
        ],
      ),
    );
  }

  void _showAddAdminDialog() {
    final uidCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final labelCtrl = TextEditingController(text: 'Tim Admin Budgetin Aja');

    showExpressiveDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tambah Admin Baru'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: uidCtrl,
              decoration: const InputDecoration(
                labelText: 'ID Akun (UID)',
                hintText: 'Salin ID akun yang mau dijadikan admin',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: emailCtrl,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Email Google',
                hintText: 'admin@kampus.ac.id',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: labelCtrl,
              decoration: const InputDecoration(labelText: 'Nama / Peran'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () async {
              final uid = uidCtrl.text.trim();
              final email = emailCtrl.text.trim();
              final label = labelCtrl.text.trim();
              if (uid.isEmpty || email.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('ID Akun dan Email wajib diisi.')),
                );
                return;
              }
              Navigator.of(ctx).pop();
              try {
                await ref.read(firebaseSyncProvider.notifier).adminRegisterAdminUid(
                      uid: uid,
                      email: email,
                      label: label.isEmpty ? 'Admin Keuangan' : label,
                    );
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Admin $email berhasil didaftarkan.')),
                );
              } catch (e) {
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
                );
              }
            },
            style: FilledButton.styleFrom(minimumSize: const Size(120, 42)),
            child: const Text('Simpan Admin'),
          ),
        ],
      ),
    );
  }

  Widget _buildSubmissionList(List<PaymentSubmissionModel> items, String emptyMsg) {
    if (items.isEmpty) {
      return AppCard(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Center(
            child: Text(
              emptyMsg,
              style: const TextStyle(fontSize: 13.5, color: AppColors.textTertiary),
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        for (final sub in items) ...[
          Builder(
            builder: (context) {
              final status = PaymentStatus.fromCode(sub.status);
              final badgeColor = status == PaymentStatus.approved
                  ? AppColors.income
                  : status == PaymentStatus.rejected
                      ? AppColors.risk
                      : AppColors.warning;
              final badgeSoft = status == PaymentStatus.approved
                  ? AppColors.incomeSoft
                  : status == PaymentStatus.rejected
                      ? AppColors.riskSoft
                      : AppColors.warningSoft;

              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  sub.userName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                Text(
                                  sub.userEmail,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          StatusBadge(
                            label: status.label,
                            color: badgeColor,
                            softColor: badgeSoft,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            KeyValueRow(
                              label: 'Paket & Nominal',
                              value: '${sub.planLabel} (${Format.rupiah(sub.amount)})',
                            ),
                            KeyValueRow(label: 'Metode', value: sub.paymentMethod),
                            KeyValueRow(
                              label: 'Dikirim',
                              value:
                                  '${Format.date(sub.submittedAt)} ${Format.time(sub.submittedAt)}',
                            ),
                            if (sub.note != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                'Catatan: ${sub.note}',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                            if (sub.rejectionReason != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                'Alasan penolakan: ${sub.rejectionReason}',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: AppColors.expense,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      ProofImagePreview(
                        proofDataUrl: sub.proofImageDataUrl,
                        fileName: sub.proofFileName,
                        height: 150,
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          FilledButton.tonalIcon(
                            onPressed: () => ZoomableProofDialog.show(
                              context,
                              proofDataUrl: sub.proofImageDataUrl,
                              fileName: sub.proofFileName,
                              title: 'Bukti: ${sub.userName}',
                            ),
                            icon: const Icon(Icons.zoom_in_rounded, size: 17),
                            label: const Text('Lihat Bukti'),
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 42),
                              padding: const EdgeInsets.symmetric(horizontal: 14),
                            ),
                          ),
                          if (status == PaymentStatus.pending) ...[
                            FilledButton.tonalIcon(
                              onPressed: _busy ? null : () => _showRejectDialog(sub),
                              icon: const Icon(Icons.cancel_outlined, size: 17),
                              label: const Text('Tolak'),
                              style: FilledButton.styleFrom(
                                foregroundColor: AppColors.expense,
                                backgroundColor: AppColors.expenseSoft,
                                minimumSize: const Size(0, 42),
                                padding: const EdgeInsets.symmetric(horizontal: 14),
                              ),
                            ),
                            FilledButton.icon(
                              onPressed: _busy ? null : () => _approve(sub),
                              icon: const Icon(Icons.check_circle_outline_rounded, size: 17),
                              label: const Text('Setujui & Aktifkan'),
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.income,
                                minimumSize: const Size(0, 42),
                                padding: const EdgeInsets.symmetric(horizontal: 16),
                              ),
                            ),
                          ],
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
    );
  }

  @override
  Widget build(BuildContext context) {
    final cloud = ref.watch(firebaseSyncProvider);

    // Role enforcement: signed-in Firebase non-admin users cannot access Admin actions
    if (cloud.isSignedIn && !cloud.isFirebaseAdmin) {
      final fbUser = cloud.firebaseUser;
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: const Text('Verifikasi Pembayaran'),
          leading: IconButton(
            onPressed: () => context.pop(),
            icon: const Icon(Icons.arrow_back_rounded),
          ),
        ),
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: AppCard(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Icon(Icons.lock_outline_rounded, size: 44, color: AppColors.risk),
                    const SizedBox(height: 12),
                    const Text(
                      'Halaman Khusus Admin',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Halaman ini cuma bisa diakses oleh admin yang terdaftar untuk mengecek antrean bukti transfer dari pengguna.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13.5,
                        color: AppColors.textSecondary,
                        height: 1.45,
                      ),
                    ),
                    if (fbUser != null) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Email: ${fbUser.email}',
                              style: const TextStyle(fontSize: 13, color: AppColors.textPrimary),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'ID Akun: ${fbUser.uid}',
                              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                            ),
                            const SizedBox(height: 10),
                            FilledButton.tonalIcon(
                              onPressed: () async {
                                await Clipboard.setData(ClipboardData(text: fbUser.uid));
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('ID akun disalin ke clipboard.')),
                                );
                              },
                              icon: const Icon(Icons.copy_rounded, size: 15),
                              label: const Text('Salin ID Akun'),
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(0, 40),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    final allSubmissions = ref.watch(allSubmissionsProvider);
    final logs = ref.watch(verificationLogsProvider);
    final kpi = ref.watch(kpiSummaryProvider);

    final pendingList =
        allSubmissions.where((s) => s.status == PaymentStatus.pending.code).toList();
    final approvedList =
        allSubmissions.where((s) => s.status == PaymentStatus.approved.code).toList();
    final rejectedList =
        allSubmissions.where((s) => s.status == PaymentStatus.rejected.code).toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Verifikasi Pembayaran'),
        leading: IconButton(
          onPressed: () => context.pop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        actions: [
          if (cloud.isFirebaseAdmin)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: FilledButton.tonalIcon(
                onPressed: _showAddAdminDialog,
                icon: const Icon(Icons.person_add_outlined, size: 16),
                label: const Text('Tambah Admin'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                ),
              ),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Ringkasan Langganan',
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    StatusBadge(
                      label: cloud.isFirebaseAdmin ? 'Aktif di Cloud' : 'Data Lokal',
                      color: cloud.isFirebaseAdmin ? AppColors.income : AppColors.primary,
                      softColor:
                          cloud.isFirebaseAdmin ? AppColors.incomeSoft : AppColors.primarySoft,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, c) {
                    final cols = c.maxWidth >= 520 ? 4 : 2;
                    final spacing = 10.0;
                    final w = (c.maxWidth - spacing * (cols - 1)) / cols;
                    return Wrap(
                      spacing: spacing,
                      runSpacing: spacing,
                      children: [
                        SizedBox(
                          width: w,
                          child: _KpiBox(
                            label: 'Total Akun',
                            value: '${kpi.totalUsers}',
                            bg: AppColors.surfaceContainerLow,
                            fg: AppColors.textPrimary,
                          ),
                        ),
                        SizedBox(
                          width: w,
                          child: _KpiBox(
                            label: 'Langganan Aktif',
                            value: '${kpi.premiumUsers}',
                            bg: AppColors.incomeSoft,
                            fg: AppColors.income,
                          ),
                        ),
                        SizedBox(
                          width: w,
                          child: _KpiBox(
                            label: 'Menunggu Dicek',
                            value: '${kpi.pendingSubmissions}',
                            bg: AppColors.warningSoft,
                            fg: AppColors.warning,
                          ),
                        ),
                        SizedBox(
                          width: w,
                          child: _KpiBox(
                            label: 'Lanjut Langganan',
                            value: Format.percent(kpi.trialToPremiumConversionPercent, 1),
                            bg: AppColors.primarySoft,
                            fg: AppColors.primary,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final item in [
                  (_AdminTab.pending, 'Antrean (${pendingList.length})'),
                  (_AdminTab.approved, 'Disetujui (${approvedList.length})'),
                  (_AdminTab.rejected, 'Ditolak (${rejectedList.length})'),
                  (_AdminTab.logs, 'Riwayat (${logs.length})'),
                ]) ...[
                  ChoiceChip(
                    label: Text(item.$2),
                    selected: _tab == item.$1,
                    onSelected: (_) => setState(() => _tab = item.$1),
                    selectedColor: AppColors.primarySoft,
                    labelStyle: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: _tab == item.$1 ? AppColors.primary : AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (_tab == _AdminTab.pending)
            _buildSubmissionList(pendingList, 'Belum ada bukti bayar yang masuk.')
          else if (_tab == _AdminTab.approved)
            _buildSubmissionList(approvedList, 'Belum ada pengajuan yang disetujui.')
          else if (_tab == _AdminTab.rejected)
            _buildSubmissionList(rejectedList, 'Belum ada pengajuan yang ditolak.')
          else
            AppCard(
              child: logs.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.symmetric(vertical: 20),
                      child: Center(
                        child: Text(
                          'Belum ada riwayat pengecekan.',
                          style: TextStyle(fontSize: 13.5, color: AppColors.textTertiary),
                        ),
                      ),
                    )
                  : Column(
                      children: [
                        for (var i = 0; i < logs.length; i++) ...[
                          if (i > 0) const Divider(height: 16),
                          Builder(
                            builder: (context) {
                              final log = logs[i];
                              final status = PaymentStatus.fromCode(log.action);
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        log.userName,
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                      StatusBadge(
                                        label: status.label,
                                        color: status == PaymentStatus.approved
                                            ? AppColors.income
                                            : AppColors.risk,
                                        softColor: status == PaymentStatus.approved
                                            ? AppColors.incomeSoft
                                            : AppColors.riskSoft,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    log.reason ?? '-',
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${log.adminLabel} · ${Format.date(log.createdAt)} ${Format.time(log.createdAt)}',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: AppColors.textTertiary,
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ],
                      ],
                    ),
            ),
        ],
      ),
    );
  }
}

class _KpiBox extends StatelessWidget {
  const _KpiBox({
    required this.label,
    required this.value,
    required this.bg,
    required this.fg,
  });

  final String label;
  final String value;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: fg.withAlpha(210)),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: fg,
              fontFeatures: AppTheme.tabularFigures,
            ),
          ),
        ],
      ),
    );
  }
}

