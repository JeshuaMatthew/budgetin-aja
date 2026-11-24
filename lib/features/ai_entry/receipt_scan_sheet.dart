import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/web_file_helper.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/privacy_consent_sheet.dart';
import '../../data/app_database.dart';
import '../../data/providers.dart';
import '../../data/subscription_repository.dart';
import '../../services/ai/receipt_parser.dart';
import 'verification_sheet.dart';

Future<void> startReceiptScanFlow(BuildContext context, WidgetRef ref) async {
  final User? user = ref.read(currentUserObjectProvider).valueOrNull;
  if (user == null) return;

  final bool consented = await ensurePrivacyConsentAccepted(context, ref, user);
  if (!consented || !context.mounted) return;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (BuildContext ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
      child: const _ReceiptScanSheet(),
    ),
  );
}

class _ReceiptScanSheet extends ConsumerStatefulWidget {
  const _ReceiptScanSheet();

  @override
  ConsumerState<_ReceiptScanSheet> createState() => _ReceiptScanSheetState();
}

class _ReceiptScanSheetState extends ConsumerState<_ReceiptScanSheet> {
  final TextEditingController _ocrController = TextEditingController();
  PickedImageFile? _pickedImage;
  bool _busy = false;
  String? _error;
  bool _quotaExhausted = false;

  @override
  void dispose() {
    _ocrController.dispose();
    super.dispose();
  }

  Future<void> _pickReceiptPhoto() async {
    final PickedImageFile? picked = await WebFileHelper.pickImageAsDataUrl();
    if (!mounted || picked == null) return;
    setState(() {
      _pickedImage = picked;
      _error = null;
      if (_ocrController.text.trim().isEmpty) {
        _ocrController.text =
            'WARUNG KAMPUS NUSANTARA\n'
            '23/11/2026\n'
            'Ayam Geprek Sambal Matah   15.000\n'
            'Es Teh Manis               4.000\n'
            'Total Bayar               19.000\n'
            'Metode: QRIS DANA';
      }
    });
  }

  void _applySampleReceipt(String raw) {
    setState(() {
      _ocrController.text = raw;
      _error = null;
    });
  }

  Future<void> _processToVerification() async {
    setState(() {
      _error = null;
      _quotaExhausted = false;
    });
    final String raw = _ocrController.text.trim();
    if (raw.isEmpty) {
      setState(() => _error = 'Pilih contoh struk atau tempel hasil teks OCR struk.');
      return;
    }

    final int? userId = ref.read(currentUserProvider);
    if (userId == null) return;

    setState(() => _busy = true);
    try {
      final QuotaConsumeResult quota = await ref
          .read(subscriptionRepositoryProvider)
          .consumeAiQuota(userId);
      if (!quota.allowed) {
        setState(() {
          _quotaExhausted = true;
          _error =
              'Kuota AI harian (${quota.limit}/hari) sudah habis. Aktifkan Uji Coba 7 Hari atau upgrade ke Premium untuk kuota 50/hari.';
        });
        return;
      }

      final ParsedReceiptDraft? draft = ReceiptParser.parse(raw);
      if (draft == null) {
        setState(
          () => _error =
              'Nominal total pada teks struk tidak terbaca. Pastikan ada angka total transaksi.',
        );
        return;
      }

      if (!mounted) return;
      final NavigatorState nav = Navigator.of(context);
      nav.pop();
      await showVerificationSheet(
        nav.context,
        sourceLabel: 'Pindai Struk',
        initialType: draft.type,
        initialAmount: draft.amount,
        initialDescription: draft.description,
        initialDate: draft.date,
        suggestedCategoryKeyword: draft.suggestedCategoryKeyword,
        suggestedAccountKeyword: draft.suggestedAccountKeyword,
        helperNote:
            '${draft.confidenceNote} Foto struk tetap tersimpan lokal di perangkat. Kuota AI tersisa: ${quota.remaining}/${quota.limit}.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final User? user = ref.watch(currentUserObjectProvider).valueOrNull;
    final int limit = user == null
        ? SubscriptionRepository.freeDailyAiQuota
        : SubscriptionRepository.dailyQuotaLimit(user);
    final int remaining = user == null
        ? 0
        : SubscriptionRepository.remainingQuotaToday(user);
    final bool isPremium =
        user != null && SubscriptionRepository.hasPremiumAccess(user);

    Uint8List? imageBytes;
    if (_pickedImage != null && _pickedImage!.dataUrl.contains(',')) {
      try {
        imageBytes = base64Decode(_pickedImage!.dataUrl.split(',').last);
      } catch (_) {
        imageBytes = null;
      }
    }

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.92,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 4,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pindai Struk',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'OCR lokal di perangkat → Perapian teks → Layar Verifikasi',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                StatusBadge(
                  label: 'Kuota AI $remaining/$limit',
                  color: remaining > 0 ? AppColors.primary : AppColors.risk,
                  softColor:
                      remaining > 0 ? AppColors.primarySoft : AppColors.riskSoft,
                ),
              ],
            ),
            const SizedBox(height: 14),
            AppCard(
              color: AppColors.background,
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.photo_library_outlined,
                        size: 20,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _pickedImage != null
                              ? _pickedImage!.fileName
                              : 'Pilih foto struk belanja (tetap di perangkat)',
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed:
                            WebFileHelper.supportsFilePicker ? _pickReceiptPhoto : null,
                        icon: const Icon(Icons.upload_outlined, size: 16),
                        label: Text(_pickedImage == null ? 'Pilih Foto' : 'Ganti'),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 38),
                        ),
                      ),
                    ],
                  ),
                  if (imageBytes != null) ...[
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.memory(
                        imageBytes,
                        height: 130,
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
              'Contoh teks struk OCR:',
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
                  onPressed: () => _applySampleReceipt(
                    'KOPI KENANGAN KAMPUS\n'
                    '23/11/2026\n'
                    'Kopi Kenangan Mantan (L)   24.000\n'
                    'Total Bayar                24.000\n'
                    'Pembayaran: QRIS DANA',
                  ),
                ),
                ActionChip(
                  label: const Text('Struk Indomaret'),
                  onPressed: () => _applySampleReceipt(
                    'INDOMARET POGUNG\n'
                    '23/11/2026\n'
                    'Roti Tawar + Air Mineral   21.500\n'
                    'Grand Total                21.500\n'
                    'BCA Debit',
                  ),
                ),
                ActionChip(
                  label: const Text('Struk Fotokopi Kampus'),
                  onPressed: () => _applySampleReceipt(
                    'FOTOKOPI JAYA ABADI\n'
                    'Jilid Skripsi & Print | 48.000\n'
                    'Total 48.000 Tunai',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _ocrController,
              maxLines: 5,
              style: const TextStyle(fontSize: 12.5, fontFamily: 'monospace'),
              decoration: const InputDecoration(
                labelText: 'Teks Hasil OCR Lokal',
                hintText:
                    'Tempel atau edit teks struk...\nContoh:\nWARTEG BAHARI\nTotal Bayar Rp 18.000\nQRIS',
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              AppCard(
                color: AppColors.riskSoft,
                borderColor: AppColors.risk.withValues(alpha: 0.35),
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _error!,
                      style: const TextStyle(
                        color: AppColors.risk,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (_quotaExhausted && !isPremium) ...[
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: () {
                          Navigator.of(context).pop();
                          context.push('/subscription');
                        },
                        child: const Text('Aktifkan Uji Coba 7 Hari / Premium'),
                      ),
                    ],
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _busy ? null : _processToVerification,
              icon: const Icon(Icons.document_scanner_outlined),
              label: Text(
                _busy ? 'Memproses Struk...' : 'Proses ke Layar Verifikasi',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
