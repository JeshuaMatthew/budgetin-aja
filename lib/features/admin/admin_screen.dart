import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/proof_preview_card.dart';
import '../../data/app_database.dart';
import '../../data/providers.dart';
import '../../data/subscription_repository.dart';

class AdminScreen extends ConsumerStatefulWidget {
  const AdminScreen({super.key});

  @override
  ConsumerState<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends ConsumerState<AdminScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 4, vsync: this);

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _approve(PaymentSubmission sub) async {
    await ref.read(subscriptionRepositoryProvider).approveSubmission(sub.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppColors.income,
        content: Text(
          'Pembayaran ${sub.userName} disetujui. Status akun menjadi Premium aktif.',
        ),
      ),
    );
  }

  Future<void> _reject(PaymentSubmission sub) async {
    final TextEditingController reasonCtrl = TextEditingController();
    final String? reason = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('Tolak Pengajuan Pembayaran'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Masukkan alasan penolakan untuk ${sub.userName}:',
              style: const TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: reasonCtrl,
              autofocus: true,
              maxLines: 2,
              decoration: const InputDecoration(
                hintText: 'Contoh: Nominal transfer tidak sesuai atau gambar buram',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(reasonCtrl.text),
            style: FilledButton.styleFrom(backgroundColor: AppColors.risk),
            child: const Text('Tolak Pengajuan'),
          ),
        ],
      ),
    );
    if (reason == null) return;
    await ref.read(subscriptionRepositoryProvider).rejectSubmission(
          sub.id,
          reason: reason,
        );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppColors.risk,
        content: Text('Pengajuan ${sub.userName} ditolak dengan alasan tercatat.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<PaymentSubmission> all =
        ref.watch(allPaymentSubmissionsProvider).valueOrNull ??
            const <PaymentSubmission>[];
    final List<VerificationAuditLog> logs =
        ref.watch(verificationLogsProvider).valueOrNull ??
            const <VerificationAuditLog>[];
    final SubscriptionKpiSummary? kpi =
        ref.watch(subscriptionKpiProvider).valueOrNull;

    final List<PaymentSubmission> pending = all
        .where((PaymentSubmission s) => s.status == PaymentStatus.pending.value)
        .toList();
    final List<PaymentSubmission> approved = all
        .where(
            (PaymentSubmission s) => s.status == PaymentStatus.approved.value)
        .toList();
    final List<PaymentSubmission> rejected = all
        .where(
            (PaymentSubmission s) => s.status == PaymentStatus.rejected.value)
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Panel Verifikasi Admin'),
        bottom: TabBar(
          controller: _tabs,
          isScrollable: true,
          labelColor: AppColors.primary,
          unselectedLabelColor: AppColors.textSecondary,
          indicatorColor: AppColors.primary,
          tabs: [
            Tab(text: 'Antrean (${pending.length})'),
            Tab(text: 'Disetujui (${approved.length})'),
            Tab(text: 'Ditolak (${rejected.length})'),
            Tab(text: 'Log Audit (${logs.length})'),
          ],
        ),
      ),
      body: Column(
        children: [
          if (kpi != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: AppCard(
                color: AppColors.primarySoft,
                borderColor: AppColors.primary.withValues(alpha: 0.25),
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.analytics_outlined,
                          size: 18,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'KPI Konversi & Status Lokal Admin',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                        ),
                        StatusBadge(
                          label:
                              'Konversi ${Format.percent(kpi.trialToPremiumConversionPercent, decimalDigits: 1)}',
                          color: kpi.trialToPremiumConversionPercent >= 10
                              ? AppColors.safe
                              : AppColors.warning,
                          softColor: kpi.trialToPremiumConversionPercent >= 10
                              ? AppColors.safeSoft
                              : AppColors.warningSoft,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'User: ${kpi.totalUsers} (Gratis: ${kpi.freeUsers}, Trial: ${kpi.trialUsers}, Premium: ${kpi.premiumUsers}) · Target konversi Trial → Premium ≥ 10%.',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          Expanded(
            child: TabBarView(
              controller: _tabs,
              children: [
                _SubmissionList(
                  items: pending,
                  emptyTitle: 'Tidak ada antrean pending',
                  emptyMessage:
                      'Semua bukti pembayaran pengguna sudah diverifikasi.',
                  onApprove: _approve,
                  onReject: _reject,
                ),
                _SubmissionList(
                  items: approved,
                  emptyTitle: 'Belum ada pembayaran disetujui',
                  emptyMessage: 'Riwayat pengajuan yang disetujui muncul di sini.',
                ),
                _SubmissionList(
                  items: rejected,
                  emptyTitle: 'Belum ada pengajuan ditolak',
                  emptyMessage: 'Riwayat pengajuan yang ditolak muncul di sini.',
                ),
                _AuditLogList(logs: logs),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SubmissionList extends StatelessWidget {
  const _SubmissionList({
    required this.items,
    required this.emptyTitle,
    required this.emptyMessage,
    this.onApprove,
    this.onReject,
  });

  final List<PaymentSubmission> items;
  final String emptyTitle;
  final String emptyMessage;
  final ValueChanged<PaymentSubmission>? onApprove;
  final ValueChanged<PaymentSubmission>? onReject;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(18),
        children: [
          EmptyState(
            title: emptyTitle,
            message: emptyMessage,
            icon: Icons.verified_outlined,
          ),
        ],
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      itemCount: items.length,
      itemBuilder: (BuildContext ctx, int idx) {
        final PaymentSubmission sub = items[idx];
        final PaymentStatus status = PaymentStatus.fromValue(sub.status);
        final (Color c, Color soft) = switch (status) {
          PaymentStatus.approved => (AppColors.safe, AppColors.safeSoft),
          PaymentStatus.rejected => (AppColors.risk, AppColors.riskSoft),
          PaymentStatus.pending => (AppColors.warning, AppColors.warningSoft),
        };

        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            sub.userName,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                          Text(
                            sub.userEmail,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    StatusBadge(label: status.label, color: c, softColor: soft),
                  ],
                ),
                const SizedBox(height: 10),
                KeyValueRow(
                  label: '${sub.planLabel} (${sub.paymentMethod})',
                  value: Format.rupiah(sub.amount),
                ),
                Text(
                  'Diajukan: ${Format.date(sub.submittedAt)} ${Format.time(sub.submittedAt)}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textTertiary,
                  ),
                ),
                if (sub.note != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Catatan: ${sub.note}',
                    style: const TextStyle(fontSize: 12.5),
                  ),
                ],
                if (sub.rejectionReason != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Alasan ditolak: ${sub.rejectionReason}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.risk,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                ProofImagePreview(
                  proofDataUrl: sub.proofImageDataUrl,
                  fileName: sub.proofFileName,
                  height: 140,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    TextButton.icon(
                      onPressed: () => showZoomableProofDialog(
                        context,
                        proofDataUrl: sub.proofImageDataUrl,
                        fileName: sub.proofFileName,
                        title: 'Bukti Bayar — ${sub.userName}',
                      ),
                      icon: const Icon(Icons.zoom_in_rounded, size: 18),
                      label: const Text('Zoom Bukti'),
                    ),
                    const Spacer(),
                    if (status == PaymentStatus.pending &&
                        onReject != null &&
                        onApprove != null) ...[
                      OutlinedButton(
                        onPressed: () => onReject!(sub),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.risk,
                          minimumSize: const Size(0, 40),
                        ),
                        child: const Text('Tolak'),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: () => onApprove!(sub),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.safe,
                          minimumSize: const Size(0, 40),
                        ),
                        child: const Text('Setujui & Aktifkan'),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _AuditLogList extends StatelessWidget {
  const _AuditLogList({required this.logs});

  final List<VerificationAuditLog> logs;

  @override
  Widget build(BuildContext context) {
    if (logs.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(18),
        children: const [
          EmptyState(
            title: 'Belum ada log audit',
            message: 'Setiap keputusan setuju/tolak Admin tercatat di sini.',
            icon: Icons.history_rounded,
          ),
        ],
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      itemCount: logs.length,
      itemBuilder: (BuildContext ctx, int idx) {
        final VerificationAuditLog log = logs[idx];
        final bool isApproved = log.action == PaymentStatus.approved.value;
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: AppCard(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  isApproved ? Icons.check_circle_outline : Icons.cancel_outlined,
                  color: isApproved ? AppColors.safe : AppColors.risk,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${isApproved ? "Disetujui" : "Ditolak"} — ${log.userName}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      if (log.reason != null) ...[
                        const SizedBox(height: 3),
                        Text(
                          log.reason!,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                      const SizedBox(height: 4),
                      Text(
                        '${log.adminLabel} · ${Format.date(log.createdAt)} ${Format.time(log.createdAt)}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
