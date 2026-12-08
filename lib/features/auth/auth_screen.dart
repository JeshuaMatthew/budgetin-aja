import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/expressive_shapes.dart';
import '../../data/providers.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  bool _isRegister = false;
  bool _obscure = true;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  int get _strengthLevel {
    final p = _passwordCtrl.text;
    if (p.length >= 10) return 3;
    if (p.length >= 8) return 2;
    if (p.length >= 6) return 1;
    return 0;
  }

  String get _strengthLabel {
    switch (_strengthLevel) {
      case 3:
        return 'Aman banget';
      case 2:
        return 'Lumayan';
      default:
        return 'Masih pendek';
    }
  }

  Color get _strengthColor {
    switch (_strengthLevel) {
      case 3:
        return AppColors.income;
      case 2:
        return AppColors.warning;
      default:
        return AppColors.expense;
    }
  }

  Future<void> _submit() async {
    setState(() => _error = null);

    if (_isRegister) {
      final nameErr = Validators.name(_nameCtrl.text);
      if (nameErr != null) {
        setState(() => _error = nameErr);
        return;
      }
    }
    final emailErr = Validators.email(_emailCtrl.text);
    if (emailErr != null) {
      setState(() => _error = emailErr);
      return;
    }
    final passErr = Validators.password(_passwordCtrl.text);
    if (passErr != null) {
      setState(() => _error = passErr);
      return;
    }

    setState(() => _loading = true);
    try {
      final repo = ref.read(authRepoProvider);
      final user = _isRegister
          ? await repo.register(
              name: _nameCtrl.text,
              email: _emailCtrl.text,
              password: _passwordCtrl.text,
            )
          : await repo.login(
              email: _emailCtrl.text,
              password: _passwordCtrl.text,
            );
      if (!mounted) return;
      ref.read(currentUserIdProvider.notifier).state = user.id;
      context.go(user.onboarded ? '/home' : '/onboarding');
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loginGoogle() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      var cloud = ref.read(firebaseSyncProvider);
      if (!cloud.firebaseAvailable) {
        await ref.read(firebaseSyncProvider.notifier).initialize();
        if (!mounted) return;
        cloud = ref.read(firebaseSyncProvider);
      }
      if (!cloud.firebaseAvailable) {
        throw Exception(
          'Layanan Google / Firebase belum terhubung. Periksa konfigurasi .env lalu muat ulang.',
        );
      }
      final user = await ref.read(firebaseSyncProvider.notifier).signInWithGoogle();
      if (!mounted) return;
      context.go(user.onboarded ? '/home' : '/onboarding');
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cloud = ref.watch(firebaseSyncProvider);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        minimum: const EdgeInsets.only(top: 12),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Column(
                    children: [
                      AppBrandIcon(size: 84),
                      SizedBox(height: 18),
                      Text(
                        'Budgetin Aja',
                        style: TextStyle(
                          fontSize: 33,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                          letterSpacing: -1.05,
                          height: 1.1,
                        ),
                      ),
                      SizedBox(height: 8),
                      Text(
                        'Biar uang saku & pengeluaran kuliah tetap tenang sampai akhir bulan.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14.5,
                          color: AppColors.textSecondary,
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  AppCard(
                    padding: const EdgeInsets.all(24),
                    radius: 30,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SegmentedChoice<bool>(
                          value: _isRegister,
                          options: const [
                            (false, 'Masuk'),
                            (true, 'Daftar'),
                          ],
                          onChanged: (val) {
                            setState(() {
                              _isRegister = val;
                              _error = null;
                            });
                          },
                        ),
                        const SizedBox(height: 20),
                        if (_isRegister) ...[
                          TextField(
                            controller: _nameCtrl,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: 'Nama panggilan / lengkap',
                              hintText: 'Contoh: Budi Santoso',
                              prefixIcon: Icon(Icons.person_outline, size: 19),
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],
                        TextField(
                          controller: _emailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            labelText: 'Email',
                            hintText: 'nama@kampus.ac.id',
                            prefixIcon: Icon(Icons.mail_outline, size: 19),
                          ),
                        ),
                        const SizedBox(height: 14),
                        TextField(
                          controller: _passwordCtrl,
                          obscureText: _obscure,
                          onChanged: (_) => setState(() {}),
                          onSubmitted: (_) => _submit(),
                          decoration: InputDecoration(
                            labelText: 'Kata sandi',
                            hintText: 'Minimal 6 karakter',
                            prefixIcon: const Icon(Icons.lock_outline, size: 19),
                            suffixIcon: IconButton(
                              onPressed: () => setState(() => _obscure = !_obscure),
                              icon: Icon(
                                _obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                                size: 19,
                              ),
                              tooltip: _obscure ? 'Lihat sandi' : 'Sembunyikan sandi',
                            ),
                          ),
                        ),
                        if (_isRegister && _passwordCtrl.text.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Row(
                            children: List.generate(3, (idx) {
                              final filled = idx < _strengthLevel;
                              return Expanded(
                                child: Container(
                                  height: 6,
                                  margin: EdgeInsets.only(right: idx < 2 ? 6 : 0),
                                  decoration: BoxDecoration(
                                    color: filled ? _strengthColor : AppColors.surfaceMuted,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                ),
                              );
                            }),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Keamanan sandi: $_strengthLabel',
                            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                          ),
                        ],
                        if (_error != null) ...[
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                            decoration: BoxDecoration(
                              color: AppColors.expenseSoft,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Text(
                              _error!,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.expense,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 20),
                        if (_loading) ...[
                          const ExpressiveWavyProgress(
                            value: null,
                            color: AppColors.primary,
                            height: 12,
                          ),
                          const SizedBox(height: 12),
                        ],
                        ElevatedButton(
                          onPressed: _loading ? null : _submit,
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 220),
                            child: _loading
                                ? const Row(
                                    key: ValueKey('loading'),
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      ExpressiveLoadingIndicator(
                                        size: 22,
                                        color: AppColors.primary,
                                      ),
                                      SizedBox(width: 8),
                                      Text('Sebentar ya...'),
                                    ],
                                  )
                                : Text(
                                    _isRegister ? 'Buat Akun' : 'Masuk',
                                    key: ValueKey(_isRegister),
                                  ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            const Expanded(child: Divider(height: 1)),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              child: Text(
                                'atau',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textTertiary,
                                ),
                              ),
                            ),
                            const Expanded(child: Divider(height: 1)),
                          ],
                        ),
                        const SizedBox(height: 18),
                        OutlinedButton.icon(
                          onPressed: _loading ? null : _loginGoogle,
                          icon: const _GoogleMarkIcon(size: 18),
                          label: Text(
                            _isRegister
                                ? 'Daftar dengan Google'
                                : 'Masuk dengan Google',
                          ),
                          style: OutlinedButton.styleFrom(
                            backgroundColor: AppColors.surface,
                            foregroundColor: AppColors.textPrimary,
                            minimumSize: const Size.fromHeight(50),
                          ),
                        ),
                        if (!cloud.firebaseAvailable) ...[
                          const SizedBox(height: 8),
                          const Text(
                            'Menunggu koneksi layanan Google...',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: AppColors.textTertiary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GoogleMarkIcon extends StatelessWidget {
  const _GoogleMarkIcon({this.size = 18});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _GoogleMarkPainter()),
    );
  }
}

class _GoogleMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final stroke = w * 0.20;
    final rect = Rect.fromLTWH(
      stroke / 2,
      stroke / 2,
      w - stroke,
      h - stroke,
    );

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    // Red (top)
    paint.color = const Color(0xFFEA4335);
    canvas.drawArc(rect, -2.55, 1.85, false, paint);
    // Yellow (left)
    paint.color = const Color(0xFFFBBC05);
    canvas.drawArc(rect, 2.35, 1.40, false, paint);
    // Green (bottom)
    paint.color = const Color(0xFF34A853);
    canvas.drawArc(rect, 0.72, 1.65, false, paint);
    // Blue (right arc + crossbar)
    paint.color = const Color(0xFF4285F4);
    canvas.drawArc(rect, -0.08, 0.85, false, paint);
    canvas.drawLine(
      Offset(w * 0.52, h * 0.50),
      Offset(w - stroke * 0.15, h * 0.50),
      paint..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
