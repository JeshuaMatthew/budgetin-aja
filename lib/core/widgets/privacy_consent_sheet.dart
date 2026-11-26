import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/expressive_motion.dart';
import 'common.dart';

class PrivacyConsentSheet extends StatelessWidget {
  const PrivacyConsentSheet({super.key});

  static Future<bool> show(BuildContext context) async {
    final res = await showExpressiveModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => const PrivacyConsentSheet(),
    );
    return res ?? false;
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 14, 22, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SheetHandle(),
            const SizedBox(height: 16),
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Icon(Icons.shield_outlined, color: AppColors.primary, size: 24),
                ),
                const SizedBox(width: 14),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Biar Makin Nyaman & Aman',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                          letterSpacing: -0.3,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Hal yang perlu kamu tahu soal foto struk & suaramu',
                        style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            const AppCard(
              backgroundColor: AppColors.surfaceContainerLow,
              padding: EdgeInsets.all(18),
              child: Column(
                children: [
                  _ConsentItem(
                    icon: Icons.camera_alt_outlined,
                    title: 'Foto struk nggak dikirim keluar HP',
                    body:
                        'Pembacaan tulisan di struk berjalan langsung di HP-mu. Foto aslinya tetap tersimpan di perangkatmu.',
                  ),
                  SizedBox(height: 16),
                  _ConsentItem(
                    icon: Icons.mic_off_outlined,
                    title: 'Rekaman suara langsung dihapus',
                    body:
                        'Suaramu cuma dipakai sebentar untuk diubah jadi tulisan transaksi, setelah itu langsung hilang dan tidak disimpan.',
                  ),
                  SizedBox(height: 16),
                  _ConsentItem(
                    icon: Icons.check_circle_outline,
                    title: 'Selalu dicek dulu sebelum disimpan',
                    body:
                        'Hasil baca struk maupun suara bakal tampil dulu buat kamu periksa sebelum benar-benar masuk ke catatan.',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    child: const Text('Nanti Dulu'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(context).pop(true),
                    child: const Text('Oke, Mengerti'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ConsentItem extends StatelessWidget {
  const _ConsentItem({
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
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(icon, size: 18, color: AppColors.primary),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                body,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppColors.textSecondary,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
