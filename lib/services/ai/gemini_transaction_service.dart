import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../core/config/env_config.dart';
import '../../core/utils/web_file_helper.dart';
import '../../data/app_database.dart';
import 'receipt_parser.dart';
import 'voice_transaction_parser.dart';

class AiVoiceFormatResult {
  const AiVoiceFormatResult({
    required this.draft,
    required this.usedCloudAi,
    this.note,
  });

  final ParsedVoiceDraft draft;
  final bool usedCloudAi;
  final String? note;
}

class AiReceiptFormatResult {
  const AiReceiptFormatResult({
    required this.draft,
    required this.usedCloudAi,
    this.note,
    this.extractedText,
  });

  final ParsedReceiptDraft draft;
  final bool usedCloudAi;
  final String? note;
  final String? extractedText;
}

class GeminiTransactionService {
  GeminiTransactionService._();

  static Future<AiVoiceFormatResult?> formatVoiceTranscript(
    String transcript, {
    List<String> availableCategories = const [],
    List<String> availableAccounts = const [],
    http.Client? client,
  }) async {
    final trimmed = transcript.trim();
    if (trimmed.isEmpty) return null;

    await EnvConfig.load();
    if (EnvConfig.hasGeminiApiKey) {
      final cloudDraft = await _callGemini(
        trimmed,
        apiKey: EnvConfig.geminiApiKey.trim(),
        model: EnvConfig.geminiModel,
        availableCategories: availableCategories,
        availableAccounts: availableAccounts,
        client: client,
      );
      if (cloudDraft != null) {
        return AiVoiceFormatResult(
          draft: cloudDraft,
          usedCloudAi: true,
          note: 'Diformat otomatis oleh Gemini AI dari ucapanmu.',
        );
      }
    }

    final localDraft = VoiceTransactionParser.parse(trimmed);
    if (localDraft == null) return null;
    return AiVoiceFormatResult(
      draft: localDraft,
      usedCloudAi: false,
      note: EnvConfig.hasGeminiApiKey
          ? 'Koneksi Gemini AI lagi sibuk, jadi diformat pakai parser lokal.'
          : 'Diformat pakai parser lokal. Tambahkan GEMINI_API_KEY di .env untuk AI cloud.',
    );
  }

  static Future<ParsedVoiceDraft?> _callGemini(
    String transcript, {
    required String apiKey,
    required String model,
    required List<String> availableCategories,
    required List<String> availableAccounts,
    http.Client? client,
  }) async {
    final ownsClient = client == null;
    final httpClient = client ?? http.Client();
    try {
      final now = DateTime.now();
      final todayIso =
          '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

      final catHint = availableCategories.isEmpty
          ? 'Makan, Ngopi, Bus, Kos, Internet, Kuliah, Lainnya, Uang Saku, Beasiswa, Freelance, Part-time'
          : availableCategories.join(', ');
      final accHint = availableAccounts.isEmpty
          ? 'Tunai, BCA, DANA, GoPay, OVO'
          : availableAccounts.join(', ');

      final prompt = '''
Kamu adalah asisten pencatatan keuangan mahasiswa Indonesia.
Ubah transkrip suara berikut menjadi data transaksi keuangan terstruktur dalam JSON.

Tanggal hari ini: $todayIso
Kategori yang tersedia: $catHint
Dompet/Rekening yang tersedia: $accHint

Aturan:
1. "type": "EXPENSE" untuk pengeluaran (beli, bayar, jajan, ongkos, dll) atau "INCOME" untuk pemasukan (terima, dapat, kiriman, gaji, beasiswa, freelance, cashback).
2. "amount": bilangan bulat Rupiah (contoh: "lima belas ribu" -> 15000, "1,5 juta" -> 1500000, "25rb" -> 25000). Jika tidak ada nominal yang jelas, isi 0.
3. "description": judul transaksi singkat, rapi, dan jelas dalam Bahasa Indonesia tanpa kata sambung yang tidak perlu (contoh: "Ayam geprek", "Kopi susu", "Kiriman orang tua").
4. "categoryKeyword": pilih satu kategori yang paling cocok dari daftar kategori yang tersedia.
5. "accountKeyword": pilih nama dompet/rekening yang disebut (jika disebut QRIS tanpa nama e-wallet, isi "dana" atau dompet e-wallet yang ada; jika tidak disebut, isi string kosong "").
6. "dateIso": tanggal transaksi format YYYY-MM-DD (default "$todayIso", atau sesuaikan jika ada kata "kemarin", "lusa lalu", dll).

Transkrip suara:
"$transcript"
''';

      final uri = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent?key=$apiKey',
      );
      final body = jsonEncode({
        'contents': [
          {
            'parts': [
              {'text': prompt},
            ],
          },
        ],
        'generationConfig': {
          'temperature': 0.1,
          'responseMimeType': 'application/json',
          'responseSchema': {
            'type': 'OBJECT',
            'properties': {
              'type': {
                'type': 'STRING',
                'enum': ['EXPENSE', 'INCOME'],
              },
              'amount': {'type': 'INTEGER'},
              'description': {'type': 'STRING'},
              'categoryKeyword': {'type': 'STRING'},
              'accountKeyword': {'type': 'STRING'},
              'dateIso': {'type': 'STRING'},
            },
            'required': [
              'type',
              'amount',
              'description',
              'categoryKeyword',
              'accountKeyword',
              'dateIso',
            ],
          },
        },
      });

      final response = await httpClient
          .post(
            uri,
            headers: const {'Content-Type': 'application/json'},
            body: body,
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode < 200 || response.statusCode >= 300) {
        return null;
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) return null;
      final candidates = decoded['candidates'];
      if (candidates is! List || candidates.isEmpty) return null;
      final first = candidates.first;
      if (first is! Map<String, dynamic>) return null;
      final content = first['content'];
      if (content is! Map<String, dynamic>) return null;
      final parts = content['parts'];
      if (parts is! List || parts.isEmpty) return null;
      final text = (parts.first as Map<String, dynamic>?)?['text'];
      if (text is! String || text.trim().isEmpty) return null;

      final parsed = jsonDecode(text);
      if (parsed is! Map<String, dynamic>) return null;

      final amount = (parsed['amount'] as num?)?.round() ?? 0;
      if (amount <= 0) return null;

      final rawType = (parsed['type'] as String? ?? '').toUpperCase();
      final txType = rawType == TxType.income ? TxType.income : TxType.expense;

      final rawDesc = (parsed['description'] as String? ?? '').trim();
      final description = rawDesc.isNotEmpty ? rawDesc : transcript;

      final catKeyword = (parsed['categoryKeyword'] as String? ?? '').trim();
      final accKeyword = (parsed['accountKeyword'] as String? ?? '').trim();
      final dateIso = (parsed['dateIso'] as String? ?? '').trim();
      final parsedDate = DateTime.tryParse(dateIso) ?? now;

      return ParsedVoiceDraft(
        description: description,
        amount: amount,
        date: parsedDate,
        type: txType,
        rawTranscript: transcript,
        suggestedCategoryKeyword: catKeyword.isEmpty ? null : catKeyword,
        suggestedAccountKeyword: accKeyword.isEmpty ? null : accKeyword,
      );
    } catch (_) {
      return null;
    } finally {
      if (ownsClient) {
        httpClient.close();
      }
    }
  }

  /// Transcribes recorded audio directly with Gemini and formats it as a transaction draft.
  static Future<({AiVoiceFormatResult? result, String? error})> formatVoiceAudio(
    RecordedAudioFile audio, {
    List<String> availableCategories = const [],
    List<String> availableAccounts = const [],
    http.Client? client,
  }) async {
    await EnvConfig.load();
    if (!EnvConfig.hasGeminiApiKey) {
      return (
        result: null,
        error:
            'Suara berhasil direkam! Isi GEMINI_API_KEY di file .env agar rekaman suara bisa ditranskrip dan diformat otomatis oleh AI.',
      );
    }

    final ownsClient = client == null;
    final httpClient = client ?? http.Client();
    try {
      final now = DateTime.now();
      final todayIso =
          '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

      final catHint = availableCategories.isEmpty
          ? 'Makan, Ngopi, Bus, Kos, Internet, Kuliah, Lainnya, Uang Saku, Beasiswa, Freelance'
          : availableCategories.join(', ');
      final accHint = availableAccounts.isEmpty
          ? 'Tunai, BCA, DANA, GoPay, OVO'
          : availableAccounts.join(', ');

      final prompt = '''
Dengarkan rekaman suara Bahasa Indonesia berikut, transkripsikan ke teks, lalu ubah menjadi data transaksi keuangan terstruktur dalam JSON.

Tanggal hari ini: $todayIso
Kategori yang tersedia: $catHint
Dompet/Rekening yang tersedia: $accHint

Aturan:
1. "transcript": transkrip lengkap ucapan pengguna dalam Bahasa Indonesia.
2. "type": "EXPENSE" untuk pengeluaran atau "INCOME" untuk pemasukan.
3. "amount": bilangan bulat Rupiah. Jika tidak ada nominal yang jelas, isi 0.
4. "description": judul transaksi singkat, rapi, dan jelas dalam Bahasa Indonesia.
5. "categoryKeyword": pilih satu kategori yang paling cocok dari daftar kategori yang tersedia.
6. "accountKeyword": dompet/rekening yang disebut (atau "" jika tidak disebut).
7. "dateIso": tanggal transaksi format YYYY-MM-DD (default "$todayIso").
''';

      final uri = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/${EnvConfig.geminiModel}:generateContent?key=${EnvConfig.geminiApiKey.trim()}',
      );
      final body = jsonEncode({
        'contents': [
          {
            'parts': [
              {
                'inlineData': {
                  'mimeType': audio.mimeType,
                  'data': audio.base64Data,
                },
              },
              {'text': prompt},
            ],
          },
        ],
        'generationConfig': {
          'temperature': 0.1,
          'responseMimeType': 'application/json',
          'responseSchema': {
            'type': 'OBJECT',
            'properties': {
              'transcript': {'type': 'STRING'},
              'type': {
                'type': 'STRING',
                'enum': ['EXPENSE', 'INCOME'],
              },
              'amount': {'type': 'INTEGER'},
              'description': {'type': 'STRING'},
              'categoryKeyword': {'type': 'STRING'},
              'accountKeyword': {'type': 'STRING'},
              'dateIso': {'type': 'STRING'},
            },
            'required': [
              'transcript',
              'type',
              'amount',
              'description',
              'categoryKeyword',
              'accountKeyword',
              'dateIso',
            ],
          },
        },
      });

      final response = await httpClient
          .post(
            uri,
            headers: const {'Content-Type': 'application/json'},
            body: body,
          )
          .timeout(const Duration(seconds: 25));

      if (response.statusCode < 200 || response.statusCode >= 300) {
        return (
          result: null,
          error: 'Gemini AI belum bisa dihubungi (${response.statusCode}). Cek GEMINI_API_KEY atau coba lagi.',
        );
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        return (result: null, error: 'Respon AI tidak terbaca.');
      }
      final candidates = decoded['candidates'];
      if (candidates is! List || candidates.isEmpty) {
        return (result: null, error: 'Suara tidak menghasilkan transkrip.');
      }
      final text = (((candidates.first as Map<String, dynamic>)['content']
                  as Map<String, dynamic>?)?['parts'] as List?)
              ?.firstOrNull?['text']
          as String?;
      if (text == null || text.trim().isEmpty) {
        return (result: null, error: 'Suara belum jelas terdengar.');
      }

      final parsed = jsonDecode(text) as Map<String, dynamic>;
      final transcript = (parsed['transcript'] as String? ?? '').trim();
      final amount = (parsed['amount'] as num?)?.round() ?? 0;
      if (amount <= 0) {
        return (
          result: null,
          error: transcript.isNotEmpty
              ? 'Terdengar: "$transcript", tapi nominalnya belum jelas. Coba sebutkan nominalnya ya.'
              : 'Nominal transaksi belum terdengar jelas. Coba ulangi lagi ya.',
        );
      }

      final rawType = (parsed['type'] as String? ?? '').toUpperCase();
      final txType = rawType == TxType.income ? TxType.income : TxType.expense;
      final rawDesc = (parsed['description'] as String? ?? '').trim();
      final catKeyword = (parsed['categoryKeyword'] as String? ?? '').trim();
      final accKeyword = (parsed['accountKeyword'] as String? ?? '').trim();
      final dateIso = (parsed['dateIso'] as String? ?? '').trim();
      final parsedDate = DateTime.tryParse(dateIso) ?? now;

      return (
        result: AiVoiceFormatResult(
          usedCloudAi: true,
          note: 'Suara ditranskrip & diformat otomatis oleh Gemini AI.',
          draft: ParsedVoiceDraft(
            description: rawDesc.isNotEmpty ? rawDesc : transcript,
            amount: amount,
            date: parsedDate,
            type: txType,
            rawTranscript: transcript,
            suggestedCategoryKeyword: catKeyword.isEmpty ? null : catKeyword,
            suggestedAccountKeyword: accKeyword.isEmpty ? null : accKeyword,
          ),
        ),
        error: null,
      );
    } catch (_) {
      return (result: null, error: 'Gagal mengirim rekaman suara ke Gemini AI.');
    } finally {
      if (ownsClient) {
        httpClient.close();
      }
    }
  }

  static Future<AiReceiptFormatResult?> formatReceipt({
    String? imageDataUrl,
    String? ocrText,
    List<String> availableCategories = const [],
    List<String> availableAccounts = const [],
    http.Client? client,
  }) async {
    final cleanText = (ocrText ?? '').trim();
    final cleanImage = (imageDataUrl ?? '').trim();
    if (cleanText.isEmpty && cleanImage.isEmpty) return null;

    await EnvConfig.load();
    if (EnvConfig.hasGeminiApiKey) {
      final cloudRes = await _callGeminiReceipt(
        imageDataUrl: cleanImage.isEmpty ? null : cleanImage,
        ocrText: cleanText.isEmpty ? null : cleanText,
        apiKey: EnvConfig.geminiApiKey.trim(),
        model: EnvConfig.geminiModel,
        availableCategories: availableCategories,
        availableAccounts: availableAccounts,
        client: client,
      );
      if (cloudRes != null) {
        return cloudRes;
      }
    }

    if (cleanText.isEmpty) return null;
    final localDraft = ReceiptParser.parse(cleanText);
    if (localDraft == null) return null;
    return AiReceiptFormatResult(
      draft: localDraft,
      usedCloudAi: false,
      note: EnvConfig.hasGeminiApiKey
          ? 'Koneksi Gemini AI lagi sibuk, jadi struk dibaca pakai parser lokal.'
          : 'Dibaca pakai parser lokal. Tambahkan GEMINI_API_KEY di .env untuk scan foto struk otomatis.',
    );
  }

  static Future<AiReceiptFormatResult?> _callGeminiReceipt({
    String? imageDataUrl,
    String? ocrText,
    required String apiKey,
    required String model,
    required List<String> availableCategories,
    required List<String> availableAccounts,
    http.Client? client,
  }) async {
    final ownsClient = client == null;
    final httpClient = client ?? http.Client();
    try {
      final now = DateTime.now();
      final todayIso =
          '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

      final catHint = availableCategories.isEmpty
          ? 'Makan, Ngopi, Bus, Kos, Internet, Kuliah, Lainnya'
          : availableCategories.join(', ');
      final accHint = availableAccounts.isEmpty
          ? 'Tunai, BCA, DANA, GoPay, OVO'
          : availableAccounts.join(', ');

      final parts = <Map<String, dynamic>>[];
      if (imageDataUrl != null &&
          imageDataUrl.startsWith('data:image/') &&
          imageDataUrl.contains(',')) {
        final commaIdx = imageDataUrl.indexOf(',');
        final header = imageDataUrl.substring(0, commaIdx);
        final base64Data = imageDataUrl.substring(commaIdx + 1);
        final mimeType = header
            .replaceFirst('data:', '')
            .replaceFirst(';base64', '')
            .trim();
        if (base64Data.isNotEmpty) {
          parts.add({
            'inlineData': {
              'mimeType': mimeType.isNotEmpty ? mimeType : 'image/jpeg',
              'data': base64Data,
            },
          });
        }
      }

      final prompt = '''
Kamu adalah asisten pencatatan keuangan mahasiswa Indonesia.
Baca foto struk dan/atau teks struk berikut, lalu ubah menjadi data transaksi keuangan terstruktur dalam JSON.

Tanggal hari ini: $todayIso
Kategori yang tersedia: $catHint
Dompet/Rekening yang tersedia: $accHint
${ocrText != null ? '\nTeks tambahan dari pengguna:\n"$ocrText"\n' : ''}
Aturan:
1. "type": "EXPENSE" (default untuk struk belanja) atau "INCOME".
2. "amount": bilangan bulat total akhir yang dibayar dalam Rupiah (abaikan subtotal/kembalian). Jika tidak terbaca, isi 0.
3. "description": nama toko/merchant dan ringkasan belanja singkat dalam Bahasa Indonesia (maksimal 50 karakter).
4. "categoryKeyword": pilih satu kategori yang paling cocok dari daftar kategori yang tersedia.
5. "accountKeyword": metode pembayaran yang terlihat di struk (misal "QRIS", "DANA", "BCA", "Tunai"; kosong "" jika tidak terlihat).
6. "dateIso": tanggal transaksi dari struk format YYYY-MM-DD (jika tidak terbaca, isi "$todayIso").
7. "extractedText": ringkasan teks utama yang terbaca dari struk (nama toko, item utama, total, metode bayar).
8. "items": daftar rincian barang/jasa yang terlihat di struk, masing-masing berisi "name" (nama barang) dan "price" (harga total item tersebut dalam Rupiah, bilangan bulat). Jika tidak ada rincian item, isi array kosong [].
''';
      parts.add({'text': prompt});

      final uri = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent?key=$apiKey',
      );
      final body = jsonEncode({
        'contents': [
          {'parts': parts},
        ],
        'generationConfig': {
          'temperature': 0.1,
          'responseMimeType': 'application/json',
          'responseSchema': {
            'type': 'OBJECT',
            'properties': {
              'type': {
                'type': 'STRING',
                'enum': ['EXPENSE', 'INCOME'],
              },
              'amount': {'type': 'INTEGER'},
              'description': {'type': 'STRING'},
              'categoryKeyword': {'type': 'STRING'},
              'accountKeyword': {'type': 'STRING'},
              'dateIso': {'type': 'STRING'},
              'extractedText': {'type': 'STRING'},
              'items': {
                'type': 'ARRAY',
                'items': {
                  'type': 'OBJECT',
                  'properties': {
                    'name': {'type': 'STRING'},
                    'price': {'type': 'INTEGER'},
                  },
                  'required': ['name', 'price'],
                },
              },
            },
            'required': [
              'type',
              'amount',
              'description',
              'categoryKeyword',
              'accountKeyword',
              'dateIso',
              'extractedText',
              'items',
            ],
          },
        },
      });

      final response = await httpClient
          .post(
            uri,
            headers: const {'Content-Type': 'application/json'},
            body: body,
          )
          .timeout(const Duration(seconds: 25));

      if (response.statusCode < 200 || response.statusCode >= 300) {
        return null;
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) return null;
      final candidates = decoded['candidates'];
      if (candidates is! List || candidates.isEmpty) return null;
      final first = candidates.first;
      if (first is! Map<String, dynamic>) return null;
      final content = first['content'];
      if (content is! Map<String, dynamic>) return null;
      final resParts = content['parts'];
      if (resParts is! List || resParts.isEmpty) return null;
      final text = (resParts.first as Map<String, dynamic>?)?['text'];
      if (text is! String || text.trim().isEmpty) return null;

      final parsed = jsonDecode(text);
      if (parsed is! Map<String, dynamic>) return null;

      final amount = (parsed['amount'] as num?)?.round() ?? 0;
      if (amount <= 0) return null;

      final rawType = (parsed['type'] as String? ?? '').toUpperCase();
      final txType = rawType == TxType.income ? TxType.income : TxType.expense;

      final rawDesc = (parsed['description'] as String? ?? '').trim();
      final description = rawDesc.isNotEmpty ? rawDesc : 'Belanja Struk';

      final catKeyword = (parsed['categoryKeyword'] as String? ?? '').trim();
      final accKeyword = (parsed['accountKeyword'] as String? ?? '').trim();
      final dateIso = (parsed['dateIso'] as String? ?? '').trim();
      final parsedDate = DateTime.tryParse(dateIso) ?? now;
      final extractedText = (parsed['extractedText'] as String? ?? '').trim();
      final rawItems = parsed['items'] as List? ?? const [];
      final items = rawItems
          .whereType<Map<String, dynamic>>()
          .map(
            (m) => TransactionItem(
              name: (m['name'] as String? ?? '').trim(),
              price: (m['price'] as num?)?.round() ?? 0,
            ),
          )
          .where((item) => item.name.isNotEmpty && item.price > 0)
          .toList();

      return AiReceiptFormatResult(
        usedCloudAi: true,
        extractedText: extractedText.isEmpty ? null : extractedText,
        note: 'Foto/teks struk dibaca & diformat otomatis oleh Gemini AI.',
        draft: ParsedReceiptDraft(
          description: description,
          amount: amount,
          date: parsedDate,
          type: txType,
          needsCleanup: false,
          confidenceNote: 'Nominal & kategori berhasil dibaca oleh Gemini AI.',
          rawText: extractedText.isNotEmpty ? extractedText : (ocrText ?? ''),
          items: items,
          suggestedCategoryKeyword: catKeyword.isEmpty ? null : catKeyword,
          suggestedAccountKeyword: accKeyword.isEmpty ? null : accKeyword,
        ),
      );
    } catch (_) {
      return null;
    } finally {
      if (ownsClient) {
        httpClient.close();
      }
    }
  }
}
