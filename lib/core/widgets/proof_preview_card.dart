import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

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
    if (proofDataUrl.startsWith('data:image/') && proofDataUrl.contains(',')) {
      try {
        final Uint8List bytes = base64Decode(proofDataUrl.split(',').last);
        return ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.memory(
            bytes,
            height: height,
            width: double.infinity,
            fit: BoxFit.contain,
          ),
        );
      } catch (_) {
        // Fallback to styled proof card below if base64 decode fails
      }
    }

    final List<String> parts = proofDataUrl.startsWith('receipt://')
        ? proofDataUrl.substring('receipt://'.length).split('|')
        : <String>[fileName];

    final String refCode = parts.isNotEmpty ? parts[0] : 'REF-LOKAL';
    final String sender = parts.length > 1 ? parts[1] : 'Pengguna Budgetin Aja';
    final String nominal = parts.length > 2 ? parts[2] : 'Terlampir';
    final String method = parts.length > 3 ? parts[3] : 'Transfer Manual';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Icon(Icons.receipt_long_rounded,
                  size: 18, color: AppColors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Pratinjau Bukti Transfer ($fileName)',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const Divider(height: 16),
          Text('No. Referensi : $refCode',
              style: const TextStyle(fontSize: 12, fontFamily: 'monospace')),
          const SizedBox(height: 4),
          Text('Pengirim      : $sender',
              style: const TextStyle(fontSize: 12, fontFamily: 'monospace')),
          const SizedBox(height: 4),
          Text('Nominal       : $nominal',
              style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  fontFamily: 'monospace')),
          const SizedBox(height: 4),
          Text('Tujuan        : $method',
              style: const TextStyle(fontSize: 12, fontFamily: 'monospace')),
        ],
      ),
    );
  }
}

Future<void> showZoomableProofDialog(
  BuildContext context, {
  required String proofDataUrl,
  required String fileName,
  required String title,
}) {
  return showDialog<void>(
    context: context,
    builder: (BuildContext ctx) => Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const Text(
              'Cubit / scroll untuk zoom bukti pembayaran.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 10),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 360),
              child: InteractiveViewer(
                minScale: 0.8,
                maxScale: 4.0,
                child: ProofImagePreview(
                  proofDataUrl: proofDataUrl,
                  fileName: fileName,
                  height: 300,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
