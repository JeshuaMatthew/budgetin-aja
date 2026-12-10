import 'dart:async';
import 'dart:io' show Platform;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../../core/config/env_config.dart';
import 'firebase_bridge.dart';

Future<bool>? _initFuture;
bool _googleInitialized = false;
String? _lastInitError;
final Map<String, StreamSubscription<dynamic>> _subscriptions = {};

FirebaseOptions _envFirebaseOptions() {
  final oauthClient = EnvConfig.firebaseOAuthClientId.trim();
  return FirebaseOptions(
    apiKey: EnvConfig.firebaseApiKey.trim(),
    appId: EnvConfig.firebaseAppId.trim(),
    messagingSenderId: EnvConfig.firebaseMessagingSenderId.trim(),
    projectId: EnvConfig.firebaseProjectId.trim(),
    authDomain: EnvConfig.firebaseAuthDomain.trim().isEmpty
        ? null
        : EnvConfig.firebaseAuthDomain.trim(),
    storageBucket: EnvConfig.firebaseStorageBucket.trim().isEmpty
        ? null
        : EnvConfig.firebaseStorageBucket.trim(),
    iosClientId:
        defaultTargetPlatform == TargetPlatform.iOS && oauthClient.isNotEmpty
            ? oauthClient
            : null,
  );
}

Future<bool> _ensureFirebaseInitialized() {
  if (Platform.environment.containsKey('FLUTTER_TEST')) {
    return Future<bool>.value(false);
  }
  return _initFuture ??= () async {
    try {
      _lastInitError = null;
      await EnvConfig.load();

      if (Firebase.apps.isEmpty) {
        if (defaultTargetPlatform == TargetPlatform.android) {
          try {
            // Prefer native google-services.json resources when bundled.
            await Firebase.initializeApp();
          } catch (nativeErr) {
            if (!EnvConfig.isFirebaseConfigured) {
              _lastInitError = nativeErr.toString();
              return false;
            }
            await Firebase.initializeApp(options: _envFirebaseOptions());
          }
        } else {
          if (!EnvConfig.isFirebaseConfigured) {
            _lastInitError = 'Konfigurasi Firebase di .env belum lengkap.';
            return false;
          }
          await Firebase.initializeApp(options: _envFirebaseOptions());
        }
      }
      await _ensureGoogleSignInInitialized();
      return true;
    } catch (e) {
      _lastInitError = e.toString();
      _initFuture = null;
      return false;
    }
  }();
}

Future<void> _ensureGoogleSignInInitialized() async {
  if (_googleInitialized) return;
  final oauthClient = EnvConfig.firebaseOAuthClientId.trim();
  await GoogleSignIn.instance.initialize(
    clientId: defaultTargetPlatform == TargetPlatform.iOS && oauthClient.isNotEmpty
        ? oauthClient
        : null,
    serverClientId: oauthClient.isNotEmpty ? oauthClient : null,
  );
  _googleInitialized = true;
}

FirebaseFirestore _firestore() {
  final dbId = EnvConfig.firebaseFirestoreDatabaseId.trim();
  if (dbId.isNotEmpty && dbId != '(default)') {
    return FirebaseFirestore.instanceFor(app: Firebase.app(), databaseId: dbId);
  }
  return FirebaseFirestore.instance;
}

FirebaseAuthUserInfo? _serializeUser(User? user) {
  if (user == null) return null;
  final email = user.email ?? '';
  final displayName = (user.displayName ?? '').trim();
  return FirebaseAuthUserInfo(
    uid: user.uid,
    email: email,
    displayName: displayName.isNotEmpty
        ? displayName
        : (email.isNotEmpty ? email.split('@').first : 'Pengguna Budgetin Aja'),
    emailVerified: user.emailVerified,
  );
}

dynamic _normalizeValue(dynamic value) {
  if (value is Timestamp) {
    return value.toDate().toIso8601String();
  }
  if (value is DateTime) {
    return value.toIso8601String();
  }
  if (value is Map) {
    return value.map(
      (k, v) => MapEntry(k.toString(), _normalizeValue(v)),
    );
  }
  if (value is List) {
    return value.map(_normalizeValue).toList();
  }
  return value;
}

Map<String, dynamic> _normalizeDoc(String id, Map<String, dynamic> raw) {
  final out = <String, dynamic>{'_docId': id};
  for (final entry in raw.entries) {
    out[entry.key] = _normalizeValue(entry.value);
  }
  return out;
}

Future<bool> isConfigured() => _ensureFirebaseInitialized();

Future<FirebaseAuthUserInfo?> getCurrentUser() async {
  final ok = await _ensureFirebaseInitialized();
  if (!ok) return null;
  try {
    return _serializeUser(FirebaseAuth.instance.currentUser);
  } catch (_) {
    return null;
  }
}

Future<FirebaseAuthUserInfo?> signInWithGoogle() async {
  final ok = await _ensureFirebaseInitialized();
  if (!ok) {
    final detail = _lastInitError != null ? ' ($_lastInitError)' : '';
    throw Exception('Layanan Firebase belum terkonfigurasi. Periksa google-services.json / .env$detail');
  }
  if (!GoogleSignIn.instance.supportsAuthenticate()) {
    throw Exception('Masuk dengan Google tidak didukung di perangkat ini.');
  }
  try {
    final account = await GoogleSignIn.instance.authenticate();
    final idToken = account.authentication.idToken;
    if (idToken == null || idToken.isEmpty) {
      throw Exception('Token autentikasi Google tidak diterima.');
    }
    String? accessToken;
    try {
      final authz = await account.authorizationClient.authorizationForScopes(
        const ['email', 'profile'],
      );
      accessToken = authz?.accessToken;
    } catch (_) {}

    final cred = GoogleAuthProvider.credential(
      idToken: idToken,
      accessToken: accessToken,
    );
    final userCred = await FirebaseAuth.instance.signInWithCredential(cred);
    return _serializeUser(userCred.user);
  } on GoogleSignInException catch (e) {
    if (e.code == GoogleSignInExceptionCode.canceled) {
      throw Exception('Login Google dibatalkan.');
    }
    final desc = e.description ?? '';
    final lower = desc.toLowerCase();
    if (e.code == GoogleSignInExceptionCode.clientConfigurationError ||
        e.code == GoogleSignInExceptionCode.providerConfigurationError ||
        desc.contains('10') ||
        desc.contains('28444') ||
        lower.contains('developer') ||
        lower.contains('no credential available')) {
      throw Exception(
        'Konfigurasi Google Sign-In Android belum lengkap (pastikan SHA-1 keystore terdaftar di Firebase Console dan unduh ulang google-services.json). Detail: ${e.code.name} - $desc',
      );
    }
    throw Exception(desc.isNotEmpty ? '$desc (${e.code.name})' : 'Gagal masuk dengan Google.');
  } on FirebaseAuthException catch (e) {
    throw Exception(e.message ?? 'Gagal masuk ke Firebase (${e.code}).');
  }
}

Future<void> signOut() async {
  try {
    if (Firebase.apps.isNotEmpty) {
      await FirebaseAuth.instance.signOut();
    }
  } catch (_) {}
  try {
    if (_googleInitialized) {
      await GoogleSignIn.instance.signOut();
    }
  } catch (_) {}
}

Future<bool> checkIsAdmin() async {
  final ok = await _ensureFirebaseInitialized();
  if (!ok) return false;
  try {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return false;
    final adminEmail = EnvConfig.firebaseAdminEmail.trim();
    if (adminEmail.isNotEmpty && user.emailVerified && user.email == adminEmail) {
      return true;
    }
    final snap = await _firestore().doc('admins/${user.uid}').get();
    return snap.exists;
  } catch (_) {
    return false;
  }
}

Future<Map<String, dynamic>?> getDocument(String path) async {
  final ok = await _ensureFirebaseInitialized();
  if (!ok) return null;
  final snap = await _firestore().doc(path).get();
  if (!snap.exists || snap.data() == null) return null;
  return _normalizeDoc(snap.id, snap.data()!);
}

Future<void> setDocument(
  String path,
  Map<String, dynamic> data, {
  bool merge = true,
}) async {
  final ok = await _ensureFirebaseInitialized();
  if (!ok) return;
  await _firestore().doc(path).set(data, SetOptions(merge: merge));
}

Future<void> updateDocument(String path, Map<String, dynamic> data) async {
  final ok = await _ensureFirebaseInitialized();
  if (!ok) return;
  await _firestore().doc(path).update(data);
}

Future<void> deleteDocument(String path) async {
  final ok = await _ensureFirebaseInitialized();
  if (!ok) return;
  await _firestore().doc(path).delete();
}

Future<List<Map<String, dynamic>>> queryCollection(
  String collectionPath, {
  String? whereField,
  Object? whereValue,
}) async {
  final ok = await _ensureFirebaseInitialized();
  if (!ok) return const [];
  Query<Map<String, dynamic>> queryRef = _firestore().collection(collectionPath);
  if (whereField != null && whereField.isNotEmpty) {
    queryRef = queryRef.where(whereField, isEqualTo: whereValue);
  }
  final snap = await queryRef.get();
  return snap.docs.map((d) => _normalizeDoc(d.id, d.data())).toList();
}

void subscribeCollection(
  String key,
  String collectionPath, {
  String? whereField,
  Object? whereValue,
  required void Function(List<Map<String, dynamic>> rows) onData,
  void Function(String error)? onError,
}) {
  unsubscribe(key);
  _ensureFirebaseInitialized().then((ok) {
    if (!ok) return;
    Query<Map<String, dynamic>> queryRef = _firestore().collection(collectionPath);
    if (whereField != null && whereField.isNotEmpty) {
      queryRef = queryRef.where(whereField, isEqualTo: whereValue);
    }
    _subscriptions[key] = queryRef.snapshots().listen(
      (snap) {
        onData(snap.docs.map((d) => _normalizeDoc(d.id, d.data())).toList());
      },
      onError: (Object err) {
        onError?.call(err.toString());
      },
    );
  });
}

void subscribeDocument(
  String key,
  String docPath, {
  required void Function(Map<String, dynamic>? doc) onData,
  void Function(String error)? onError,
}) {
  unsubscribe(key);
  _ensureFirebaseInitialized().then((ok) {
    if (!ok) return;
    _subscriptions[key] = _firestore().doc(docPath).snapshots().listen(
      (snap) {
        if (!snap.exists || snap.data() == null) {
          onData(null);
        } else {
          onData(_normalizeDoc(snap.id, snap.data()!));
        }
      },
      onError: (Object err) {
        onError?.call(err.toString());
      },
    );
  });
}

void unsubscribe(String key) {
  _subscriptions.remove(key)?.cancel();
}
