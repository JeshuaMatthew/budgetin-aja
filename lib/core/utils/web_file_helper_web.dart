import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';
import 'package:web/web.dart' as web;
import 'web_file_helper.dart';

bool get supportsFilePicker => true;

bool get supportsWebSpeech =>
    globalContext.has('SpeechRecognition') ||
    globalContext.has('webkitSpeechRecognition');

bool get supportsAudioRecorder {
  final media = _mediaHelper();
  if (media != null) {
    try {
      return media.callMethod<JSBoolean>('supportsAudioRecorder'.toJS).toDart;
    } catch (_) {}
  }
  return false;
}

JSObject? _mediaHelper() {
  if (!globalContext.has('budgetinMedia')) return null;
  final obj = globalContext.getProperty('budgetinMedia'.toJS);
  if (obj != null && obj.isA<JSObject>()) {
    return obj as JSObject;
  }
  return null;
}

bool get supportsBrowserNotifications => globalContext.has('Notification');

String get browserNotificationPermission {
  if (!supportsBrowserNotifications) return 'unsupported';
  try {
    return web.Notification.permission;
  } catch (_) {
    return 'default';
  }
}

Future<PickedImageFile?> pickImageAsDataUrl({
  bool useCamera = false,
  double maxWidth = 1600,
  int imageQuality = 85,
}) async {
  final media = _mediaHelper();
  if (media != null) {
    try {
      final opts = <String, dynamic>{
        'accept': 'image/*',
        'readAsText': false,
        if (useCamera) 'capture': 'environment',
      }.jsify();
      final promise = media.callMethod<JSPromise<JSAny?>>('pickFile'.toJS, opts);
      final raw = (await promise.toDart)?.dartify();
      if (raw is String && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        final dataUrl = decoded['dataUrl'] as String? ?? '';
        if (dataUrl.isNotEmpty) {
          return PickedImageFile(
            fileName: decoded['fileName'] as String? ?? 'gambar.png',
            dataUrl: dataUrl,
          );
        }
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  final completer = Completer<PickedImageFile?>();
  try {
    final input = web.document.createElement('input') as web.HTMLInputElement;
    input.type = 'file';
    input.accept = 'image/*';
    input.style.display = 'none';
    if (useCamera) {
      input.setAttribute('capture', 'environment');
    }
    web.document.body?.appendChild(input);
    void cleanup() {
      try {
        input.remove();
      } catch (_) {}
    }

    input.onchange = (web.Event _) {
      final files = input.files;
      if (files == null || files.length == 0) {
        cleanup();
        if (!completer.isCompleted) completer.complete(null);
        return;
      }
      final file = files.item(0);
      if (file == null) {
        cleanup();
        if (!completer.isCompleted) completer.complete(null);
        return;
      }
      final reader = web.FileReader();
      reader.onload = (web.Event _) {
        cleanup();
        final result = reader.result?.dartify();
        if (result is String && result.isNotEmpty) {
          if (!completer.isCompleted) {
            completer.complete(
              PickedImageFile(
                fileName: file.name.isNotEmpty ? file.name : 'gambar.png',
                dataUrl: result,
              ),
            );
          }
        } else if (!completer.isCompleted) {
          completer.complete(null);
        }
      }.toJS;
      reader.onerror = (web.Event _) {
        cleanup();
        if (!completer.isCompleted) completer.complete(null);
      }.toJS;
      reader.readAsDataURL(file);
    }.toJS;
    input.click();
  } catch (_) {
    if (!completer.isCompleted) completer.complete(null);
  }
  return completer.future;
}

Future<String?> pickTextFile({
  String accept = '.csv,.txt,text/csv,text/plain',
}) async {
  final media = _mediaHelper();
  if (media != null) {
    try {
      final opts = <String, dynamic>{
        'accept': accept,
        'readAsText': true,
      }.jsify();
      final promise = media.callMethod<JSPromise<JSAny?>>('pickFile'.toJS, opts);
      final raw = (await promise.toDart)?.dartify();
      return raw is String && raw.isNotEmpty ? raw : null;
    } catch (_) {
      return null;
    }
  }
  return null;
}

Future<bool> downloadTextFile({
  required String fileName,
  required String content,
  String mimeType = 'text/csv;charset=utf-8',
}) async {
  try {
    final blob = web.Blob(
      [content.toJS].toJS,
      web.BlobPropertyBag(type: mimeType),
    );
    final url = web.URL.createObjectURL(blob);
    final anchor = web.document.createElement('a') as web.HTMLAnchorElement;
    anchor.href = url;
    anchor.download = fileName;
    anchor.click();
    web.URL.revokeObjectURL(url);
    return true;
  } catch (_) {
    return false;
  }
}

Future<bool> downloadBytesFile({
  required String fileName,
  required Uint8List bytes,
  String mimeType = 'application/pdf',
}) async {
  try {
    final jsBytes = bytes.toJS;
    final blob = web.Blob(
      [jsBytes].toJS,
      web.BlobPropertyBag(type: mimeType),
    );
    final url = web.URL.createObjectURL(blob);
    final anchor = web.document.createElement('a') as web.HTMLAnchorElement;
    anchor.href = url;
    anchor.download = fileName;
    anchor.click();
    web.URL.revokeObjectURL(url);
    return true;
  } catch (_) {
    return false;
  }
}

SpeechSessionHandle? startIndonesianSpeech({
  required void Function(String text, bool isFinal) onResult,
  required void Function(String? errorMessage) onDone,
}) {
  if (!supportsWebSpeech) {
    onDone('Browser ini belum mendukung Speech-to-Text.');
    return null;
  }

  var finished = false;
  String? errorMessage;

  void finish() {
    if (finished) return;
    finished = true;
    onDone(errorMessage);
  }

  try {
    final ctorName = globalContext.has('SpeechRecognition')
        ? 'SpeechRecognition'
        : 'webkitSpeechRecognition';
    final ctor = globalContext.getProperty(ctorName.toJS) as JSFunction;
    final rec = ctor.callAsConstructor<JSObject>();
    rec.setProperty('lang'.toJS, 'id-ID'.toJS);
    rec.setProperty('interimResults'.toJS, true.toJS);
    rec.setProperty('continuous'.toJS, true.toJS);
    rec.setProperty('maxAlternatives'.toJS, 1.toJS);

    rec.setProperty(
      'onresult'.toJS,
      ((JSObject ev) {
        try {
          final results = ev.getProperty('results'.toJS) as JSObject;
          final lenAny = results.getProperty('length'.toJS)?.dartify();
          final len = lenAny is num ? lenAny.toInt() : 0;
          final buf = StringBuffer();
          var lastFinal = false;

          for (var i = 0; i < len; i++) {
            final res = results.callMethod<JSObject>('item'.toJS, i.toJS);
            final alt = res.callMethod<JSObject>('item'.toJS, 0.toJS);
            final transcript = alt.getProperty('transcript'.toJS)?.dartify();
            final isFinalVal = res.getProperty('isFinal'.toJS)?.dartify();
            if (transcript is String && transcript.trim().isNotEmpty) {
              if (buf.isNotEmpty) buf.write(' ');
              buf.write(transcript.trim());
            }
            if (i == len - 1 && isFinalVal is bool) {
              lastFinal = isFinalVal;
            }
          }

          final combined = buf.toString().trim();
          if (combined.isNotEmpty) {
            onResult(combined, lastFinal);
          }
        } catch (_) {}
      }).toJS,
    );

    rec.setProperty(
      'onerror'.toJS,
      ((JSObject ev) {
        final code = ev.getProperty('error'.toJS)?.dartify()?.toString() ?? '';
        switch (code) {
          case 'not-allowed':
          case 'service-not-allowed':
            errorMessage =
                'Izin mikrofon ditolak browser. Aktifkan izin mikrofon di pengaturan browser ya.';
          case 'audio-capture':
            errorMessage =
                'Mikrofon tidak ditemukan. Pastikan mic tersambung atau tidak dipakai aplikasi lain.';
          case 'no-speech':
            errorMessage =
                'Suara belum kedengaran. Coba bicara lebih dekat ke mikrofon ya.';
          case 'network':
            errorMessage =
                'Koneksi ke layanan speech-to-text terganggu. Coba lagi ya.';
          case 'aborted':
            errorMessage = null;
          default:
            errorMessage = 'Gagal merekam suara ($code). Coba lagi ya.';
        }
        finish();
      }).toJS,
    );

    rec.setProperty('onend'.toJS, (() => finish()).toJS);
    rec.callMethod<JSAny?>('start'.toJS);

    return SpeechSessionHandle(
      stop: () {
        try {
          rec.callMethod<JSAny?>('stop'.toJS);
        } catch (_) {
          finish();
        }
      },
      cancel: () {
        try {
          rec.callMethod<JSAny?>('abort'.toJS);
        } catch (_) {
          finish();
        }
      },
    );
  } catch (_) {
    onDone('Gagal memulai mikrofon browser.');
    return null;
  }
}

Future<String?> listenIndonesianSpeech() {
  if (!supportsWebSpeech) return Future.value(null);
  final completer = Completer<String?>();
  void done(String? val) {
    if (!completer.isCompleted) completer.complete(val);
  }

  try {
    final ctorName = globalContext.has('SpeechRecognition')
        ? 'SpeechRecognition'
        : 'webkitSpeechRecognition';
    final ctor = globalContext.getProperty(ctorName.toJS) as JSFunction;
    final rec = ctor.callAsConstructor<JSObject>();
    rec.setProperty('lang'.toJS, 'id-ID'.toJS);
    rec.setProperty('interimResults'.toJS, false.toJS);
    rec.setProperty('maxAlternatives'.toJS, 1.toJS);
    rec.setProperty(
      'onresult'.toJS,
      ((JSObject ev) {
        try {
          final results = ev.getProperty('results'.toJS) as JSObject;
          final firstResult = results.callMethod<JSObject>('item'.toJS, 0.toJS);
          final firstAlt = firstResult.callMethod<JSObject>('item'.toJS, 0.toJS);
          final transcript = firstAlt.getProperty('transcript'.toJS)?.dartify();
          done(transcript is String ? transcript : null);
        } catch (_) {
          done(null);
        }
      }).toJS,
    );
    rec.setProperty('onerror'.toJS, (() => done(null)).toJS);
    rec.setProperty('onend'.toJS, (() => done(null)).toJS);
    rec.callMethod<JSAny?>('start'.toJS);
  } catch (_) {
    done(null);
  }
  return completer.future;
}

Future<String?> startAudioRecording() async {
  final media = _mediaHelper();
  if (media == null) return 'Fitur rekam audio belum siap. Muat ulang halaman ya.';
  try {
    final promise = media.callMethod<JSPromise<JSString>>('startAudioRecording'.toJS);
    final raw = (await promise.toDart).toDart;
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    if (decoded['ok'] == true) return null;
    return decoded['error'] as String? ?? 'Gagal memulai rekaman suara.';
  } catch (_) {
    return 'Gagal memulai rekaman suara.';
  }
}

Future<({RecordedAudioFile? audio, String? error})> stopAudioRecording() async {
  final media = _mediaHelper();
  if (media == null) {
    return (audio: null, error: 'Fitur rekam audio belum siap.');
  }
  try {
    final promise = media.callMethod<JSPromise<JSString>>('stopAudioRecording'.toJS);
    final raw = (await promise.toDart).toDart;
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    if (decoded['ok'] == true) {
      final mime = decoded['mimeType'] as String? ?? 'audio/webm';
      final b64 = decoded['base64'] as String? ?? '';
      if (b64.isNotEmpty) {
        return (
          audio: RecordedAudioFile(mimeType: mime, base64Data: b64),
          error: null,
        );
      }
    }
    return (
      audio: null,
      error: decoded['error'] as String? ?? 'Gagal memproses rekaman suara.',
    );
  } catch (_) {
    return (audio: null, error: 'Gagal memproses rekaman suara.');
  }
}

void cancelAudioRecording() {
  final media = _mediaHelper();
  if (media == null) return;
  try {
    media.callMethod<JSAny?>('cancelAudioRecording'.toJS);
  } catch (_) {}
}

Future<String> requestBrowserNotificationPermission() async {
  if (!supportsBrowserNotifications) return 'unsupported';
  try {
    final res = await web.Notification.requestPermission().toDart;
    return res.toDart;
  } catch (_) {
    return 'denied';
  }
}

bool showBrowserNotification({
  required String title,
  required String body,
}) {
  if (!supportsBrowserNotifications) return false;
  try {
    if (web.Notification.permission != 'granted') return false;
    web.Notification(title, web.NotificationOptions(body: body));
    return true;
  } catch (_) {
    return false;
  }
}
