import 'web_file_helper.dart';

bool get supportsFilePicker => false;

bool get supportsWebSpeech => false;

Future<PickedImageFile?> pickImageAsDataUrl() async => null;

bool downloadTextFile({
  required String fileName,
  required String content,
  String mimeType = 'text/csv;charset=utf-8',
}) =>
    false;

Future<String?> listenIndonesianSpeech() async => null;
