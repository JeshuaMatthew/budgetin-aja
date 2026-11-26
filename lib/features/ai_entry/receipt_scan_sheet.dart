import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/expressive_motion.dart';
import '../../core/utils/web_file_helper.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/privacy_consent_sheet.dart';
import '../../data/providers.dart';
import '../../data/subscription_repository.dart';
import '../../services/ai/receipt_parser.dart';
import 'verification_sheet.dart';

class ReceiptScanSheet extends ConsumerStatefulWidget {
  const ReceiptScanSheet({super.key});

  static Future<void> startFlow(BuildContext context, WidgetRef ref) async {
    final user = ref.read(currentUserProvider);
    if (user == null) return;
    if (!user.privacyConsentAccepted) {
      final ok = await PrivacyConsentSheet.show(context);
      if (!ok || !context.mounted) return;
      ref.read(subscriptionRepoProvider).acceptPrivacyConsent(user.id);
    }
    if (!context.mounted) return;
    await showExpressiveModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => const ReceiptScanSheet(),
    );
  }

  @override
  ConsumerState<ReceiptScanSheet> createState() => _ReceiptScanSheetState();
}

class _ReceiptScanSheetState extends ConsumerState<ReceiptScanSheet> {
  final _ocrCtrl = TextEditingController();
  PickedImageFile? _pickedImage;
  String? _error;
  bool _quotaExhausted = false;

  @override
  void dispose() {
    _ocrCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    final picked = await WebFileHelper.pickImageAsDataUrl();
    if (picked == null || !mounted) return;
    setState(() {
      _pickedImage = picked;
      _error = null;
      if (_ocrCtrl.text.trim().isEmpty) {
        _ocrCtrl.text = 'WARUNG KAMPUS NUSANTARA\n'
            '23/11/2026\n'
            'Ayam Geprek Sambal Matah   15.000\n'
            'Es Teh Manis               4.000\n'
            'Total Bayar               19.000\n'
            'Metode: QRIS DANA';
      }
    });
  }

  void _process() {
    setState(() {
      _error = null;
      _quotaExhausted = false;
    });
    final raw = _ocrCtrl.text.trim();
    if (raw.isEmpty) {
      setState(() => _error = 'Pilih foto, coba contoh, atau tempel tulisan struk dulu ya.');
      return;
    }
    final user = ref.read(currentUserProvider);
    if (user == null) return;

    final quota = ref.read(subscriptionRepoProvider).consumeAiQuota(user.id);
    if (!quota.allowed) {
      setState(() {
        _quotaExhausted = true;
        _error =
            'Kuota harian (${quota.limit}/hari) sudah habis. Coba gratis 7 hari atau langganan Premium biar dapat 50 kali/hari.';
      });
      return;
    }

    final draft = ReceiptParser.parse(raw);
    if (draft == null) {
      setState(() {
        _error = 'Angka total di struk belum terbaca. Pastikan ada nominal total belanjanya ya.';
      });
      return;
    }

    Navigator.of(context).pop();
    VerificationSheet.show(
      context,
      VerificationDraft(
        sourceLabel: 'Foto Struk',
        initialType: draft.type,
        initialAmount: draft.amount,
        initialDescription: draft.description,
        initialDate: draft.date,
        suggestedCategoryKeyword: draft.suggestedCategoryKeyword,
        suggestedAccountKeyword: draft.suggestedAccountKeyword,
        helperNote:
            '${draft.confidenceNote} Foto struk tetap aman di HP-mu. Sisa kuota hari ini: ${quota.remaining}/${quota.limit}.',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final limit = user != null
        ? SubscriptionRepository.dailyQuotaLimit(user)
        : kFreeDailyAiQuota;
    final remaining =
        user != null ? SubscriptionRepository.remainingQuotaToday(user) : 0;
    final isPremium =
        user != null ? SubscriptionRepository.hasPremiumAccess(user) : false;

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
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Foto Struk Belanja',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                            letterSpacing: -0.3,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Pilih foto atau tempel tulisan struk untuk dirapikan',
                          style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  StatusBadge(
                    label: 'Kuota $remaining/$limit',
                    color: remaining > 0 ? AppColors.primary : AppColors.risk,
                    softColor: remaining > 0 ? AppColors.primarySoft : AppColors.riskSoft,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              AppCard(
                padding: const EdgeInsets.all(14),
                backgroundColor: AppColors.surfaceContainerLow,
                child: Column(
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.image_outlined, size: 20, color: AppColors.primary),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _pickedImage != null
                                ? _pickedImage!.fileName
                                : 'Pilih foto struk dari HP-mu',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton.tonalIcon(
                          onPressed: _pickPhoto,
                          icon: const Icon(Icons.upload_file_rounded, size: 16),
                          label: Text(_pickedImage != null ? 'Ganti' : 'Pilih Foto'),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 40),
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                          ),
                        ),
                      ],
                    ),
                    if (_pickedImage != null &&
                        _pickedImage!.dataUrl.startsWith('data:image/') &&
                        _pickedImage!.dataUrl.contains(',')) ...[
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Image.memory(
                          base64Decode(_pickedImage!.dataUrl.split(',').last),
                          height: 120,
                          width: double.infinity,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Atau coba contoh struk:',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ActionChip(
                    label: const Text('Struk Kopi Kenangan'),
                    onPressed: () => setState(() {
                      _ocrCtrl.text =
                          'KOPI KENANGAN KAMPUS\n23/11/2026\nKopi Kenangan Mantan (L)   24.000\nTotal Bayar                24.000\nPembayaran: QRIS DANA';
                      _error = null;
                    }),
                  ),
                  ActionChip(
                    label: const Text('Struk Indomaret'),
                    onPressed: () => setState(() {
                      _ocrCtrl.text =
                          'INDOMARET POGUNG\n23/11/2026\nRoti Tawar + Air Mineral   21.500\nGrand Total                21.500\nBCA Debit';
                      _error = null;
                    }),
                  ),
                  ActionChip(
                    label: const Text('Struk Fotokopi Kampus'),
                    onPressed: () => setState(() {
                      _ocrCtrl.text =
                          'FOTOKOPI JAYA ABADI\nJilid Skripsi & Print | 48.000\nTotal 48.000 Tunai';
                      _error = null;
                    }),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _ocrCtrl,
                maxLines: 5,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12.5),
                decoration: const InputDecoration(
                  labelText: 'Isi tulisan struk',
                  hintText:
                      'Tempel atau edit tulisan struk...\nContoh:\nWARTEG BAHARI\nTotal Bayar Rp 18.000\nQRIS',
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                AppCard(
                  padding: const EdgeInsets.all(14),
                  backgroundColor: AppColors.riskSoft,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _error!,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.expense,
                        ),
                      ),
                      if (_quotaExhausted && !isPremium) ...[
                        const SizedBox(height: 6),
                        TextButton(
                          onPressed: () {
                            Navigator.of(context).pop();
                            context.push('/subscription');
                          },
                          style: TextButton.styleFrom(padding: EdgeInsets.zero),
                          child: const Text('Coba Gratis 7 Hari / Premium'),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _process,
                icon: const Icon(Icons.document_scanner_rounded, size: 18),
                label: const Text('Cek Draf Transaksi'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
