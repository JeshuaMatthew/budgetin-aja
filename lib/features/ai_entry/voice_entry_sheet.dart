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
  SpeechSessionHandle? _speechSession;
  bool _usingAudioRecorder = false;
  bool _listening = false;
  bool _formattingAi = false;
  String? _error;
  bool _quotaExhausted = false;

  @override
  void initState() {
    super.initState();
    EnvConfig.load();
  }

  @override
  void dispose() {
    _speechSession?.cancel();
    if (_usingAudioRecorder) {
      WebFileHelper.cancelAudioRecording();
    }
    _transcriptCtrl.dispose();
    super.dispose();
  }

  Future<void> _toggleMic() async {
    if (_listening) {
      if (_usingAudioRecorder) {
        await _stopAudioRecorderAndFormat();
      } else {
        _speechSession?.stop();
        setState(() => _listening = false);
      }
      return;
    }

    if (WebFileHelper.supportsWebSpeech) {
      setState(() {
        _usingAudioRecorder = false;
        _listening = true;
        _error = null;
      });

      _speechSession = WebFileHelper.startIndonesianSpeech(
        onResult: (text, isFinal) {
          if (!mounted) return;
          setState(() {
            _transcriptCtrl.text = text;
            _transcriptCtrl.selection = TextSelection.collapsed(
              offset: _transcriptCtrl.text.length,
            );
          });
        },
        onDone: (err) {
          if (!mounted) return;
          setState(() {
            _listening = false;
            _speechSession = null;
            if (err != null && _transcriptCtrl.text.trim().isEmpty) {
              _error = err;
            }
          });
        },
      );
      return;
    }

    if (WebFileHelper.supportsAudioRecorder) {
      setState(() {
        _usingAudioRecorder = true;
        _listening = true;
        _error = null;
      });
      final err = await WebFileHelper.startAudioRecording();
      if (!mounted) return;
      if (err != null) {
        setState(() {
          _usingAudioRecorder = false;
          _listening = false;
          _error = err;
        });
      }
      return;
    }

    setState(() {
      _error =
          'Mikrofon belum didukung di perangkat/browser ini. Ketik langsung di kolom bawah ya.';
    });
  }

  Future<void> _stopAudioRecorderAndFormat() async {
    setState(() {
      _listening = false;
      _usingAudioRecorder = false;
      _formattingAi = true;
      _error = null;
    });

    final stopRes = await WebFileHelper.stopAudioRecording();
    if (!mounted) return;
    if (stopRes.audio == null) {
      setState(() {
        _formattingAi = false;
        _error = stopRes.error ?? 'Suara belum terekam. Coba ulangi lagi ya.';
      });
      return;
    }

    final user = ref.read(currentUserProvider);
    if (user == null) {
      setState(() => _formattingAi = false);
      return;
    }

    if (SubscriptionRepository.remainingQuotaToday(user) <= 0) {
      final limit = SubscriptionRepository.dailyQuotaLimit(user);
      setState(() {
        _formattingAi = false;
        _quotaExhausted = true;
        _error =
            'Kuota harian ($limit/hari) sudah habis. Coba gratis 7 hari atau langganan Premium biar lebih leluasa.';
      });
      return;
    }

    final categories = ref.read(categoriesProvider).map((c) => c.name).toList();
    final accounts = ref.read(accountsProvider).map((a) => a.name).toList();

    final res = await GeminiTransactionService.formatVoiceAudio(
      stopRes.audio!,
      availableCategories: categories,
      availableAccounts: accounts,
    );
    if (!mounted) return;
    setState(() => _formattingAi = false);

    if (res.result == null) {
      setState(() => _error = res.error ?? 'Gagal memproses rekaman suara.');
      return;
    }

    final aiResult = res.result!;
    final quota = ref.read(subscriptionRepoProvider).consumeAiQuota(user.id);
    final draft = aiResult.draft;

    _transcriptCtrl.clear();
    Navigator.of(context).pop();
    VerificationSheet.show(
      context,
      VerificationDraft(
        sourceLabel: 'Catat Suara • Gemini AI',
        initialType: draft.type,
        initialAmount: draft.amount,
        initialDescription: draft.description,
        initialDate: draft.date,
        suggestedCategoryKeyword: draft.suggestedCategoryKeyword,
        suggestedAccountKeyword: draft.suggestedAccountKeyword,
        helperNote:
            'Terdengar: "${draft.rawTranscript}". ${aiResult.note ?? ''} Sisa kuota hari ini: ${quota.remaining}/${quota.limit}.',
      ),
    );
  }

  Future<void> _extract() async {
    if (_listening) {
      _speechSession?.stop();
      setState(() => _listening = false);
    }

    setState(() {
      _error = null;
      _quotaExhausted = false;
    });

    final text = _transcriptCtrl.text.trim();
    if (text.isEmpty) {
      setState(() => _error = 'Rekam suaramu atau ketik dulu pengeluarannya ya.');
      return;
    }

    final user = ref.read(currentUserProvider);
    if (user == null) return;

    if (SubscriptionRepository.remainingQuotaToday(user) <= 0) {
      final limit = SubscriptionRepository.dailyQuotaLimit(user);
      setState(() {
        _quotaExhausted = true;
        _error =
            'Kuota harian ($limit/hari) sudah habis. Coba gratis 7 hari atau langganan Premium biar lebih leluasa.';
      });
      return;
    }

    setState(() => _formattingAi = true);
    final categories = ref.read(categoriesProvider).map((c) => c.name).toList();
    final accounts = ref.read(accountsProvider).map((a) => a.name).toList();

    final aiResult = await GeminiTransactionService.formatVoiceTranscript(
      text,
      availableCategories: categories,
      availableAccounts: accounts,
    );

    if (!mounted) return;
    setState(() => _formattingAi = false);

    if (aiResult == null) {
      setState(() {
        _error =
            'Nominal transaksinya belum ketangkap. Coba sebutkan nominalnya juga, misalnya: "Beli ayam geprek lima belas ribu pakai QRIS".';
      });
      return;
    }

    final quota = ref.read(subscriptionRepoProvider).consumeAiQuota(user.id);
    final draft = aiResult.draft;

    // Zero-audio retention: clear transcript buffer immediately.
    _transcriptCtrl.clear();
    Navigator.of(context).pop();
    VerificationSheet.show(
      context,
      VerificationDraft(
        sourceLabel: aiResult.usedCloudAi ? 'Catat Suara • Gemini AI' : 'Catat Suara',
        initialType: draft.type,
        initialAmount: draft.amount,
        initialDescription: draft.description,
        initialDate: draft.date,
        suggestedCategoryKeyword: draft.suggestedCategoryKeyword,
        suggestedAccountKeyword: draft.suggestedAccountKeyword,
        helperNote:
            '${aiResult.note ?? 'Suaramu nggak pernah disimpan.'} Sisa kuota hari ini: ${quota.remaining}/${quota.limit}.',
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
                          onTap: _formattingAi ? null : _toggleMic,
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 240),
                            transitionBuilder: (child, anim) => ScaleTransition(
                              scale: anim,
                              child: FadeTransition(opacity: anim, child: child),
                            ),
                            child: _listening
                                ? const Stack(
                                    key: ValueKey('mic_stop'),
                                    alignment: Alignment.center,
                                    children: [
                                      ExpressiveLoadingIndicator(
                                        size: 50,
                                        color: AppColors.risk,
                                      ),
                                      Icon(
                                        Icons.stop_rounded,
                                        color: Colors.white,
                                        size: 20,
                                      ),
                                    ],
                                  )
                                : Container(
                                    key: const ValueKey('mic_start'),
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
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _listening
                                    ? 'Sedang merekam... Ketuk lagi untuk berhenti'
                                    : WebFileHelper.supportsMicRecording
                                        ? 'Ketuk tombol mikrofon untuk mulai rekam'
                                        : 'Mikrofon belum tersedia di perangkat ini',
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                EnvConfig.hasGeminiApiKey
                                    ? 'Suara diubah ke teks lalu diformat oleh Gemini AI.'
                                    : 'Suara diubah ke teks lalu diformat ke data transaksi.',
                                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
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
              if (_formattingAi) ...[
                const ExpressiveWavyProgress(
                  value: null,
                  color: AppColors.primary,
                  height: 12,
                ),
                const SizedBox(height: 12),
              ],
              FilledButton.icon(
                onPressed: _formattingAi ? null : _extract,
                icon: _formattingAi
                    ? const ExpressiveLoadingIndicator(size: 18, color: Colors.white)
                    : const Icon(Icons.auto_awesome_rounded, size: 18),
                label: Text(_formattingAi ? 'AI lagi memformat catatanmu...' : 'Format dengan AI'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
