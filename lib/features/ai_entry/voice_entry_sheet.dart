import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/expressive_motion.dart';
import '../../core/utils/web_file_helper.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/expressive_shapes.dart';
import '../../core/widgets/privacy_consent_sheet.dart';
import '../../data/providers.dart';
import '../../data/subscription_repository.dart';
import '../../services/ai/voice_transaction_parser.dart';
import 'verification_sheet.dart';

class VoiceEntrySheet extends ConsumerStatefulWidget {
  const VoiceEntrySheet({super.key});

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
      builder: (_) => const VoiceEntrySheet(),
    );
  }

  @override
  ConsumerState<VoiceEntrySheet> createState() => _VoiceEntrySheetState();
}

class _VoiceEntrySheetState extends ConsumerState<VoiceEntrySheet> {
  final _transcriptCtrl = TextEditingController();
  bool _listening = false;
  String? _error;
  bool _quotaExhausted = false;

  @override
  void dispose() {
    _transcriptCtrl.dispose();
    super.dispose();
  }

  Future<void> _listenMic() async {
    if (!WebFileHelper.supportsWebSpeech) {
      setState(() {
        _error =
            'Mikrofon browser belum bisa dipakai. Ketik langsung atau pilih contoh ucapan di bawah ya.';
      });
      return;
    }
    setState(() {
      _listening = true;
      _error = null;
    });
    final res = await WebFileHelper.listenIndonesianSpeech();
    if (!mounted) return;
    setState(() => _listening = false);
    if (res != null && res.trim().isNotEmpty) {
      setState(() => _transcriptCtrl.text = res.trim());
    } else {
      setState(() {
        _error =
            'Suara belum kedengaran. Coba ulangi lagi atau pilih contoh ucapan di bawah.';
      });
    }
  }

  void _extract() {
    setState(() {
      _error = null;
      _quotaExhausted = false;
    });
    final text = _transcriptCtrl.text.trim();
    if (text.isEmpty) {
      setState(() => _error = 'Ngomong atau ketik dulu pengeluarannya ya.');
      return;
    }
    final user = ref.read(currentUserProvider);
    if (user == null) return;

    final quota = ref.read(subscriptionRepoProvider).consumeAiQuota(user.id);
    if (!quota.allowed) {
      setState(() {
        _quotaExhausted = true;
        _error =
            'Kuota harian (${quota.limit}/hari) sudah habis. Coba gratis 7 hari atau langganan Premium biar lebih leluasa.';
      });
      return;
    }

    final draft = VoiceTransactionParser.parse(text);
    if (draft == null) {
      setState(() {
        _error =
            'Angkanya belum ketangkap. Coba bilang misalnya: "Beli ayam geprek lima belas ribu pakai QRIS".';
      });
      return;
    }

    // Zero-audio retention: clear transcript buffer immediately.
    _transcriptCtrl.clear();
    Navigator.of(context).pop();
    VerificationSheet.show(
      context,
      VerificationDraft(
        sourceLabel: 'Catat Suara',
        initialType: draft.type,
        initialAmount: draft.amount,
        initialDescription: draft.description,
        initialDate: draft.date,
        suggestedCategoryKeyword: draft.suggestedCategoryKeyword,
        suggestedAccountKeyword: draft.suggestedAccountKeyword,
        helperNote:
            'Suaramu nggak pernah disimpan. Cek lagi angkanya sebelum simpan ya. Sisa kuota hari ini: ${quota.remaining}/${quota.limit}.',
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
                          'Catat Pakai Suara',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                            letterSpacing: -0.3,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Ngomong aja belinya apa, nanti langsung jadi draf catatan',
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
                backgroundColor: _listening ? AppColors.primarySoft : AppColors.surfaceContainerLow,
                borderColor: _listening ? AppColors.primary : null,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        GestureDetector(
                          onTap: _listening ? null : _listenMic,
                          child: _listening
                              ? const ExpressiveLoadingIndicator(
                                  size: 46,
                                  color: AppColors.risk,
                                )
                              : Container(
                                  width: 48,
                                  height: 48,
                                  decoration: BoxDecoration(
                                    color: AppColors.primary,
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                  child: const Icon(
                                    Icons.mic_rounded,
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
                                    ? 'Lagi mendengarkan suaramu...'
                                    : WebFileHelper.supportsWebSpeech
                                        ? 'Ketuk tombol mikrofon buat mulai'
                                        : 'Ketik atau pilih contoh ucapan di bawah',
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              const Text(
                                'Tenang, suaramu nggak pernah disimpan.',
                                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (_listening) ...[
                      const SizedBox(height: 12),
                      const ExpressiveWavyProgress(
                        value: null,
                        color: AppColors.primary,
                        trackColor: Colors.white,
                        height: 12,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Atau coba contoh ucapan:',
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
                      _transcriptCtrl.text = 'Beli ayam geprek lima belas ribu pakai QRIS';
                      _error = null;
                    }),
                  ),
                  ActionChip(
                    label: const Text('Kopi susu 25rb DANA'),
                    onPressed: () => setState(() {
                      _transcriptCtrl.text = 'Beli kopi susu dua puluh lima ribu via DANA';
                      _error = null;
                    }),
                  ),
                  ActionChip(
                    label: const Text('Kiriman ortu 1,5jt BCA'),
                    onPressed: () => setState(() {
                      _transcriptCtrl.text =
                          'Terima kiriman orang tua satu juta lima ratus ribu ke BCA';
                      _error = null;
                    }),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _transcriptCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Hasil ucapan',
                  hintText: 'Contoh: Beli ayam geprek lima belas ribu pakai QRIS',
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
                onPressed: _extract,
                icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                label: const Text('Ubah Jadi Transaksi'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
