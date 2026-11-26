import 'dart:typed_data';
import 'web_file_helper.dart';

bool get supportsFilePicker => false;
bool get supportsWebSpeech => false;
bool get supportsAudioRecorder => false;
bool get supportsBrowserNotifications => false;
String get browserNotificationPermission => 'unsupported';

Future<PickedImageFile?> pickImageAsDataUrl({bool useCamera = false}) async => null;

Future<String?> pickTextFile({
  String accept = '.csv,.txt,text/csv,text/plain',
}) async =>
    null;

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

SpeechSessionHandle? startIndonesianSpeech({
  required void Function(String text, bool isFinal) onResult,
  required void Function(String? errorMessage) onDone,
}) {
  onDone('Mikrofon web hanya tersedia saat dijalankan di browser.');
  return null;
}

Future<String?> startAudioRecording() async =>
    'Rekam suara hanya tersedia saat dijalankan di browser.';

Future<({RecordedAudioFile? audio, String? error})> stopAudioRecording() async =>
    (audio: null, error: 'Rekam suara hanya tersedia saat dijalankan di browser.');

void cancelAudioRecording() {}

Future<String> requestBrowserNotificationPermission() async => 'unsupported';

bool showBrowserNotification({
  required String title,
  required String body,
}) =>
    false;
