import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';
import 'package:web/web.dart' as web;
import 'web_file_helper.dart';

bool get supportsFilePicker => true;

bool get supportsWebSpeech =>
    globalContext.has('SpeechRecognition') ||
    globalContext.has('webkitSpeechRecognition');

bool get supportsBrowserNotifications => globalContext.has('Notification');

String get browserNotificationPermission {
  if (!supportsBrowserNotifications) return 'unsupported';
  try {
    return web.Notification.permission;
  } catch (_) {
    return 'default';
  }
}

Future<PickedImageFile?> pickImageAsDataUrl() {
  final completer = Completer<PickedImageFile?>();
  try {
    final input = web.document.createElement('input') as web.HTMLInputElement;
    input.type = 'file';
    input.accept = 'image/*';
    input.onchange = (web.Event _) {
      final files = input.files;
      if (files == null || files.length == 0) {
        if (!completer.isCompleted) completer.complete(null);
        return;
      }
      final file = files.item(0);
      if (file == null) {
        if (!completer.isCompleted) completer.complete(null);
        return;
      }
      final reader = web.FileReader();
      reader.onload = (web.Event _) {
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

bool downloadTextFile({
  required String fileName,
  required String content,
  String mimeType = 'text/csv;charset=utf-8',
}) {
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

bool downloadBytesFile({
  required String fileName,
  required Uint8List bytes,
  String mimeType = 'application/pdf',
}) {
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
