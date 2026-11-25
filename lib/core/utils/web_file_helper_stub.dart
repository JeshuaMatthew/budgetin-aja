import 'dart:typed_data';
import 'web_file_helper.dart';

bool get supportsFilePicker => false;
bool get supportsWebSpeech => false;
bool get supportsBrowserNotifications => false;
String get browserNotificationPermission => 'unsupported';

Future<PickedImageFile?> pickImageAsDataUrl() async => null;

bool downloadTextFile({
  required String fileName,
  required String content,
  String mimeType = 'text/csv;charset=utf-8',
}) =>
    false;

bool downloadBytesFile({
  required String fileName,
  required Uint8List bytes,
  String mimeType = 'application/pdf',
}) =>
    false;

Future<String?> listenIndonesianSpeech() async => null;

Future<String> requestBrowserNotificationPermission() async => 'unsupported';

bool showBrowserNotification({
  required String title,
  required String body,
}) =>
    false;
