import 'firebase_bridge.dart';

Future<bool> isConfigured() async => false;

Future<FirebaseAuthUserInfo?> getCurrentUser() async => null;

Future<FirebaseAuthUserInfo?> signInWithGoogle() async {
  throw Exception('Firebase Auth hanya tersedia di mode web.');
}

Future<void> signOut() async {}

Future<bool> checkIsAdmin() async => false;

Future<Map<String, dynamic>?> getDocument(String path) async => null;

Future<void> setDocument(
  String path,
  Map<String, dynamic> data, {
  bool merge = true,
}) async {}

Future<void> updateDocument(String path, Map<String, dynamic> data) async {}

Future<void> deleteDocument(String path) async {}

Future<List<Map<String, dynamic>>> queryCollection(
  String collectionPath, {
  String? whereField,
  Object? whereValue,
}) async =>
    const [];

void subscribeCollection(
  String key,
  String collectionPath, {
  String? whereField,
  Object? whereValue,
  required void Function(List<Map<String, dynamic>> rows) onData,
  void Function(String error)? onError,
}) {}

void subscribeDocument(
  String key,
  String docPath, {
  required void Function(Map<String, dynamic>? doc) onData,
  void Function(String error)? onError,
}) {}

void unsubscribe(String key) {}
