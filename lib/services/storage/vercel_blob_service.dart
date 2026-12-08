import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import '../../core/config/env_config.dart';

class VercelBlobService {
  VercelBlobService._();

  static const String _vercelBlobApiBase = 'https://blob.vercel-storage.com';

  /// Uploads a payment proof image (from a data URL) to Vercel Blob
  /// via either `VERCEL_BLOB_UPLOAD_URL` (recommended serverless proxy)
  /// or direct `VERCEL_BLOB_READ_WRITE_TOKEN`.
  /// Returns the public `https://` URL on success, or `null` if not configured/failed.
  static Future<String?> uploadProofDataUrl({
    required String dataUrl,
    required String fileName,
    String? uploadEndpointOverride,
    String? tokenOverride,
    http.Client? client,
  }) async {
    await EnvConfig.load();
    final uploadEndpoint =
        (uploadEndpointOverride ?? EnvConfig.vercelBlobUploadUrl).trim();
    final token = (tokenOverride ?? EnvConfig.vercelBlobToken).trim();
    if (uploadEndpoint.isEmpty && token.isEmpty) return null;

    final parsed = _decodeDataUrl(dataUrl);
    if (parsed == null) return null;

    final ownsClient = client == null;
    final httpClient = client ?? http.Client();
    try {
      if (uploadEndpoint.isNotEmpty) {
        final uri = Uri.parse(uploadEndpoint);
        final res = await httpClient
            .post(
              uri,
              headers: const {'Content-Type': 'application/json'},
              body: jsonEncode({
                'fileName': fileName,
                'mimeType': parsed.mimeType,
                'base64Data': base64Encode(parsed.bytes),
              }),
            )
            .timeout(const Duration(seconds: 25));
        if (res.statusCode >= 200 && res.statusCode < 300) {
          final body = jsonDecode(res.body);
          if (body is Map<String, dynamic>) {
            final url = (body['url'] as String? ?? '').trim();
            if (url.startsWith('http://') || url.startsWith('https://')) {
              return url;
            }
          }
        }
        return null;
      }

      final safeName = fileName
          .trim()
          .replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_')
          .replaceAll(RegExp(r'_+'), '_');
      final finalName = safeName.isEmpty ? 'bukti_transfer.jpg' : safeName;
      final uri = Uri.parse(
        '$_vercelBlobApiBase/payment-proofs/${DateTime.now().millisecondsSinceEpoch}_$finalName',
      );
      final res = await httpClient
          .put(
            uri,
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': parsed.mimeType,
              'x-content-type': parsed.mimeType,
              'x-add-random-suffix': '1',
              'x-api-version': '7',
            },
            body: parsed.bytes,
          )
          .timeout(const Duration(seconds: 25));
      if (res.statusCode >= 200 && res.statusCode < 300) {
        final body = jsonDecode(res.body);
        if (body is Map<String, dynamic>) {
          final url = (body['url'] as String? ?? '').trim();
          if (url.startsWith('http://') || url.startsWith('https://')) {
            return url;
          }
        }
      }
      return null;
    } catch (_) {
      return null;
    } finally {
      if (ownsClient) {
        httpClient.close();
      }
    }
  }

  static ({String mimeType, Uint8List bytes})? _decodeDataUrl(String dataUrl) {
    if (!dataUrl.startsWith('data:image/') || !dataUrl.contains(',')) {
      return null;
    }
    try {
      final commaIdx = dataUrl.indexOf(',');
      final header = dataUrl.substring(0, commaIdx);
      final base64Part = dataUrl.substring(commaIdx + 1).trim();
      if (base64Part.isEmpty) return null;
      final mime = header
          .replaceFirst('data:', '')
          .replaceFirst(';base64', '')
          .trim();
      final bytes = base64Decode(base64Part);
      if (bytes.isEmpty) return null;
      return (
        mimeType: mime.isNotEmpty ? mime : 'image/jpeg',
        bytes: bytes,
      );
    } catch (_) {
      return null;
    }
  }
}
