import 'dart:convert';
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/expressive_motion.dart';
import 'expressive_shapes.dart';

class ProofImagePreview extends StatelessWidget {
  const ProofImagePreview({
    super.key,
    required this.proofDataUrl,
    required this.fileName,
    this.height = 160,
  });

  final String proofDataUrl;
  final String fileName;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (proofDataUrl.startsWith('https://') || proofDataUrl.startsWith('http://')) {
      return Container(
        constraints: BoxConstraints(maxHeight: height),
        width: double.infinity,
        decoration: BoxDecoration(
          color: AppColors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(18),
        ),
        clipBehavior: Clip.antiAlias,
        child: Image.network(
          proofDataUrl,
          fit: BoxFit.contain,
          loadingBuilder: (context, child, progress) {
            if (progress == null) return child;
            return const SizedBox(
              height: 120,
              child: Center(child: ExpressiveLoadingIndicator(size: 32)),
            );
          },
          errorBuilder: (_, __, ___) => const SizedBox(
            height: 100,
            child: Center(
              child: Text(
                'Gagal memuat gambar bukti transfer.',
                style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
              ),
            ),
          ),
        ),
      );
    }

    if (proofDataUrl.startsWith('data:image/') && proofDataUrl.contains(',')) {
      try {
        final base64Part = proofDataUrl.split(',').last;
        final bytes = base64Decode(base64Part);
        return Container(
          constraints: BoxConstraints(maxHeight: height),
          width: double.infinity,
          decoration: BoxDecoration(
            color: AppColors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(18),
          ),
          clipBehavior: Clip.antiAlias,
          child: Image.memory(bytes, fit: BoxFit.contain),
        );
      } catch (_) {}
    }

    final parts = proofDataUrl.startsWith('receipt://')
        ? proofDataUrl.substring('receipt://'.length).split('|')
        : <String>[fileName];

    final refCode = parts.isNotEmpty && parts[0].isNotEmpty ? parts[0] : 'BUKTI-TERLAMPIR';
    final sender = parts.length > 1 && parts[1].isNotEmpty ? parts[1] : 'Pengguna Budgetin Aja';
    final nominal = parts.length > 2 && parts[2].isNotEmpty ? parts[2] : 'Terlampir';
    final method = parts.length > 3 && parts[3].isNotEmpty ? parts[3] : 'Transfer';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.receipt_long_outlined, size: 18, color: AppColors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Bukti Transfer · $fileName',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Divider(height: 1),
          ),
          Text(
            'No. Referensi : $refCode\n'
            'Pengirim      : $sender\n'
            'Nominal       : $nominal\n'
            'Tujuan        : $method',
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 12,
              height: 1.55,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class ZoomableProofDialog extends StatelessWidget {
  const ZoomableProofDialog({
    super.key,
    required this.proofDataUrl,
    required this.fileName,
    required this.title,
  });

  final String proofDataUrl;
  final String fileName;
  final String title;

  static Future<void> show(
    BuildContext context, {
    required String proofDataUrl,
    required String fileName,
    required String title,
  }) {
    return showExpressiveDialog<void>(
      context: context,
      builder: (_) => ZoomableProofDialog(
        proofDataUrl: proofDataUrl,
        fileName: fileName,
        title: title,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const Text(
              'Cubit atau geser gambar buat cek detail transfernya.',
              style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 360,
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: InteractiveViewer(
                  minScale: 0.8,
                  maxScale: 4.0,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: ProofImagePreview(
                        proofDataUrl: proofDataUrl,
                        fileName: fileName,
                        height: 320,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
