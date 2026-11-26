import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import '../../core/config/env_config.dart';
import 'firebase_bridge.dart';

Future<bool>? _initFuture;

Future<JSObject?> _waitForBridge() async {
  for (var i = 0; i < 40; i++) {
    if (globalContext.has('budgetinFirebase')) {
      final obj = globalContext.getProperty('budgetinFirebase'.toJS);
      if (obj != null && obj.isA<JSObject>()) {
        return obj as JSObject;
      }
    }
    await Future<void>.delayed(const Duration(milliseconds: 75));
  }
  return null;
}

Future<bool> _ensureInitialized(JSObject bridge) {
  return _initFuture ??= () async {
    await EnvConfig.load();
    if (!EnvConfig.isFirebaseConfigured) return false;
    final payload = jsonEncode(EnvConfig.firebaseConfigMap());
    return bridge.callMethod<JSBoolean>('init'.toJS, payload.toJS).toDart;
  }();
}

Future<bool> isConfigured() async {
  final bridge = await _waitForBridge();
  if (bridge == null) return false;
  return _ensureInitialized(bridge);
}

Future<FirebaseAuthUserInfo?> getCurrentUser() async {
  final bridge = await _waitForBridge();
  if (bridge == null) return null;
  final promise = bridge.callMethod<JSPromise<JSString>>('getCurrentUserJson'.toJS);
  final raw = (await promise.toDart).toDart;
  final decoded = jsonDecode(raw);
  if (decoded is Map<String, dynamic>) {
    return FirebaseAuthUserInfo.fromJson(decoded);
  }
  return null;
}

Future<FirebaseAuthUserInfo?> signInWithGoogle() async {
  final bridge = await _waitForBridge();
  if (bridge == null) {
    throw Exception('Layanan Firebase Web belum siap. Muat ulang halaman dan coba lagi.');
  }
  final promise = bridge.callMethod<JSPromise<JSString>>('signInWithGoogleJson'.toJS);
  final raw = (await promise.toDart).toDart;
  final decoded = jsonDecode(raw);
  if (decoded is Map<String, dynamic>) {
    return FirebaseAuthUserInfo.fromJson(decoded);
  }
  return null;
}

Future<void> signOut() async {
  final bridge = await _waitForBridge();
  if (bridge == null) return;
  final promise = bridge.callMethod<JSPromise<JSAny?>>('signOut'.toJS);
  await promise.toDart;
}

Future<bool> checkIsAdmin() async {
  final bridge = await _waitForBridge();
  if (bridge == null) return false;
  final promise = bridge.callMethod<JSPromise<JSBoolean>>('checkIsAdmin'.toJS);
  return (await promise.toDart).toDart;
}

Future<Map<String, dynamic>?> getDocument(String path) async {
  final bridge = await _waitForBridge();
  if (bridge == null) return null;
  final promise = bridge.callMethod<JSPromise<JSString>>('getDocumentJson'.toJS, path.toJS);
  final raw = (await promise.toDart).toDart;
  final decoded = jsonDecode(raw);
  return decoded is Map<String, dynamic> ? decoded : null;
}

Future<void> setDocument(
  String path,
  Map<String, dynamic> data, {
  bool merge = true,
}) async {
  final bridge = await _waitForBridge();
  if (bridge == null) return;
  final promise = bridge.callMethod<JSPromise<JSAny?>>(
    'setDocumentJson'.toJS,
    path.toJS,
    jsonEncode(data).toJS,
    merge.toJS,
  );
  await promise.toDart;
}

Future<void> updateDocument(String path, Map<String, dynamic> data) async {
  final bridge = await _waitForBridge();
  if (bridge == null) return;
  final promise = bridge.callMethod<JSPromise<JSAny?>>(
    'updateDocumentJson'.toJS,
    path.toJS,
    jsonEncode(data).toJS,
  );
  await promise.toDart;
}

Future<void> deleteDocument(String path) async {
  final bridge = await _waitForBridge();
  if (bridge == null) return;
  final promise = bridge.callMethod<JSPromise<JSAny?>>('deleteDocument'.toJS, path.toJS);
  await promise.toDart;
}

Future<List<Map<String, dynamic>>> queryCollection(
  String collectionPath, {
  String? whereField,
  Object? whereValue,
}) async {
  final bridge = await _waitForBridge();
  if (bridge == null) return const [];
  final promise = bridge.callMethod<JSPromise<JSString>>(
    'queryCollectionJson'.toJS,
    collectionPath.toJS,
    (whereField ?? '').toJS,
    whereValue?.jsify(),
  );
  final raw = (await promise.toDart).toDart;
  final list = jsonDecode(raw) as List;
  return list.whereType<Map<String, dynamic>>().toList();
}

void subscribeCollection(
  String key,
  String collectionPath, {
  String? whereField,
  Object? whereValue,
  required void Function(List<Map<String, dynamic>> rows) onData,
  void Function(String error)? onError,
}) {
  if (!globalContext.has('budgetinFirebase')) return;
  final bridge = globalContext.getProperty('budgetinFirebase'.toJS) as JSObject?;
  if (bridge == null) return;

  final onDataJs = ((JSString raw) {
    try {
      final list = jsonDecode(raw.toDart) as List;
      onData(list.whereType<Map<String, dynamic>>().toList());
    } catch (_) {}
  }).toJS;

  final onErrJs = ((JSString msg) {
    onError?.call(msg.toDart);
  }).toJS;

  bridge.callMethodVarArgs<JSAny?>(
    'subscribeCollectionJson'.toJS,
    [
      key.toJS,
      collectionPath.toJS,
      (whereField ?? '').toJS,
      whereValue?.jsify(),
      onDataJs,
      onErrJs,
    ],
  );
}

void subscribeDocument(
  String key,
  String docPath, {
  required void Function(Map<String, dynamic>? doc) onData,
  void Function(String error)? onError,
}) {
  if (!globalContext.has('budgetinFirebase')) return;
  final bridge = globalContext.getProperty('budgetinFirebase'.toJS) as JSObject?;
  if (bridge == null) return;

  final onDataJs = ((JSString raw) {
    try {
      final decoded = jsonDecode(raw.toDart);
      onData(decoded is Map<String, dynamic> ? decoded : null);
    } catch (_) {}
  }).toJS;

  final onErrJs = ((JSString msg) {
    onError?.call(msg.toDart);
  }).toJS;

  bridge.callMethodVarArgs<JSAny?>(
    'subscribeDocumentJson'.toJS,
    [key.toJS, docPath.toJS, onDataJs, onErrJs],
  );
}

void unsubscribe(String key) {
  if (!globalContext.has('budgetinFirebase')) return;
  final bridge = globalContext.getProperty('budgetinFirebase'.toJS) as JSObject?;
  bridge?.callMethod<JSAny?>('unsubscribe'.toJS, key.toJS);
}
