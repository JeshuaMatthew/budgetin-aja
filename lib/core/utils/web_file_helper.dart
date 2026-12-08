import 'dart:typed_data';
import 'web_file_helper_stub.dart'
    if (dart.library.js_interop) 'web_file_helper_web.dart'
    if (dart.library.io) 'web_file_helper_io.dart' as impl;

class PickedImageFile {
  const PickedImageFile({required this.fileName, required this.dataUrl});

  final String fileName;
  final String dataUrl;
}

class SpeechSessionHandle {
  const SpeechSessionHandle({required this.stop, required this.cancel});

  final void Function() stop;
  final void Function() cancel;
}

class RecordedAudioFile {
  const RecordedAudioFile({required this.mimeType, required this.base64Data});

  final String mimeType;
  final String base64Data;
}

class WebFileHelper {
  WebFileHelper._();

  static bool get supportsFilePicker => impl.supportsFilePicker;
  static bool get supportsWebSpeech => impl.supportsWebSpeech;
  static bool get supportsAudioRecorder => impl.supportsAudioRecorder;
  static bool get supportsMicRecording => supportsWebSpeech || supportsAudioRecorder;
  static bool get supportsBrowserNotifications => impl.supportsBrowserNotifications;
  static String get browserNotificationPermission => impl.browserNotificationPermission;

  static Future<PickedImageFile?> pickImageAsDataUrl({
    bool useCamera = false,
    double maxWidth = 1600,
    int imageQuality = 85,
  }) =>
      impl.pickImageAsDataUrl(
        useCamera: useCamera,
        maxWidth: maxWidth,
        imageQuality: imageQuality,
      );

  static Future<String?> pickTextFile({
    String accept = '.csv,.txt,text/csv,text/plain',
  }) =>
      impl.pickTextFile(accept: accept);

  static Future<bool> downloadTextFile({
    required String fileName,
    required String content,
    String mimeType = 'text/csv;charset=utf-8',
  }) =>
      impl.downloadTextFile(
        fileName: fileName,
        content: content,
        mimeType: mimeType,
      );

  static Future<bool> downloadBytesFile({
    required String fileName,
    required Uint8List bytes,
    String mimeType = 'application/pdf',
  }) =>
      impl.downloadBytesFile(
        fileName: fileName,
        bytes: bytes,
        mimeType: mimeType,
      );

  static Future<String?> listenIndonesianSpeech() =>
      impl.listenIndonesianSpeech();

  static SpeechSessionHandle? startIndonesianSpeech({
    required void Function(String text, bool isFinal) onResult,
    required void Function(String? errorMessage) onDone,
  }) =>
      impl.startIndonesianSpeech(onResult: onResult, onDone: onDone);

  static Future<String?> startAudioRecording() => impl.startAudioRecording();

  static Future<({RecordedAudioFile? audio, String? error})> stopAudioRecording() =>
      impl.stopAudioRecording();

  static void cancelAudioRecording() => impl.cancelAudioRecording();

  static Future<String> requestBrowserNotificationPermission() =>
      impl.requestBrowserNotificationPermission();

  static bool showBrowserNotification({
    required String title,
    required String body,
  }) =>
      impl.showBrowserNotification(title: title, body: body);
}
