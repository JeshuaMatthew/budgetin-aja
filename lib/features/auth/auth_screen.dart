import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/validators.dart';
import '../../data/app_database.dart';
import '../../data/providers.dart';
import '../../state/notification_providers.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _name = TextEditingController();
  final TextEditingController _email = TextEditingController();
  final TextEditingController _password = TextEditingController();

  bool _isRegister = false;
  bool _obscure = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _error = null);
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _busy = true);
    try {
      final repo = ref.read(authRepositoryProvider);
      final User user = _isRegister
          ? await repo.register(
              name: _name.text,
              email: _email.text,
              password: _password.text,
            )
          : await repo.login(
              email: _email.text,
              password: _password.text,
            );
      ref.read(currentUserProvider.notifier).setId(user.id);
      await ref.read(notificationControllerProvider).syncForCurrentUser();
      if (!mounted) return;
      context.go(user.onboarded ? '/home' : '/onboarding');
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _loginDemo() async {
    setState(() {
      _error = null;
      _busy = true;
    });
    try {
      final User user = await ref.read(authRepositoryProvider).login(
            email: 'demo@kampus.ac.id',
            password: 'demo123',
          );
      ref.read(currentUserProvider.notifier).setId(user.id);
      await ref.read(notificationControllerProvider).syncForCurrentUser();
      if (!mounted) return;
      context.go(user.onboarded ? '/home' : '/onboarding');
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  ({int level, String label, Color color}) _passwordStrength(String raw) {
    int score = 0;
    if (raw.length >= 6) score++;
    if (raw.length >= 10) score++;
    final bool hasLetter = RegExp(r'[A-Za-z]').hasMatch(raw);
    final bool hasDigit = RegExp(r'[0-9]').hasMatch(raw);
    final bool hasSymbol = RegExp(r'[^A-Za-z0-9]').hasMatch(raw);
    final bool mixedCase =
        RegExp(r'[a-z]').hasMatch(raw) && RegExp(r'[A-Z]').hasMatch(raw);
    if (hasLetter && hasDigit) score++;
    if (hasSymbol || mixedCase) score++;

    if (score <= 1) {
      return (level: 1, label: 'Lemah', color: AppColors.risk);
    }
    if (score == 2) {
      return (level: 2, label: 'Sedang', color: AppColors.warning);
    }
    return (level: 3, label: 'Kuat', color: AppColors.safe);
  }

  @override
  Widget build(BuildContext context) {
    final strength = _passwordStrength(_password.text);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.savings_rounded,
                          color: Colors.white,
                          size: 26,
                        ),
                      ),
                      const SizedBox(width: 14),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Budgetin Aja',
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                                letterSpacing: -0.4,
                              ),
                            ),
                            Text(
                              'Catat · Pahami · Atur · Evaluasi',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            _isRegister ? 'Buat akun baru' : 'Masuk ke akun',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _isRegister
                                ? 'Mulai atur keuangan kuliahmu dengan rapi.'
                                : 'Pantau saldo harian, budget, dan progres targetmu.',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 20),
                          if (_isRegister) ...[
                            TextFormField(
                              controller: _name,
                              textCapitalization: TextCapitalization.words,
                              decoration: const InputDecoration(
                                labelText: 'Nama lengkap',
                                hintText: 'Nama kamu',
                                prefixIcon: Icon(Icons.person_outline),
                              ),
                              validator: Validators.name,
                            ),
                            const SizedBox(height: 14),
                          ],
                          TextFormField(
                            controller: _email,
                            keyboardType: TextInputType.emailAddress,
                            decoration: const InputDecoration(
                              labelText: 'Email',
                              hintText: 'nama@kampus.ac.id',
                              prefixIcon: Icon(Icons.mail_outline),
                            ),
                            validator: Validators.email,
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _password,
                            obscureText: _obscure,
                            onChanged: (_) => setState(() {}),
                            decoration: InputDecoration(
                              labelText: 'Password',
                              hintText: 'Minimal 6 karakter',
                              prefixIcon: const Icon(Icons.lock_outline),
                              suffixIcon: IconButton(
                                onPressed: () =>
                                    setState(() => _obscure = !_obscure),
                                icon: Icon(
                                  _obscure
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                ),
                              ),
                            ),
                            validator: Validators.password,
                          ),
                          if (_isRegister && _password.text.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                for (int i = 1; i <= 3; i++)
                                  Expanded(
                                    child: Container(
                                      height: 4,
                                      margin: EdgeInsets.only(
                                        right: i < 3 ? 6 : 0,
                                      ),
                                      decoration: BoxDecoration(
                                        color: i <= strength.level
                                            ? strength.color
                                            : AppColors.surfaceMuted,
                                        borderRadius: BorderRadius.circular(999),
                                      ),
                                    ),
                                  ),
                                const SizedBox(width: 10),
                                Text(
                                  strength.label,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: strength.color,
                                  ),
                                ),
                              ],
                            ),
                          ],
                          if (_error != null) ...[
                            const SizedBox(height: 14),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppColors.expenseSoft,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.error_outline,
                                    size: 18,
                                    color: AppColors.expense,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      _error!,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        color: AppColors.expense,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 20),
                          FilledButton(
                            onPressed: _busy ? null : _submit,
                            child: Text(
                              _busy
                                  ? 'Memproses...'
                                  : _isRegister
                                      ? 'Daftar'
                                      : 'Masuk',
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextButton(
                            onPressed: () => setState(() {
                              _isRegister = !_isRegister;
                              _error = null;
                            }),
                            child: Text(
                              _isRegister
                                  ? 'Sudah punya akun? Masuk'
                                  : 'Belum punya akun? Daftar',
                            ),
                          ),
                          if (!_isRegister) ...[
                            const SizedBox(height: 8),
                            OutlinedButton.icon(
                              onPressed: _busy ? null : _loginDemo,
                              icon: const Icon(Icons.play_arrow_rounded, size: 18),
                              label: const Text('Coba Akun Demo'),
                            ),
                          ],
                        ],
                      ),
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
