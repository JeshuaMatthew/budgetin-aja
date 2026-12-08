import 'firebase_bridge_stub.dart'
    if (dart.library.js_interop) 'firebase_bridge_web.dart'
    if (dart.library.io) 'firebase_bridge_io.dart' as impl;

class FirebaseAuthUserInfo {
  const FirebaseAuthUserInfo({
    required this.uid,
    required this.email,
    required this.displayName,
    required this.emailVerified,
  });

  final String uid;
  final String email;
  final String displayName;
  final bool emailVerified;

  factory FirebaseAuthUserInfo.fromJson(Map<String, dynamic> m) => FirebaseAuthUserInfo(
        uid: m['uid'] as String,
        email: m['email'] as String? ?? '',
        displayName: m['displayName'] as String? ?? 'Pengguna Budgetin Aja',
        emailVerified: m['emailVerified'] as bool? ?? false,
      );
}

class FirebaseBridge {
  FirebaseBridge._();

  static Future<bool> isConfigured() => impl.isConfigured();

  static Future<FirebaseAuthUserInfo?> getCurrentUser() => impl.getCurrentUser();

  static Future<FirebaseAuthUserInfo?> signInWithGoogle() => impl.signInWithGoogle();

  static Future<void> signOut() => impl.signOut();

  static Future<bool> checkIsAdmin() => impl.checkIsAdmin();

  static Future<Map<String, dynamic>?> getDocument(String path) =>
      impl.getDocument(path);

  static Future<void> setDocument(
    String path,
    Map<String, dynamic> data, {
    bool merge = true,
  }) =>
      impl.setDocument(path, data, merge: merge);

  static Future<void> updateDocument(String path, Map<String, dynamic> data) =>
      impl.updateDocument(path, data);

  static Future<void> deleteDocument(String path) => impl.deleteDocument(path);

  static Future<List<Map<String, dynamic>>> queryCollection(
    String collectionPath, {
    String? whereField,
    Object? whereValue,
  }) =>
      impl.queryCollection(
        collectionPath,
        whereField: whereField,
        whereValue: whereValue,
      );

  static void subscribeCollection(
    String key,
    String collectionPath, {
    String? whereField,
    Object? whereValue,
    required void Function(List<Map<String, dynamic>> rows) onData,
    void Function(String error)? onError,
  }) =>
      impl.subscribeCollection(
        key,
        collectionPath,
        whereField: whereField,
        whereValue: whereValue,
        onData: onData,
        onError: onError,
      );

  static void subscribeDocument(
    String key,
    String docPath, {
    required void Function(Map<String, dynamic>? doc) onData,
    void Function(String error)? onError,
  }) =>
      impl.subscribeDocument(
        key,
        docPath,
        onData: onData,
        onError: onError,
      );

  static void unsubscribe(String key) => impl.unsubscribe(key);
}
