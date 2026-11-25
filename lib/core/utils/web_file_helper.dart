import 'dart:typed_data';
import 'web_file_helper_stub.dart'
    if (dart.library.js_interop) 'web_file_helper_web.dart' as impl;

class PickedImageFile {
  const PickedImageFile({required this.fileName, required this.dataUrl});

  final String fileName;
  final String dataUrl;
}

class WebFileHelper {
  WebFileHelper._();

  static bool get supportsFilePicker => impl.supportsFilePicker;
  static bool get supportsWebSpeech => impl.supportsWebSpeech;
  static bool get supportsBrowserNotifications => impl.supportsBrowserNotifications;
  static String get browserNotificationPermission => impl.browserNotificationPermission;

  static Future<PickedImageFile?> pickImageAsDataUrl() =>
      impl.pickImageAsDataUrl();

  static bool downloadTextFile({
    required String fileName,
    required String content,
    String mimeType = 'text/csv;charset=utf-8',
  }) =>
      impl.downloadTextFile(
        fileName: fileName,
        content: content,
        mimeType: mimeType,
      );

  static bool downloadBytesFile({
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

  static Future<String> requestBrowserNotificationPermission() =>
      impl.requestBrowserNotificationPermission();

  static bool showBrowserNotification({
    required String title,
    required String body,
  }) =>
      impl.showBrowserNotification(title: title, body: body);
}
