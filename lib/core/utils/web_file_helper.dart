import 'web_file_helper_stub.dart'
    if (dart.library.js_interop) 'web_file_helper_web.dart' as impl;

class PickedImageFile {
  const PickedImageFile({
    required this.fileName,
    required this.dataUrl,
  });

  final String fileName;
  final String dataUrl;
}

class WebFileHelper {
  WebFileHelper._();

  static bool get supportsFilePicker => impl.supportsFilePicker;

  static bool get supportsWebSpeech => impl.supportsWebSpeech;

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

  static Future<String?> listenIndonesianSpeech() =>
      impl.listenIndonesianSpeech();
}
