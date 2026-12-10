import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/config/env_config.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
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
  String _transcript = '';
  AiVoiceFormatResult? _preparedAudioResult;
  SpeechSessionHandle? _speechSession;
  bool _usingAudioRecorder = false;
  bool _holdingMic = false;
  bool _transcribing = false;
  bool _confirming = false;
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
    super.dispose();
  }

  Future<void> _onHoldStart() async {
    if (_holdingMic || _transcribing || _confirming) return;

    if (WebFileHelper.supportsWebSpeech) {
      setState(() {
        _usingAudioRecorder = false;
        _holdingMic = true;
        _transcript = '';
        _preparedAudioResult = null;
        _error = null;
      });
      _speechSession = WebFileHelper.startIndonesianSpeech(
        onResult: (text, isFinal) {
          if (!mounted) return;
          setState(() => _transcript = text);
        },
        onDone: (err) {
          if (!mounted) return;
          setState(() {
            _holdingMic = false;
            _speechSession = null;
            if (err != null && _transcript.trim().isEmpty) {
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
        _holdingMic = true;
        _transcript = '';
        _preparedAudioResult = null;
        _error = null;
      });
      final err = await WebFileHelper.startAudioRecording();
      if (!mounted) return;
      if (err != null) {
        setState(() {
          _usingAudioRecorder = false;
          _holdingMic = false;
          _error = err;
        });
      }
      return;
    }

    setState(() {
      _error = 'Mikrofon belum didukung di perangkat ini.';
    });
  }

  Future<void> _onHoldEnd() async {
    if (!_holdingMic) return;

    if (!_usingAudioRecorder) {
      _speechSession?.stop();
      setState(() => _holdingMic = false);
      return;
    }

    setState(() {
      _holdingMic = false;
      _usingAudioRecorder = false;
      _transcribing = true;
      _error = null;
    });

    final stopRes = await WebFileHelper.stopAudioRecording();
    if (!mounted) return;
    if (stopRes.audio == null) {
      setState(() {
        _transcribing = false;
        _error = stopRes.error ?? 'Suara belum terekam. Tahan tombol mic saat berbicara ya.';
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

    if (res.result == null) {
      setState(() {
        _transcribing = false;
        _error = res.error ?? 'Suara belum terbaca jelas. Coba tahan mic dan ulangi ya.';
      });
      return;
    }

    setState(() {
      _transcribing = false;
      _preparedAudioResult = res.result;
      _transcript = res.result!.draft.rawTranscript;
    });
  }

  Future<void> _confirm() async {
    if (_holdingMic || _transcribing || _confirming) return;

    final user = ref.read(currentUserProvider);
    if (user == null) return;

    setState(() {
      _error = null;
      _quotaExhausted = false;
    });

    if (SubscriptionRepository.remainingQuotaToday(user) <= 0) {
      final limit = SubscriptionRepository.dailyQuotaLimit(user);
      final isTrial = SubscriptionRepository.isTrialActive(user);
      setState(() {
        _quotaExhausted = true;
        _error = limit == 0
            ? 'Kuota AI belum aktif di paket Gratis. Aktifkan Coba Gratis 1 Bulan (5 kali/hari) atau langganan Premium (50 kali/hari).'
            : isTrial
                ? 'Kuota harian Coba Gratis ($limit/hari) sudah habis. Langganan Premium biar dapat 50 kali/hari.'
                : 'Kuota harian ($limit/hari) sudah habis. Coba lagi besok ya.';
      });
      return;
    }

    AiVoiceFormatResult? aiResult = _preparedAudioResult;
    if (aiResult == null) {
      final text = _transcript.trim();
      if (text.isEmpty) {
        setState(() => _error = 'Tahan tombol mikrofon untuk merekam suaramu dulu ya.');
        return;
      }
      setState(() => _confirming = true);
      final categories = ref.read(categoriesProvider).map((c) => c.name).toList();
      final accounts = ref.read(accountsProvider).map((a) => a.name).toList();
      aiResult = await GeminiTransactionService.formatVoiceTranscript(
        text,
        availableCategories: categories,
        availableAccounts: accounts,
      );
      if (!mounted) return;
      setState(() => _confirming = false);

      if (aiResult == null) {
        setState(() {
          _error =
              'Nominal transaksinya belum ketangkap. Coba tahan mic dan sebutkan nominalnya juga ya.';
        });
        return;
      }
    }

    final quota = ref.read(subscriptionRepoProvider).consumeAiQuota(user.id);
    final draft = aiResult.draft;
    final navigator = Navigator.of(context);
    navigator.pop();
    VerificationSheet.show(
      navigator.context,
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
    final isPaidPremium =
        user != null ? SubscriptionRepository.isPremiumActive(user) : false;
    final needsActivation = limit == 0;

    final canConfirm = !_holdingMic &&
        !_transcribing &&
        !_confirming &&
        (_preparedAudioResult != null || _transcript.trim().isNotEmpty);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SheetHandle(),
            const SizedBox(height: 12),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Catat Pakai Suara',
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                      letterSpacing: -0.3,
                    ),
                  ),
                ),
                StatusBadge(
                  label: 'Kuota $remaining/$limit',
                  color: remaining > 0 ? AppColors.primary : AppColors.risk,
                  softColor: remaining > 0 ? AppColors.primarySoft : AppColors.riskSoft,
                ),
              ],
            ),
            const SizedBox(height: 18),

            // Live / pre-confirm transcript box above the mic button
            AnimatedSize(
              duration: AppTheme.expressiveDuration,
              curve: Curves.easeOutCubic,
              child: Container(
                width: double.infinity,
                constraints: const BoxConstraints(minHeight: 74),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: _holdingMic
                      ? AppColors.primarySoft.withAlpha(140)
                      : AppColors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: _holdingMic ? AppColors.primary : AppColors.border,
                    width: _holdingMic ? 1.4 : 1,
                  ),
                ),
                alignment: Alignment.center,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: _transcribing
                      ? const Row(
                          key: ValueKey('transcribing'),
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ExpressiveLoadingIndicator(size: 20, color: AppColors.primary),
                            SizedBox(width: 10),
                            Text(
                              'Mengubah suaramu menjadi teks...',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        )
                      : Text(
                          _transcript.trim().isNotEmpty
                              ? '"${_transcript.trim()}"'
                              : (_holdingMic
                                  ? 'Sedang mendengarkan suaramu...'
                                  : 'Tahan tombol mikrofon di bawah sambil bicara'),
                          key: ValueKey('${_holdingMic}_$_transcript'),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: _transcript.trim().isNotEmpty ? 15 : 13.5,
                            fontWeight: _transcript.trim().isNotEmpty
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: _transcript.trim().isNotEmpty
                                ? AppColors.textPrimary
                                : AppColors.textSecondary,
                            height: 1.4,
                          ),
                        ),
                ),
              ),
            ),

            const SizedBox(height: 24),

            // Big center hold-to-record microphone button
            Center(
              child: Listener(
                onPointerDown: (_) => _onHoldStart(),
                onPointerUp: (_) => _onHoldEnd(),
                onPointerCancel: (_) => _onHoldEnd(),
                child: AnimatedScale(
                  scale: _holdingMic ? 1.08 : 1.0,
                  duration: const Duration(milliseconds: 220),
                  curve: AppTheme.expressiveSpringCurve,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    width: 96,
                    height: 96,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: _holdingMic
                            ? const [AppColors.risk, Color(0xFFFB7185)]
                            : const [AppColors.primary, AppColors.tertiary],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: (_holdingMic ? AppColors.risk : AppColors.primary)
                              .withValues(alpha: _holdingMic ? 0.38 : 0.26),
                          blurRadius: _holdingMic ? 28 : 18,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: _holdingMic
                          ? const Stack(
                              key: ValueKey('holding'),
                              alignment: Alignment.center,
                              children: [
                                ExpressiveLoadingIndicator(size: 62, color: Colors.white),
                                Icon(Icons.mic_rounded, color: Colors.white, size: 32),
                              ],
                            )
                          : const Icon(
                              Icons.mic_rounded,
                              key: ValueKey('idle'),
                              color: Colors.white,
                              size: 40,
                            ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              _holdingMic
                  ? 'Lepas tombol saat selesai bicara'
                  : 'Tahan untuk merekam',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: _holdingMic ? AppColors.risk : AppColors.textTertiary,
              ),
            ),

            if (needsActivation && _error == null) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Fitur AI butuh kuota aktif (0/0). Aktifkan Coba Gratis 1 Bulan (5/hari) atau Premium (50/hari) dulu ya.',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.onPrimaryContainer,
                      ),
                    ),
                    const SizedBox(height: 4),
                    TextButton(
                      onPressed: () {
                        Navigator.of(context).pop();
                        context.push('/subscription');
                      },
                      style: TextButton.styleFrom(padding: EdgeInsets.zero),
                      child: const Text('Aktifkan Coba Gratis 1 Bulan / Premium'),
                    ),
                  ],
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.riskSoft,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _error!,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.expense,
                      ),
                    ),
                    if (_quotaExhausted && !isPaidPremium) ...[
                      const SizedBox(height: 4),
                      TextButton(
                        onPressed: () {
                          Navigator.of(context).pop();
                          context.push('/subscription');
                        },
                        style: TextButton.styleFrom(padding: EdgeInsets.zero),
                        child: Text(
                          needsActivation
                              ? 'Aktifkan Coba Gratis 1 Bulan / Premium'
                              : 'Upgrade ke Premium (50/hari)',
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],

            const SizedBox(height: 22),
            if (_confirming) ...[
              const ExpressiveWavyProgress(
                value: null,
                color: AppColors.primary,
                height: 12,
              ),
              const SizedBox(height: 12),
            ],
            FilledButton.icon(
              onPressed: canConfirm ? _confirm : null,
              icon: _confirming
                  ? const ExpressiveLoadingIndicator(size: 18, color: Colors.white)
                  : const Icon(Icons.check_rounded, size: 20),
              label: Text(_confirming ? 'Memproses...' : 'Confirm'),
            ),
          ],
        ),
      ),
    );
  }
}
