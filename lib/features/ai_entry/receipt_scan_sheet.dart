import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/config/env_config.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/expressive_motion.dart';
import '../../core/utils/web_file_helper.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/expressive_shapes.dart';
import '../../core/widgets/privacy_consent_sheet.dart';
import '../../data/providers.dart';
import '../../data/subscription_repository.dart';
import '../../services/ai/gemini_transaction_service.dart';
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
  bool _processingAi = false;
  String? _error;
  bool _quotaExhausted = false;

  @override
  void initState() {
    super.initState();
    EnvConfig.load();
  }

  @override
  void dispose() {
    _ocrCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto({required bool useCamera}) async {
    final picked = await WebFileHelper.pickImageAsDataUrl(useCamera: useCamera);
    if (picked == null || !mounted) return;
    setState(() {
      _pickedImage = picked;
      _error = null;
    });
  }

  Future<void> _process() async {
    setState(() {
      _error = null;
      _quotaExhausted = false;
    });
    final raw = _ocrCtrl.text.trim();
    final imageDataUrl = _pickedImage?.dataUrl;
    if (raw.isEmpty && (imageDataUrl == null || imageDataUrl.isEmpty)) {
      setState(() => _error = 'Ambil foto kamera, pilih gambar struk, atau tempel tulisan struk dulu ya.');
      return;
    }

    final user = ref.read(currentUserProvider);
    if (user == null) return;

    if (SubscriptionRepository.remainingQuotaToday(user) <= 0) {
      final limit = SubscriptionRepository.dailyQuotaLimit(user);
      setState(() {
        _quotaExhausted = true;
        _error =
            'Kuota harian ($limit/hari) sudah habis. Coba gratis 7 hari atau langganan Premium biar dapat 50 kali/hari.';
      });
      return;
    }

    setState(() => _processingAi = true);
    final categories = ref.read(categoriesProvider).map((c) => c.name).toList();
    final accounts = ref.read(accountsProvider).map((a) => a.name).toList();

    final aiResult = await GeminiTransactionService.formatReceipt(
      imageDataUrl: imageDataUrl,
      ocrText: raw.isEmpty ? null : raw,
      availableCategories: categories,
      availableAccounts: accounts,
    );

    if (!mounted) return;
    setState(() => _processingAi = false);

    if (aiResult == null) {
      setState(() {
        if (raw.isEmpty && !EnvConfig.hasGeminiApiKey) {
          _error =
              'Foto sudah terpilih! Untuk scan gambar struk otomatis, isi GEMINI_API_KEY di file .env — atau tempel tulisan struk di kolom bawah.';
        } else {
          _error =
              'Total belanja di struk belum terbaca. Pastikan foto/tulisan struk terlihat jelas nominal totalnya ya.';
        }
      });
      return;
    }

    final quota = ref.read(subscriptionRepoProvider).consumeAiQuota(user.id);
    final draft = aiResult.draft;
    if (aiResult.extractedText != null && _ocrCtrl.text.trim().isEmpty) {
      _ocrCtrl.text = aiResult.extractedText!;
    }

    Navigator.of(context).pop();
    VerificationSheet.show(
      context,
      VerificationDraft(
        sourceLabel: aiResult.usedCloudAi ? 'Foto Struk • Gemini AI' : 'Foto Struk',
        initialType: draft.type,
        initialAmount: draft.amount,
        initialDescription: draft.description,
        initialDate: draft.date,
        suggestedCategoryKeyword: draft.suggestedCategoryKeyword,
        suggestedAccountKeyword: draft.suggestedAccountKeyword,
        helperNote:
            '${aiResult.note ?? draft.confidenceNote} Foto struk tetap aman di HP-mu. Sisa kuota hari ini: ${quota.remaining}/${quota.limit}.',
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
                        const Icon(Icons.camera_alt_outlined, size: 20, color: AppColors.primary),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _pickedImage != null
                                ? _pickedImage!.fileName
                                : 'Foto struk pakai kamera atau pilih dari galeri',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.tonalIcon(
                            onPressed: _processingAi ? null : () => _pickPhoto(useCamera: true),
                            icon: const Icon(Icons.camera_alt_rounded, size: 17),
                            label: const Text('Kamera'),
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 42),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton.tonalIcon(
                            onPressed: _processingAi ? null : () => _pickPhoto(useCamera: false),
                            icon: const Icon(Icons.photo_library_rounded, size: 17),
                            label: Text(_pickedImage != null ? 'Ganti Foto' : 'Galeri'),
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 42),
                            ),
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
              if (_processingAi) ...[
                const ExpressiveWavyProgress(
                  value: null,
                  color: AppColors.primary,
                  height: 12,
                ),
                const SizedBox(height: 12),
              ],
              FilledButton.icon(
                onPressed: _processingAi ? null : _process,
                icon: _processingAi
                    ? const ExpressiveLoadingIndicator(size: 18, color: Colors.white)
                    : const Icon(Icons.document_scanner_rounded, size: 18),
                label: Text(_processingAi ? 'AI lagi membaca struk...' : 'Baca & Format dengan AI'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
