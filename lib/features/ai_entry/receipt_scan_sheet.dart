import 'dart:convert';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/config/env_config.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/web_file_helper.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/expressive_shapes.dart';
import '../../core/widgets/privacy_consent_sheet.dart';
import '../../data/providers.dart';
import '../../data/subscription_repository.dart';
import '../../services/ai/gemini_transaction_service.dart';
import 'verification_sheet.dart';

class ReceiptScanSheet {
  ReceiptScanSheet._();

  static Future<void> startFlow(BuildContext context, WidgetRef ref) async {
    final user = ref.read(currentUserProvider);
    if (user == null) return;
    if (!user.privacyConsentAccepted) {
      final ok = await PrivacyConsentSheet.show(context);
      if (!ok || !context.mounted) return;
      ref.read(subscriptionRepoProvider).acceptPrivacyConsent(user.id);
    }
    if (!context.mounted) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => const ReceiptCameraScreen()),
    );
  }
}

class ReceiptCameraScreen extends ConsumerStatefulWidget {
  const ReceiptCameraScreen({super.key});

  @override
  ConsumerState<ReceiptCameraScreen> createState() => _ReceiptCameraScreenState();
}

class _ReceiptCameraScreenState extends ConsumerState<ReceiptCameraScreen> {
  List<CameraDescription> _cameras = const [];
  int _cameraIdx = 0;
  CameraController? _controller;
  bool _initializingCamera = true;
  String? _cameraError;
  bool _flashOn = false;

  PickedImageFile? _capturedImage;
  bool _takingPicture = false;
  bool _processingAi = false;
  String? _error;
  bool _quotaExhausted = false;

  @override
  void initState() {
    super.initState();
    EnvConfig.load();
    _initCamera();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _initCamera() async {
    setState(() {
      _initializingCamera = true;
      _cameraError = null;
    });
    try {
      final cams = await availableCameras();
      if (!mounted) return;
      if (cams.isEmpty) {
        setState(() {
          _cameras = const [];
          _initializingCamera = false;
          _cameraError = 'Kamera tidak ditemukan di perangkat ini.';
        });
        return;
      }
      final backIdx = cams.indexWhere((c) => c.lensDirection == CameraLensDirection.back);
      _cameras = cams;
      _cameraIdx = backIdx >= 0 ? backIdx : 0;
      await _startController(_cameras[_cameraIdx]);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _initializingCamera = false;
        _cameraError = 'Tidak bisa membuka kamera. Pastikan izin kamera aktif.';
      });
    }
  }

  Future<void> _startController(CameraDescription desc) async {
    final prev = _controller;
    _controller = null;
    await prev?.dispose();

    final next = CameraController(
      desc,
      ResolutionPreset.high,
      enableAudio: false,
    );
    try {
      await next.initialize();
      if (!mounted) {
        await next.dispose();
        return;
      }
      setState(() {
        _controller = next;
        _initializingCamera = false;
        _cameraError = null;
      });
    } catch (_) {
      await next.dispose();
      if (!mounted) return;
      setState(() {
        _initializingCamera = false;
        _cameraError = 'Gagal memulai pratinjau kamera. Kamu tetap bisa buka galeri.';
      });
    }
  }

  Future<void> _switchCamera() async {
    if (_cameras.length < 2) return;
    setState(() => _initializingCamera = true);
    _cameraIdx = (_cameraIdx + 1) % _cameras.length;
    await _startController(_cameras[_cameraIdx]);
  }

  Future<void> _toggleFlash() async {
    final ctrl = _controller;
    if (ctrl == null || !ctrl.value.isInitialized) return;
    try {
      final next = !_flashOn;
      await ctrl.setFlashMode(next ? FlashMode.torch : FlashMode.off);
      if (mounted) setState(() => _flashOn = next);
    } catch (_) {}
  }

  Future<void> _takePhoto() async {
    final ctrl = _controller;
    if (ctrl == null || !ctrl.value.isInitialized || _takingPicture) return;
    setState(() {
      _takingPicture = true;
      _error = null;
    });
    try {
      final xfile = await ctrl.takePicture();
      final bytes = await xfile.readAsBytes();
      if (!mounted) return;
      if (bytes.isEmpty) {
        setState(() {
          _takingPicture = false;
          _error = 'Gagal mengambil gambar. Coba lagi ya.';
        });
        return;
      }
      final b64 = base64Encode(bytes);
      setState(() {
        _takingPicture = false;
        _capturedImage = PickedImageFile(
          fileName: xfile.name.isNotEmpty ? xfile.name : 'foto_struk.jpg',
          dataUrl: 'data:image/jpeg;base64,$b64',
        );
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _takingPicture = false;
        _error = 'Gagal mengambil foto dari kamera.';
      });
    }
  }

  Future<void> _pickFromGallery() async {
    final picked = await WebFileHelper.pickImageAsDataUrl(useCamera: false);
    if (picked == null || !mounted) return;
    setState(() {
      _capturedImage = picked;
      _error = null;
    });
  }

  Future<void> _processWithAi() async {
    final imageDataUrl = _capturedImage?.dataUrl;
    if (imageDataUrl == null || imageDataUrl.isEmpty) return;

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

    setState(() => _processingAi = true);
    final categories = ref.read(categoriesProvider).map((c) => c.name).toList();
    final accounts = ref.read(accountsProvider).map((a) => a.name).toList();

    final aiResult = await GeminiTransactionService.formatReceipt(
      imageDataUrl: imageDataUrl,
      availableCategories: categories,
      availableAccounts: accounts,
    );

    if (!mounted) return;
    setState(() => _processingAi = false);

    if (aiResult == null) {
      setState(() {
        _error = !EnvConfig.hasGeminiApiKey
            ? 'GEMINI_API_KEY di file .env belum diisi.'
            : 'Total belanja di struk belum terbaca. Pastikan foto struk jelas lalu coba lagi ya.';
      });
      return;
    }

    final quota = ref.read(subscriptionRepoProvider).consumeAiQuota(user.id);
    final draft = aiResult.draft;
    final navigator = Navigator.of(context);
    navigator.pop();
    VerificationSheet.show(
      navigator.context,
      VerificationDraft(
        sourceLabel: aiResult.usedCloudAi ? 'Foto Struk • Gemini AI' : 'Foto Struk',
        initialType: draft.type,
        initialAmount: draft.amount,
        initialDescription: draft.description,
        initialDate: draft.date,
        initialItems: draft.items,
        suggestedCategoryKeyword: draft.suggestedCategoryKeyword,
        suggestedAccountKeyword: draft.suggestedAccountKeyword,
        helperNote:
            '${aiResult.note ?? draft.confidenceNote} Sisa kuota hari ini: ${quota.remaining}/${quota.limit}.',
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

    return Scaffold(
      backgroundColor: const Color(0xFF0A0D18),
      body: SafeArea(
        minimum: const EdgeInsets.only(top: 8),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(
                children: [
                  IconButton.filledTonal(
                    onPressed: _processingAi ? null : () => Navigator.of(context).pop(),
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.white.withAlpha(30),
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.close_rounded),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Foto Struk Belanja',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  StatusBadge(
                    label: 'Kuota $remaining/$limit',
                    color: Colors.white,
                    softColor: Colors.white.withAlpha(36),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(28),
                  child: Container(
                    color: const Color(0xFF14192B),
                    width: double.infinity,
                    child: _capturedImage != null
                        ? _buildPreview()
                        : _buildLiveCamera(),
                  ),
                ),
              ),
            ),
            if (needsActivation && _error == null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: Container(
                  width: double.infinity,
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
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: Container(
                  width: double.infinity,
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
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              child: _capturedImage != null
                  ? _buildPreviewControls()
                  : _buildCameraControls(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLiveCamera() {
    if (_initializingCamera) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ExpressiveLoadingIndicator(size: 48, color: Colors.white),
            SizedBox(height: 12),
            Text(
              'Membuka kamera...',
              style: TextStyle(color: Colors.white70, fontSize: 13.5),
            ),
          ],
        ),
      );
    }

    final ctrl = _controller;
    if (ctrl == null || !ctrl.value.isInitialized) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.videocam_off_outlined, size: 46, color: Colors.white54),
              const SizedBox(height: 12),
              Text(
                _cameraError ?? 'Kamera belum tersedia.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70, fontSize: 14),
              ),
              const SizedBox(height: 16),
              FilledButton.tonalIcon(
                onPressed: _pickFromGallery,
                icon: const Icon(Icons.photo_library_rounded, size: 18),
                label: const Text('Buka Galeri'),
              ),
            ],
          ),
        ),
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: ctrl.value.previewSize?.height ?? 720,
            height: ctrl.value.previewSize?.width ?? 1280,
            child: CameraPreview(ctrl),
          ),
        ),
        Positioned(
          top: 12,
          right: 12,
          child: IconButton.filledTonal(
            onPressed: _toggleFlash,
            style: IconButton.styleFrom(
              backgroundColor: Colors.black.withAlpha(110),
              foregroundColor: _flashOn ? Colors.amber : Colors.white,
            ),
            icon: Icon(_flashOn ? Icons.flash_on_rounded : Icons.flash_off_rounded),
          ),
        ),
      ],
    );
  }

  Widget _buildPreview() {
    final dataUrl = _capturedImage!.dataUrl;
    if (dataUrl.startsWith('data:image/') && dataUrl.contains(',')) {
      return Image.memory(
        base64Decode(dataUrl.split(',').last),
        fit: BoxFit.contain,
      );
    }
    return const SizedBox.shrink();
  }

  Widget _buildCameraControls() {
    final canShoot = _controller != null && _controller!.value.isInitialized && !_takingPicture;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton.filledTonal(
              onPressed: _pickFromGallery,
              style: IconButton.styleFrom(
                backgroundColor: Colors.white.withAlpha(32),
                foregroundColor: Colors.white,
                minimumSize: const Size(54, 54),
              ),
              icon: const Icon(Icons.photo_library_rounded, size: 24),
            ),
            const SizedBox(height: 6),
            const Text(
              'Galeri',
              style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ],
        ),
        GestureDetector(
          onTap: canShoot ? _takePhoto : null,
          child: Container(
            width: 78,
            height: 78,
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 4),
            ),
            child: Container(
              decoration: BoxDecoration(
                color: canShoot ? Colors.white : Colors.white38,
                shape: BoxShape.circle,
              ),
              child: _takingPicture
                  ? const Center(
                      child: ExpressiveLoadingIndicator(size: 28, color: AppColors.primary),
                    )
                  : const Icon(Icons.camera_alt_rounded, color: AppColors.primary, size: 30),
            ),
          ),
        ),
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton.filledTonal(
              onPressed: _cameras.length >= 2 ? _switchCamera : null,
              style: IconButton.styleFrom(
                backgroundColor: Colors.white.withAlpha(32),
                foregroundColor: Colors.white,
                disabledBackgroundColor: Colors.white.withAlpha(14),
                disabledForegroundColor: Colors.white30,
                minimumSize: const Size(54, 54),
              ),
              icon: const Icon(Icons.cameraswitch_rounded, size: 24),
            ),
            const SizedBox(height: 6),
            const Text(
              'Putar',
              style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPreviewControls() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_processingAi) ...[
          const ExpressiveWavyProgress(
            value: null,
            color: AppColors.primary,
            trackColor: Colors.white24,
            height: 12,
          ),
          const SizedBox(height: 12),
        ],
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _processingAi
                    ? null
                    : () => setState(() {
                          _capturedImage = null;
                          _error = null;
                        }),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Colors.white38),
                ),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Foto Ulang'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: FilledButton.icon(
                onPressed: _processingAi ? null : _processWithAi,
                icon: _processingAi
                    ? const ExpressiveLoadingIndicator(size: 18, color: Colors.white)
                    : const Icon(Icons.auto_awesome_rounded, size: 18),
                label: Text(_processingAi ? 'Membaca struk...' : 'Baca & Format AI'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
