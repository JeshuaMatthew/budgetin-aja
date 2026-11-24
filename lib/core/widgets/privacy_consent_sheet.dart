import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/app_database.dart';
import '../../data/providers.dart';
import '../theme/app_colors.dart';
import 'common.dart';

Future<bool> ensurePrivacyConsentAccepted(
  BuildContext context,
  WidgetRef ref,
  User user,
) async {
  if (user.privacyConsentAccepted) return true;

  final bool? accepted = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (BuildContext ctx) => const _PrivacyConsentSheet(),
  );

  if (accepted == true) {
    await ref
        .read(subscriptionRepositoryProvider)
        .acceptPrivacyConsent(user.id);
    return true;
  }
  return false;
}

class _PrivacyConsentSheet extends StatelessWidget {
  const _PrivacyConsentSheet();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 44,
              height: 4,
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.shield_outlined,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Persetujuan Privasi Fitur AI',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Transparansi pemrosesan struk & suara',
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
          const SizedBox(height: 16),
          const AppCard(
            color: AppColors.background,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _ConsentPoint(
                  icon: Icons.photo_camera_back_outlined,
                  title: 'Foto Struk Tetap di Perangkatmu',
                  body:
                      'Pembacaan teks (OCR) berjalan lokal di perangkat. File gambar struk tidak dikirim ke luar perangkat.',
                ),
                SizedBox(height: 12),
                _ConsentPoint(
                  icon: Icons.mic_off_outlined,
                  title: 'Tanpa Simpan Rekaman Suara',
                  body:
                      'Audio suara hanya diekstrak menjadi draf transaksi teks terstruktur dan langsung dihapus setelah diproses.',
                ),
                SizedBox(height: 12),
                _ConsentPoint(
                  icon: Icons.fact_check_outlined,
                  title: 'Wajib Dicek di Layar Verifikasi',
                  body:
                      'Hasil Pindai Struk & Catat Suara tidak langsung tersimpan sebelum kamu memeriksa dan menekan Simpan.',
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text('Batal'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: FilledButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  child: const Text('Saya Setuju & Lanjutkan'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ConsentPoint extends StatelessWidget {
  const _ConsentPoint({
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 19, color: AppColors.primary),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                body,
                style: const TextStyle(
                  fontSize: 12.5,
                  height: 1.4,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
