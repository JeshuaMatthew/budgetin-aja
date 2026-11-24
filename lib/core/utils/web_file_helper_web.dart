import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'web_file_helper.dart';

bool get supportsFilePicker => true;

bool get supportsWebSpeech {
  return globalContext.has('SpeechRecognition') ||
      globalContext.has('webkitSpeechRecognition');
}

Future<PickedImageFile?> pickImageAsDataUrl() {
  final Completer<PickedImageFile?> completer = Completer<PickedImageFile?>();
  try {
    final JSObject doc = globalContext['document']! as JSObject;
    final JSObject input = doc.callMethod<JSObject>(
      'createElement'.toJS,
      'input'.toJS,
    );
    input['type'] = 'file'.toJS;
    input['accept'] = 'image/*'.toJS;

    final JSFunction onChange = ((JSAny? _) {
      try {
        final JSObject? files = input['files'] as JSObject?;
        final int length = (files?['length'] as JSNumber?)?.toDartInt ?? 0;
        if (files == null || length == 0) {
          if (!completer.isCompleted) completer.complete(null);
          return;
        }
        final JSObject file = files.callMethod<JSObject>('item'.toJS, 0.toJS);
        final String name =
            (file['name'] as JSString?)?.toDart ?? 'gambar.png';

        final JSFunction fileReaderCtor =
            globalContext['FileReader']! as JSFunction;
        final JSObject reader = fileReaderCtor.callAsConstructor<JSObject>();

        reader['onload'] = ((JSAny? __) {
          final String? result = (reader['result'] as JSString?)?.toDart;
          if (!completer.isCompleted) {
            if (result != null && result.isNotEmpty) {
              completer.complete(
                PickedImageFile(fileName: name, dataUrl: result),
              );
            } else {
              completer.complete(null);
            }
          }
        }).toJS;

        reader['onerror'] = ((JSAny? __) {
          if (!completer.isCompleted) completer.complete(null);
        }).toJS;

        reader.callMethod<JSAny?>('readAsDataURL'.toJS, file);
      } catch (_) {
        if (!completer.isCompleted) completer.complete(null);
      }
    }).toJS;

    input['onchange'] = onChange;
    input.callMethod<JSAny?>('click'.toJS);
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
    final JSFunction blobCtor = globalContext['Blob']! as JSFunction;
    final JSObject bag = JSObject();
    bag['type'] = mimeType.toJS;
    final JSArray<JSString> parts = <JSString>[content.toJS].toJS;
    final JSObject blob = blobCtor.callAsConstructor<JSObject>(parts, bag);

    final JSObject urlApi = globalContext['URL']! as JSObject;
    final String objectUrl = urlApi
        .callMethod<JSString>('createObjectURL'.toJS, blob)
        .toDart;

    final JSObject doc = globalContext['document']! as JSObject;
    final JSObject anchor = doc.callMethod<JSObject>(
      'createElement'.toJS,
      'a'.toJS,
    );
    anchor['href'] = objectUrl.toJS;
    anchor['download'] = fileName.toJS;
    anchor.callMethod<JSAny?>('click'.toJS);
    urlApi.callMethod<JSAny?>('revokeObjectURL'.toJS, objectUrl.toJS);
    return true;
  } catch (_) {
    return false;
  }
}

Future<String?> listenIndonesianSpeech() {
  if (!supportsWebSpeech) return Future<String?>.value(null);
  final Completer<String?> completer = Completer<String?>();
  try {
    final JSFunction ctor =
        (globalContext['SpeechRecognition'] ??
            globalContext['webkitSpeechRecognition'])! as JSFunction;
    final JSObject rec = ctor.callAsConstructor<JSObject>();
    rec['lang'] = 'id-ID'.toJS;
    rec['interimResults'] = false.toJS;
    rec['maxAlternatives'] = 1.toJS;

    rec['onresult'] = ((JSAny? event) {
      try {
        final JSObject? ev = event as JSObject?;
        final JSObject? results = ev?['results'] as JSObject?;
        final JSObject? firstList = results?.callMethod<JSObject>(
          'item'.toJS,
          0.toJS,
        );
        final JSObject? firstAlt = firstList?.callMethod<JSObject>(
          'item'.toJS,
          0.toJS,
        );
        final String? transcript =
            (firstAlt?['transcript'] as JSString?)?.toDart;
        if (!completer.isCompleted) completer.complete(transcript);
      } catch (_) {
        if (!completer.isCompleted) completer.complete(null);
      }
    }).toJS;

    rec['onerror'] = ((JSAny? _) {
      if (!completer.isCompleted) completer.complete(null);
    }).toJS;

    rec['onend'] = ((JSAny? _) {
      if (!completer.isCompleted) completer.complete(null);
    }).toJS;

    rec.callMethod<JSAny?>('start'.toJS);
  } catch (_) {
    if (!completer.isCompleted) completer.complete(null);
  }
  return completer.future;
}
