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
import '../../services/ai/voice_transaction_parser.dart';
import 'verification_sheet.dart';

Future<void> startVoiceEntryFlow(BuildContext context, WidgetRef ref) async {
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
      child: const _VoiceEntrySheet(),
    ),
  );
}

class _VoiceEntrySheet extends ConsumerStatefulWidget {
  const _VoiceEntrySheet();

  @override
  ConsumerState<_VoiceEntrySheet> createState() => _VoiceEntrySheetState();
}

class _VoiceEntrySheetState extends ConsumerState<_VoiceEntrySheet> {
  final TextEditingController _transcriptController = TextEditingController();
  bool _listening = false;
  bool _busy = false;
  String? _error;
  bool _quotaExhausted = false;

  @override
  void dispose() {
    _transcriptController.dispose();
    super.dispose();
  }

  Future<void> _listenMic() async {
    if (!WebFileHelper.supportsWebSpeech) {
      setState(
        () => _error =
            'Pengenalan suara browser belum tersedia. Gunakan teks dikte atau contoh kalimat di bawah.',
      );
      return;
    }

    setState(() {
      _listening = true;
      _error = null;
    });
    final String? result = await WebFileHelper.listenIndonesianSpeech();
    if (!mounted) return;
    setState(() {
      _listening = false;
      if (result != null && result.trim().isNotEmpty) {
        _transcriptController.text = result.trim();
      } else {
        _error =
            'Suara belum tertangkap. Silakan coba bicara lagi atau ketik/pilih contoh kalimat.';
      }
    });
  }

  Future<void> _extractToVerification() async {
    setState(() {
      _error = null;
      _quotaExhausted = false;
    });

    final String text = _transcriptController.text.trim();
    if (text.isEmpty) {
      setState(() => _error = 'Ucapkan atau isi kalimat transaksi terlebih dahulu.');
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
              'Kuota AI harian (${quota.limit}/hari) sudah habis. Aktifkan Uji Coba 7 Hari atau upgrade Premium.';
        });
        return;
      }

      final ParsedVoiceDraft? draft = VoiceTransactionParser.parse(text);
      if (draft == null) {
        setState(
          () => _error =
              'Nominal tidak dikenali. Contoh: "Beli ayam geprek lima belas ribu pakai QRIS".',
        );
        return;
      }

      // Enforce zero-audio retention policy: clear buffer immediately after extraction.
      _transcriptController.clear();
      if (!mounted) return;
      final NavigatorState nav = Navigator.of(context);
      nav.pop();
      await showVerificationSheet(
        nav.context,
        sourceLabel: 'Catat Suara',
        initialType: draft.type,
        initialAmount: draft.amount,
        initialDescription: draft.description,
        initialDate: draft.date,
        suggestedCategoryKeyword: draft.suggestedCategoryKeyword,
        suggestedAccountKeyword: draft.suggestedAccountKeyword,
        helperNote:
            'Audio tidak disimpan di perangkat/server. Periksa nominal sebelum menekan Simpan. Kuota AI tersisa: ${quota.remaining}/${quota.limit}.',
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
                        'Catat Suara',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'Ucapkan pengeluaran → Ekstraksi AI → Layar Verifikasi',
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
              color: _listening ? AppColors.primarySoft : AppColors.background,
              borderColor:
                  _listening ? AppColors.primary : AppColors.border,
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: _listening ? AppColors.risk : AppColors.primary,
                      shape: BoxShape.circle,
                    ),
                    child: IconButton(
                      onPressed: _listening ? null : _listenMic,
                      icon: Icon(
                        _listening ? Icons.graphic_eq : Icons.mic_none_rounded,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _listening
                              ? 'Mendengarkan (Bahasa Indonesia)...'
                              : WebFileHelper.supportsWebSpeech
                                  ? 'Ketuk mikrofon untuk mulai merekam'
                                  : 'Dikte teks suara manual / contoh cepat',
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'Kebijakan tanpa simpan audio: rekaman tidak pernah disimpan.',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Contoh ucapan cepat:',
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
                  label: const Text('Ayam geprek 15rb QRIS'),
                  onPressed: () => setState(() {
                    _transcriptController.text =
                        'Beli ayam geprek lima belas ribu pakai QRIS';
                    _error = null;
                  }),
                ),
                ActionChip(
                  label: const Text('Kopi susu 25rb DANA'),
                  onPressed: () => setState(() {
                    _transcriptController.text =
                        'Beli kopi susu dua puluh lima ribu via DANA';
                    _error = null;
                  }),
                ),
                ActionChip(
                  label: const Text('Kiriman ortu 1,5jt BCA'),
                  onPressed: () => setState(() {
                    _transcriptController.text =
                        'Terima kiriman orang tua satu juta lima ratus ribu ke BCA';
                    _error = null;
                  }),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _transcriptController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Transkrip Suara',
                hintText: 'Contoh: Beli ayam geprek lima belas ribu pakai QRIS',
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
              onPressed: _busy ? null : _extractToVerification,
              icon: const Icon(Icons.auto_fix_high_rounded),
              label: Text(
                _busy ? 'Mengekstrak...' : 'Ekstrak ke Layar Verifikasi',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
