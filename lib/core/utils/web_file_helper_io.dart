import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:share_plus/share_plus.dart';
import 'web_file_helper.dart';

final ImagePicker _picker = ImagePicker();
AudioRecorder? _recorder;
String? _activeRecordingPath;

bool get supportsFilePicker => true;
bool get supportsWebSpeech => false;
bool get supportsAudioRecorder =>
    Platform.isAndroid ||
    Platform.isIOS ||
    Platform.isMacOS ||
    Platform.isWindows ||
    Platform.isLinux;
bool get supportsBrowserNotifications => false;
String get browserNotificationPermission => 'unsupported';

Future<PickedImageFile?> pickImageAsDataUrl({
  bool useCamera = false,
  double maxWidth = 1600,
  int imageQuality = 85,
}) async {
  try {
    final XFile? file = await _picker.pickImage(
      source: useCamera ? ImageSource.camera : ImageSource.gallery,
      imageQuality: imageQuality,
      maxWidth: maxWidth,
    );
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) return null;
    final ext = file.name.toLowerCase();
    final mime = ext.endsWith('.png')
        ? 'image/png'
        : ext.endsWith('.webp')
            ? 'image/webp'
            : 'image/jpeg';
    final b64 = base64Encode(bytes);
    return PickedImageFile(
      fileName: file.name.isNotEmpty ? file.name : 'foto_struk.jpg',
      dataUrl: 'data:$mime;base64,$b64',
    );
  } catch (_) {
    return null;
  }
}

Future<String?> pickTextFile({
  String accept = '.csv,.txt,text/csv,text/plain',
}) async {
  try {
    final file = await FilePicker.pickFile(
      dialogTitle: 'Pilih File Mutasi (CSV / TXT)',
      type: FileType.custom,
      allowedExtensions: const ['csv', 'txt'],
    );
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) return null;
    return utf8.decode(bytes, allowMalformed: true);
  } catch (_) {
    return null;
  }
}

Future<bool> downloadTextFile({
  required String fileName,
  required String content,
  String mimeType = 'text/csv;charset=utf-8',
}) {
  final bytes = Uint8List.fromList(utf8.encode(content));
  return downloadBytesFile(
    fileName: fileName,
    bytes: bytes,
    mimeType: mimeType,
  );
}

Future<bool> downloadBytesFile({
  required String fileName,
  required Uint8List bytes,
  String mimeType = 'application/pdf',
}) async {
  final cleanMime = mimeType.split(';').first.trim();
  try {
    final savedUri = await FilePicker.saveFile(
      dialogTitle: 'Simpan $fileName',
      fileName: fileName,
      bytes: bytes,
      mimeType: cleanMime,
    );
    return savedUri != null;
  } catch (_) {
    // Fall back to system share sheet when native save dialog is unavailable.
  }

  try {
    final dir = await getTemporaryDirectory();
    final safeName = fileName.replaceAll(RegExp(r'[^\w.\-]'), '_');
    final outFile = File('${dir.path}${Platform.pathSeparator}$safeName');
    await outFile.writeAsBytes(bytes, flush: true);
    final res = await SharePlus.instance.share(
      ShareParams(
        files: [XFile(outFile.path, mimeType: cleanMime)],
        subject: fileName,
      ),
    );
    return res.status != ShareResultStatus.unavailable;
  } catch (_) {
    return false;
  }
}

Future<String?> listenIndonesianSpeech() async => null;

SpeechSessionHandle? startIndonesianSpeech({
  required void Function(String text, bool isFinal) onResult,
  required void Function(String? errorMessage) onDone,
}) {
  onDone('Gunakan mode rekam audio di perangkat ini.');
  return null;
}

Future<String?> startAudioRecording() async {
  try {
    await cancelAudioRecording();
    final rec = AudioRecorder();
    final allowed = await rec.hasPermission();
    if (!allowed) {
      await rec.dispose();
      return 'Izin mikrofon ditolak. Aktifkan izin mikrofon di Pengaturan HP ya.';
    }
    final tempDir = await getTemporaryDirectory();
    final path =
        '${tempDir.path}/budgetin_voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
    await rec.start(
      const RecordConfig(encoder: AudioEncoder.aacLc),
      path: path,
    );
    _recorder = rec;
    _activeRecordingPath = path;
    return null;
  } catch (e) {
    return 'Gagal membuka mikrofon perangkat: $e';
  }
}

Future<({RecordedAudioFile? audio, String? error})> stopAudioRecording() async {
  final rec = _recorder;
  final fallbackPath = _activeRecordingPath;
  _recorder = null;
  _activeRecordingPath = null;

  if (rec == null) {
    return (audio: null, error: 'Rekaman belum dimulai.');
  }

  try {
    final recordedPath = await rec.stop() ?? fallbackPath;
    await rec.dispose();
    if (recordedPath == null || recordedPath.isEmpty) {
      return (audio: null, error: 'Suara belum terekam. Coba ulangi lagi ya.');
    }
    final file = File(recordedPath);
    if (!await file.exists()) {
      return (audio: null, error: 'File rekaman tidak ditemukan.');
    }
    final bytes = await file.readAsBytes();
    try {
      await file.delete();
    } catch (_) {}
    if (bytes.isEmpty) {
      return (audio: null, error: 'Suara belum terekam. Coba ulangi lagi ya.');
    }
    return (
      audio: RecordedAudioFile(
        mimeType: 'audio/mp4',
        base64Data: base64Encode(bytes),
      ),
      error: null,
    );
  } catch (_) {
    return (audio: null, error: 'Gagal memproses rekaman suara.');
  }
}

Future<void> cancelAudioRecording() async {
  final rec = _recorder;
  final path = _activeRecordingPath;
  _recorder = null;
  _activeRecordingPath = null;
  if (rec != null) {
    try {
      await rec.cancel();
    } catch (_) {}
    try {
      await rec.dispose();
    } catch (_) {}
  }
  if (path != null) {
    try {
      final f = File(path);
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }
}

Future<String> requestBrowserNotificationPermission() async => 'unsupported';

bool showBrowserNotification({
  required String title,
  required String body,
}) =>
    false;
