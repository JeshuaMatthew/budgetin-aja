import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/config/env_config.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/expressive_motion.dart';
import '../../core/utils/format.dart';
import '../../core/utils/web_file_helper.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/expressive_shapes.dart';
import '../../core/widgets/proof_preview_card.dart';
import '../../data/app_database.dart';
import '../../data/providers.dart';
import '../../data/subscription_repository.dart';
import '../../services/storage/vercel_blob_service.dart';

class SubscriptionScreen extends ConsumerStatefulWidget {
  const SubscriptionScreen({super.key});

  @override
  ConsumerState<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends ConsumerState<SubscriptionScreen> {
  static const List<String> _paymentMethods = ['QRIS', 'Transfer DANA'];

  SubscriptionPlanInfo _selectedPlan = SubscriptionPlanInfo.plans.first;
  String _paymentMethod = _paymentMethods.first;
  String? _proofDataUrl;
  String? _proofFileName;
  bool _submitting = false;
  final _noteCtrl = TextEditingController();

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  (Color, Color) _tierStyle(SubscriptionTier tier) {
    switch (tier) {
      case SubscriptionTier.premium:
        return (AppColors.income, AppColors.incomeSoft);
      case SubscriptionTier.trial:
        return (AppColors.primary, AppColors.primarySoft);
      case SubscriptionTier.pending:
        return (AppColors.warning, AppColors.warningSoft);
      case SubscriptionTier.rejected:
        return (AppColors.risk, AppColors.riskSoft);
      case SubscriptionTier.free:
        return (AppColors.textSecondary, AppColors.surfaceMuted);
    }
  }

  String get _paymentInstruction {
    if (_paymentMethod == 'QRIS') {
      return 'Scan QRIS "Any Stuff Business" (NMID: ID1026596740278) senilai tepat sesuai paket yang dipilih.';
    }
    return 'Transfer ke rekening e-money DANA 089656000791 a.n. SIMON SITUMORANG.';
  }

  void _showZoomedQris() {
    showExpressiveDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.all(20),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'QRIS Any Stuff Business',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 440),
                  child: Image.asset(
                    'assets/images/qris_payment.jpg',
                    fit: BoxFit.contain,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Nominal: ${Format.rupiah(_selectedPlan.price)}',
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                  fontFeatures: AppTheme.tabularFigures,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _copyText(String value, String label) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$label disalin: $value')),
    );
  }

  Future<void> _activateTrial(AppUser user) async {
    if (_submitting) return;
    setState(() => _submitting = true);
    try {
      ref.read(subscriptionRepoProvider).activateFreeTrial(user.id);
      final updated = ref.read(currentUserProvider);
      if (updated != null && updated.isFirebaseBacked) {
        await ref.read(firebaseSyncProvider.notifier).activateTrialInCloud(updated);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Coba gratis 1 bulan aktif! Kuota harian sekarang 5 kali & data otomatis tersimpan di Cloud.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  static const int _maxFirestoreProofChars = 495000;

  Future<void> _linkGoogleAccount() async {
    if (_submitting) return;
    setState(() => _submitting = true);
    try {
      await ref.read(firebaseSyncProvider.notifier).signInWithGoogle();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Akun Google berhasil terhubung! Sekarang kamu bisa kirim bukti ke Cloud.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _uploadImage() async {
    await EnvConfig.load();
    final useBlob = EnvConfig.hasVercelBlob;
    final picked = await WebFileHelper.pickImageAsDataUrl(
      maxWidth: useBlob ? 1400 : 960,
      imageQuality: useBlob ? 80 : 65,
    );
    if (picked == null || !mounted) return;
    if (!useBlob && picked.dataUrl.length > _maxFirestoreProofChars) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Ukuran foto terlalu besar (> 370 KB). Coba pilih atau potong screenshot yang lebih kecil ya.',
          ),
        ),
      );
      return;
    }
    setState(() {
      _proofDataUrl = picked.dataUrl;
      _proofFileName = picked.fileName;
    });
  }

  Future<void> _submitProof(AppUser user) async {
    if (_submitting) return;
    if (!user.isFirebaseBacked) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Hubungkan akun Google dulu supaya bukti transfer bisa dicek Admin di Cloud.'),
        ),
      );
      return;
    }
    if (_proofDataUrl == null || _proofFileName == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pilih foto bukti transfer terlebih dahulu ya.'),
        ),
      );
      return;
    }
    setState(() => _submitting = true);
    try {
      await EnvConfig.load();
      var finalProofRef = _proofDataUrl!;
      if (EnvConfig.hasVercelBlob) {
        final uploadedUrl = await VercelBlobService.uploadProofDataUrl(
          dataUrl: _proofDataUrl!,
          fileName: _proofFileName!,
        );
        if (uploadedUrl != null) {
          finalProofRef = uploadedUrl;
        } else if (_proofDataUrl!.length > _maxFirestoreProofChars) {
          throw Exception(
            'Gagal mengunggah foto ke Vercel Blob dan ukuran gambar terlalu besar untuk cadangan Firestore.',
          );
        }
      } else if (_proofDataUrl!.length > _maxFirestoreProofChars) {
        throw Exception(
          'Ukuran foto bukti transfer melebihi batas Cloud. Silakan pilih gambar yang lebih kecil.',
        );
      }

      final sub = ref.read(subscriptionRepoProvider).submitPaymentProof(
            userId: user.id,
            plan: _selectedPlan,
            paymentMethod: _paymentMethod,
            proofImageDataUrl: finalProofRef,
            proofFileName: _proofFileName!,
            note: _noteCtrl.text,
          );
      await ref.read(firebaseSyncProvider.notifier).submitPaymentProofToCloud(user, sub);
      if (!mounted) return;
      setState(() {
        _proofDataUrl = null;
        _proofFileName = null;
        _noteCtrl.clear();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Bukti bayar terkirim. Admin bakal segera mengeceknya.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final submissions = ref.watch(userSubmissionsProvider);
    if (user == null) {
      return const Scaffold(body: Center(child: ExpressiveLoadingIndicator()));
    }

    final tier = SubscriptionRepository.effectiveTier(user);
    final (tierColor, tierSoft) = _tierStyle(tier);
    final remaining = SubscriptionRepository.remainingQuotaToday(user);
    final limit = SubscriptionRepository.dailyQuotaLimit(user);
    final trialLeft = SubscriptionRepository.trialDaysRemaining(user);
    final hasCloudAccess = SubscriptionRepository.hasPremiumAccess(user);

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('Paket & Kuota'),
        leading: IconButton(
          onPressed: () => context.pop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          // Current Status Card
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    SizedBox(
                      width: 50,
                      height: 50,
                      child: Material(
                        color: tierSoft,
                        shape: const ScallopedShapeBorder(lobes: 8, depth: 0.10),
                        child: Icon(Icons.workspace_premium_rounded, color: tierColor, size: 24),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Paketmu saat ini',
                            style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                          ),
                          Text(
                            tier.label,
                            style: const TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    StatusBadge(
                      label: 'Kuota $remaining/$limit',
                      color: tierColor,
                      softColor: tierSoft,
                    ),
                  ],
                ),
                if (tier == SubscriptionTier.trial) ...[
                  const SizedBox(height: 10),
                  Text(
                    'Masa coba gratis aktif — sisa $trialLeft hari lagi.',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary,
                    ),
                  ),
                ],
                if (tier == SubscriptionTier.premium && user.premiumExpiresAt != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    'Langganan aktif sampai ${Format.date(user.premiumExpiresAt!)}.',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.income,
                    ),
                  ),
                ],
                if (tier == SubscriptionTier.rejected && user.rejectionReason != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.expenseSoft,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      'Catatan admin: ${user.rejectionReason}',
                      style: const TextStyle(fontSize: 12.5, color: AppColors.expense),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: hasCloudAccess ? AppColors.incomeSoft : AppColors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        hasCloudAccess ? Icons.cloud_done_rounded : Icons.smartphone_rounded,
                        size: 16,
                        color: hasCloudAccess ? AppColors.income : AppColors.textSecondary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          hasCloudAccess
                              ? 'Tersinkron otomatis di Cloud (Singapura)'
                              : 'Tersimpan rapi di HP ini',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: hasCloudAccess ? AppColors.income : AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Free Trial CTA
          if (!user.trialUsed &&
              tier != SubscriptionTier.premium &&
              tier != SubscriptionTier.trial) ...[
            const SizedBox(height: 14),
            AppCard(
              backgroundColor: AppColors.primarySoft,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.auto_awesome_rounded, color: AppColors.primary, size: 22),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Coba Gratis 1 Bulan',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Nikmati kuota 5 kali/hari untuk foto struk & catat suara selama 30 hari, plus simpan otomatis di Cloud. Tanpa kartu kredit.',
                          style: TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.4),
                        ),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: _submitting ? null : () => _activateTrial(user),
                          child: _submitting
                              ? const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    ExpressiveLoadingIndicator(
                                      size: 22,
                                      color: AppColors.primary,
                                    ),
                                    SizedBox(width: 8),
                                    Text('Mengaktifkan...'),
                                  ],
                                )
                              : const Text('Mulai Coba Gratis 1 Bulan'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 14),

          // Feature Comparison Table
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Bedanya Gratis & Premium',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 12),
                const Row(
                  children: [
                    Expanded(
                      flex: 5,
                      child: Text(
                        'Fitur',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 3,
                      child: Text(
                        'Gratis',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 3,
                      child: Text(
                        'Premium',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                const Divider(height: 16),
                for (final row in const [
                  ('Catat & atur budget manual', 'Bebas', 'Bebas'),
                  ('Foto struk & catat suara', 'Tidak ada (0/hari)', '50 kali / hari'),
                  ('Simpan data', 'Di HP ini', 'Otomatis di Cloud'),
                  ('Unduh laporan CSV / JSON / PDF', 'Ada', 'Ada'),
                ])
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 5,
                          child: Text(
                            row.$1,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 3,
                          child: Text(
                            row.$2,
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 12, color: AppColors.textTertiary),
                          ),
                        ),
                        Expanded(
                          flex: 3,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.check_rounded, size: 14, color: AppColors.income),
                              const SizedBox(width: 3),
                              Flexible(
                                child: Text(
                                  row.$3,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.income,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // Upgrade & Manual Payment Form
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Pilih Paket Premium',
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    for (var i = 0; i < SubscriptionPlanInfo.plans.length; i++) ...[
                      if (i > 0) const SizedBox(width: 6),
                      Expanded(
                        child: Builder(
                          builder: (context) {
                            final plan = SubscriptionPlanInfo.plans[i];
                            final selected = _selectedPlan.id == plan.id;
                            final cardRadius = expressiveHorizontalGroupRadius(
                              i,
                              SubscriptionPlanInfo.plans.length,
                              outer: 24,
                              inner: 10,
                            );
                            return Material(
                              color: selected ? AppColors.primarySoft : AppColors.surfaceContainerLow,
                              borderRadius: cardRadius,
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                borderRadius: cardRadius,
                                onTap: () => setState(() => _selectedPlan = plan),
                                child: AnimatedContainer(
                                  duration: AppTheme.expressiveDuration,
                                  curve: AppTheme.expressiveSpringCurve,
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    borderRadius: cardRadius,
                                    border: Border.all(
                                      color: selected ? AppColors.primary : Colors.transparent,
                                      width: 1.6,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              plan.label,
                                              style: TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w800,
                                                color: selected
                                                    ? AppColors.onPrimaryContainer
                                                    : AppColors.textPrimary,
                                              ),
                                            ),
                                          ),
                                          if (selected)
                                            const SizedBox(
                                              width: 22,
                                              height: 22,
                                              child: Material(
                                                color: AppColors.primary,
                                                shape: ScallopedShapeBorder(
                                                  lobes: 8,
                                                  depth: 0.10,
                                                ),
                                                child: Icon(
                                                  Icons.check_rounded,
                                                  size: 13,
                                                  color: Colors.white,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        Format.rupiah(plan.price),
                                        style: const TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.primary,
                                          fontFeatures: AppTheme.tabularFigures,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        plan.subtitle,
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 16),
                const Text(
                  'Cara bayar',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _paymentMethods.map((m) {
                    final selected = _paymentMethod == m;
                    return ChoiceChip(
                      label: Text(m),
                      selected: selected,
                      onSelected: (_) => setState(() => _paymentMethod = m),
                      selectedColor: AppColors.primarySoft,
                      labelStyle: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: selected ? AppColors.primary : AppColors.textSecondary,
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _paymentInstruction,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (_paymentMethod == 'QRIS')
                        Center(
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(18),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x0D0F172A),
                                  blurRadius: 14,
                                  offset: Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Column(
                              children: [
                                InkWell(
                                  borderRadius: BorderRadius.circular(12),
                                  onTap: _showZoomedQris,
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: Image.asset(
                                      'assets/images/qris_payment.jpg',
                                      width: 240,
                                      fit: BoxFit.contain,
                                      filterQuality: FilterQuality.high,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                const Text(
                                  'Ketuk gambar untuk memperbesar',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textTertiary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Nominal: ${Format.rupiah(_selectedPlan.price)}',
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.primary,
                                    fontFeatures: AppTheme.tabularFigures,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'DANA · 089656000791',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.textPrimary,
                                      fontFeatures: AppTheme.tabularFigures,
                                    ),
                                  ),
                                  Text(
                                    'a.n. SIMON SITUMORANG',
                                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            FilledButton.tonalIcon(
                              onPressed: () => _copyText('089656000791', 'Nomor DANA'),
                              icon: const Icon(Icons.copy_rounded, size: 15),
                              label: const Text('Salin'),
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(0, 38),
                                padding: const EdgeInsets.symmetric(horizontal: 14),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton.tonalIcon(
                  onPressed: _uploadImage,
                  icon: const Icon(Icons.upload_file_rounded, size: 17),
                  label: Text(
                    _proofDataUrl != null ? 'Ganti Foto Bukti Transfer' : 'Pilih Bukti Transfer',
                  ),
                  style: const ButtonStyle(
                    minimumSize: WidgetStatePropertyAll(Size.fromHeight(50)),
                  ),
                ),
                if (_proofDataUrl != null && _proofFileName != null) ...[
                  const SizedBox(height: 12),
                  ProofImagePreview(
                    proofDataUrl: _proofDataUrl!,
                    fileName: _proofFileName!,
                  ),
                ],
                const SizedBox(height: 14),
                TextField(
                  controller: _noteCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Catatan pengirim (opsional)',
                    hintText: 'Contoh: Transfer dari BCA a.n. Budi',
                  ),
                ),
                const SizedBox(height: 16),
                if (!user.isFirebaseBacked) ...[
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.warningSoft,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Hubungkan Akun Google Dulu',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Pembelian Premium butuh akun Google agar bukti transfer masuk ke antrean Admin dan Cloud Sync aktif.',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textSecondary,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 10),
                        FilledButton.tonalIcon(
                          onPressed: _submitting ? null : _linkGoogleAccount,
                          icon: const Icon(Icons.login_rounded, size: 17),
                          label: const Text('Hubungkan Akun Google'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                if (_submitting) ...[
                  const ExpressiveWavyProgress(
                    value: null,
                    color: AppColors.primary,
                    height: 12,
                  ),
                  const SizedBox(height: 12),
                ],
                FilledButton(
                  onPressed: _submitting ? null : () => _submitProof(user),
                  child: _submitting
                      ? const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ExpressiveLoadingIndicator(
                              size: 22,
                              color: AppColors.primary,
                            ),
                            SizedBox(width: 8),
                            Text('Mengirim bukti...'),
                          ],
                        )
                      : const Text('Kirim Bukti Transfer'),
                ),
              ],
            ),
          ),

          if (submissions.isNotEmpty) ...[
            const SizedBox(height: 14),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Riwayat pengajuan',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (var i = 0; i < submissions.length; i++) ...[
                    if (i > 0) const Divider(height: 16),
                    Builder(
                      builder: (context) {
                        final s = submissions[i];
                        final status = PaymentStatus.fromCode(s.status);
                        final color = status == PaymentStatus.approved
                            ? AppColors.income
                            : status == PaymentStatus.rejected
                                ? AppColors.risk
                                : AppColors.warning;
                        final soft = status == PaymentStatus.approved
                            ? AppColors.incomeSoft
                            : status == PaymentStatus.rejected
                                ? AppColors.riskSoft
                                : AppColors.warningSoft;
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    '${s.planLabel} · ${Format.rupiah(s.amount)}',
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textPrimary,
                                      fontFeatures: AppTheme.tabularFigures,
                                    ),
                                  ),
                                ),
                                StatusBadge(
                                  label: status.label,
                                  color: color,
                                  softColor: soft,
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${s.paymentMethod} · ${Format.date(s.submittedAt)} ${Format.time(s.submittedAt)}',
                              style: const TextStyle(fontSize: 12, color: AppColors.textTertiary),
                            ),
                            if (s.rejectionReason != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                'Catatan: ${s.rejectionReason}',
                                style: const TextStyle(fontSize: 12, color: AppColors.expense),
                              ),
                            ],
                          ],
                        );
                      },
                    ),
                  ],
                ],
              ),
            ),
          ],

          const SizedBox(height: 14),
          const AppCard(
            backgroundColor: AppColors.surfaceContainerLow,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline_rounded, size: 18, color: AppColors.primary),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Setelah bukti transfer dikirim, admin bakal mengeceknya dan paketmu langsung aktif begitu disetujui.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                      height: 1.45,
                    ),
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
