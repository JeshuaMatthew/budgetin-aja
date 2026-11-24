import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/format.dart';
import '../../core/utils/web_file_helper.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/proof_preview_card.dart';
import '../../data/app_database.dart';
import '../../data/providers.dart';
import '../../data/subscription_repository.dart';

class SubscriptionScreen extends ConsumerStatefulWidget {
  const SubscriptionScreen({super.key});

  @override
  ConsumerState<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends ConsumerState<SubscriptionScreen> {
  SubscriptionPlan _selectedPlan = SubscriptionPlan.monthly;
  String _paymentMethod = 'QRIS Statis';
  final TextEditingController _noteController = TextEditingController();
  PickedImageFile? _pickedProof;
  bool _busy = false;
  String? _error;

  static const List<String> _paymentMethods = <String>[
    'QRIS Statis',
    'Transfer BCA',
    'DANA / GoPay',
  ];

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _activateTrial(User user) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(subscriptionRepositoryProvider).activateFreeTrial(user.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.income,
          content: Text(
            'Uji coba gratis 7 hari aktif! Kuota AI meningkat jadi 50/hari.',
          ),
        ),
      );
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickProofFile() async {
    final PickedImageFile? picked = await WebFileHelper.pickImageAsDataUrl();
    if (!mounted || picked == null) return;
    setState(() {
      _pickedProof = picked;
      _error = null;
    });
  }

  void _attachSampleProof(User user) {
    final String refCode =
        'REF-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
    setState(() {
      _pickedProof = PickedImageFile(
        fileName: 'bukti_${_selectedPlan.id.toLowerCase()}.png',
        dataUrl:
            'receipt://$refCode|${user.name}|${Format.rupiah(_selectedPlan.price)}|$_paymentMethod Budgetin Aja',
      );
      _error = null;
    });
  }

  Future<void> _submitProof(User user) async {
    if (_pickedProof == null) {
      setState(
        () => _error = 'Unggah foto atau pilih contoh bukti pembayaran terlebih dahulu.',
      );
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(subscriptionRepositoryProvider).submitPaymentProof(
            userId: user.id,
            plan: _selectedPlan,
            paymentMethod: _paymentMethod,
            proofImageDataUrl: _pickedProof!.dataUrl,
            proofFileName: _pickedProof!.fileName,
            note: _noteController.text,
          );
      _noteController.clear();
      if (!mounted) return;
      setState(() => _pickedProof = null);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.income,
          content: Text(
            'Bukti bayar dikirim. Status berubah menjadi Menunggu Verifikasi Admin.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final User? user = ref.watch(currentUserObjectProvider).valueOrNull;
    final List<PaymentSubmission> history =
        ref.watch(userPaymentSubmissionsProvider).valueOrNull ??
            const <PaymentSubmission>[];

    if (user == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final SubscriptionTier tier = SubscriptionRepository.effectiveTier(user);
    final int quotaLimit = SubscriptionRepository.dailyQuotaLimit(user);
    final int quotaRemaining = SubscriptionRepository.remainingQuotaToday(user);
    final int trialDaysLeft = SubscriptionRepository.trialDaysRemaining(user);

    final ({Color color, Color soft, String badge, String desc}) statusMeta =
        switch (tier) {
      SubscriptionTier.premium => (
          color: AppColors.safe,
          soft: AppColors.safeSoft,
          badge: 'Premium Aktif',
          desc: user.premiumExpiresAt == null
              ? 'Akses penuh aktif.'
              : 'Berlaku hingga ${Format.date(user.premiumExpiresAt!)}. Kuota AI $quotaRemaining/$quotaLimit hari ini.',
        ),
      SubscriptionTier.trial => (
          color: AppColors.primary,
          soft: AppColors.primarySoft,
          badge: 'Uji Coba (sisa $trialDaysLeft hari)',
          desc:
              'Kamu sedang menikmati kuota AI Premium ($quotaRemaining/$quotaLimit hari ini).',
        ),
      SubscriptionTier.pending => (
          color: AppColors.warning,
          soft: AppColors.warningSoft,
          badge: 'Menunggu Verifikasi Admin',
          desc:
              'Bukti pembayaran sedang ditinjau Admin. Kamu dapat membuka Panel Admin lokal dari Profil untuk simulasi verifikasi.',
        ),
      SubscriptionTier.rejected => (
          color: AppColors.risk,
          soft: AppColors.riskSoft,
          badge: 'Pengajuan Ditolak',
          desc: user.rejectionReason ??
              'Bukti bayar sebelumnya ditolak. Silakan unggah ulang bukti transfer yang jelas.',
        ),
      SubscriptionTier.free => (
          color: AppColors.textSecondary,
          soft: AppColors.surfaceMuted,
          badge: 'Gratis',
          desc:
              'Kuota AI hari ini tersisa $quotaRemaining/$quotaLimit. Aktifkan Uji Coba 7 Hari atau upgrade ke Premium.',
        ),
    };

    return Scaffold(
      appBar: AppBar(
        title: const Text('Langganan & Kuota AI'),
        actions: [
          TextButton.icon(
            onPressed: () => context.push('/admin'),
            icon: const Icon(Icons.admin_panel_settings_outlined, size: 18),
            label: const Text('Panel Admin'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 40),
        children: [
          AppCard(
            color: statusMeta.soft,
            borderColor: statusMeta.color.withValues(alpha: 0.35),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    StatusBadge(
                      label: statusMeta.badge,
                      color: statusMeta.color,
                      softColor: Colors.white.withValues(alpha: 0.8),
                    ),
                    const Spacer(),
                    Text(
                      'Kuota AI: $quotaRemaining/$quotaLimit',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  statusMeta.desc,
                  style: const TextStyle(
                    fontSize: 13.5,
                    height: 1.45,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),

          if (!user.trialUsed &&
              tier != SubscriptionTier.premium &&
              tier != SubscriptionTier.trial) ...[
            const SizedBox(height: 14),
            AppCard(
              color: AppColors.primary,
              borderColor: AppColors.primary,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.auto_awesome, color: Colors.white, size: 20),
                      SizedBox(width: 8),
                      Text(
                        'Uji Coba Gratis 7 Hari',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Nikmati kuota AI 50x/hari untuk Pindai Struk & Catat Suara selama 7 hari penuh (maksimal 1x per akun).',
                    style: TextStyle(fontSize: 13, color: Colors.white70),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: _busy ? null : () => _activateTrial(user),
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: AppColors.primary,
                    ),
                    child: const Text('Aktifkan Uji Coba Gratis 7 Hari'),
                  ),
                ],
              ),
            ),
          ],

          const SectionHeader(title: 'Perbandingan Gratis vs Premium'),
          const AppCard(
            child: Column(
              children: [
                KeyValueRow(
                  label: 'Kuota AI (Struk & Suara)',
                  value: '5/hari vs 50/hari',
                ),
                Divider(),
                KeyValueRow(
                  label: 'Layar Verifikasi & Privacy Gate',
                  value: 'Tersedia di Semua',
                ),
                Divider(),
                KeyValueRow(
                  label: 'Ekspor Laporan CSV / JSON',
                  value: 'Tersedia',
                ),
                Divider(),
                KeyValueRow(
                  label: 'Mode Penyimpanan Saat Ini',
                  value: 'Lokal di Perangkat',
                ),
              ],
            ),
          ),

          const SectionHeader(title: 'Pilih Paket & Upload Bukti Bayar'),
          for (final SubscriptionPlan plan in SubscriptionPlan.values)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AppCard(
                borderColor: _selectedPlan == plan
                    ? AppColors.primary
                    : AppColors.border,
                color: _selectedPlan == plan
                    ? AppColors.primarySoft
                    : AppColors.surface,
                onTap: () => setState(() => _selectedPlan = plan),
                child: Row(
                  children: [
                    Icon(
                      _selectedPlan == plan
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      color: _selectedPlan == plan
                          ? AppColors.primary
                          : AppColors.textTertiary,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            plan.label,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            plan.subtitle,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      Format.rupiah(plan.price),
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ),

          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Instruksi Pembayaran Manual',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final String m in _paymentMethods)
                      ChoiceChip(
                        label: Text(m),
                        selected: _paymentMethod == m,
                        onSelected: (_) => setState(() => _paymentMethod = m),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _paymentMethod == 'QRIS Statis'
                            ? 'QRIS Statis — Budgetin Aja Official'
                            : _paymentMethod == 'Transfer BCA'
                                ? 'BCA 1234-5678-90 a.n. Tim Budgetin Aja'
                                : 'DANA / GoPay 0812-3456-7890 a.n. Budgetin Aja',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Nominal transfer: ${Format.rupiah(_selectedPlan.price)} (${_selectedPlan.label}).',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed:
                            WebFileHelper.supportsFilePicker ? _pickProofFile : null,
                        icon: const Icon(Icons.upload_file_outlined, size: 18),
                        label: const Text('Unggah Gambar Bukti'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: () => _attachSampleProof(user),
                      child: const Text('Contoh Bukti'),
                    ),
                  ],
                ),
                if (_pickedProof != null) ...[
                  const SizedBox(height: 12),
                  ProofImagePreview(
                    proofDataUrl: _pickedProof!.dataUrl,
                    fileName: _pickedProof!.fileName,
                    height: 150,
                  ),
                ],
                const SizedBox(height: 12),
                TextField(
                  controller: _noteController,
                  decoration: const InputDecoration(
                    labelText: 'Catatan pengirim (opsional)',
                    hintText: 'Contoh: Transfer dari BCA a.n. Budi',
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _error!,
                    style: const TextStyle(
                      color: AppColors.risk,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: _busy ? null : () => _submitProof(user),
                  icon: const Icon(Icons.send_rounded, size: 18),
                  label: Text(
                    _busy ? 'Mengirim...' : 'Kirim Bukti Pembayaran',
                  ),
                ),
              ],
            ),
          ),

          if (history.isNotEmpty) ...[
            const SectionHeader(title: 'Riwayat Pengajuan Pembayaran'),
            for (final PaymentSubmission s in history)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${s.planLabel} · ${Format.rupiah(s.amount)}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14.5,
                              ),
                            ),
                          ),
                          _SubmissionStatusChip(status: s.status),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${s.paymentMethod} · ${Format.date(s.submittedAt)} (${Format.time(s.submittedAt)})',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      if (s.rejectionReason != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Alasan ditolak: ${s.rejectionReason}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppColors.risk,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
          ],

          const SizedBox(height: 8),
          const Text(
            'Catatan: Aplikasi berjalan dalam mode penyimpanan lokal di perangkat karena integrasi cloud/Firebase tidak diaktifkan.',
            style: TextStyle(fontSize: 12, color: AppColors.textTertiary),
          ),
        ],
      ),
    );
  }
}

class _SubmissionStatusChip extends StatelessWidget {
  const _SubmissionStatusChip({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final PaymentStatus parsed = PaymentStatus.fromValue(status);
    final (Color c, Color soft) = switch (parsed) {
      PaymentStatus.approved => (AppColors.safe, AppColors.safeSoft),
      PaymentStatus.rejected => (AppColors.risk, AppColors.riskSoft),
      PaymentStatus.pending => (AppColors.warning, AppColors.warningSoft),
    };
    return StatusBadge(label: parsed.label, color: c, softColor: soft);
  }
}
