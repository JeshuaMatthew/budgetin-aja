import 'package:flutter/services.dart' show rootBundle;

/// Loads environment variables from the `.env` asset (with `--dart-define` fallback).
class EnvConfig {
  EnvConfig._();

  static final Map<String, String> _values = {};
  static Future<void>? _loadFuture;

  /// Loads and parses `.env` once. Safe to call multiple times.
  static Future<void> load() => _loadFuture ??= _loadInternal();

  static Future<void> _loadInternal() async {
    try {
      final raw = await rootBundle.loadString('.env');
      for (final rawLine in raw.split('\n')) {
        final line = rawLine.trim();
        if (line.isEmpty || line.startsWith('#')) continue;
        final eqIndex = line.indexOf('=');
        if (eqIndex <= 0) continue;
        final key = line.substring(0, eqIndex).trim();
        var value = line.substring(eqIndex + 1).trim();
        if ((value.startsWith('"') && value.endsWith('"')) ||
            (value.startsWith("'") && value.endsWith("'"))) {
          if (value.length >= 2) {
            value = value.substring(1, value.length - 1);
          }
        }
        _values[key] = value;
      }
    } catch (_) {
      // Fallback to --dart-define values when .env asset is absent.
    }
  }

  static String get(String key, {String fallback = ''}) {
    final fromFile = _values[key];
    if (fromFile != null) return fromFile;
    return fallback;
  }

  static String get firebaseProjectId => get(
        'FIREBASE_PROJECT_ID',
        fallback: const String.fromEnvironment('FIREBASE_PROJECT_ID'),
      );

  static String get firebaseAppId => get(
        'FIREBASE_APP_ID',
        fallback: const String.fromEnvironment('FIREBASE_APP_ID'),
      );

  static String get firebaseApiKey => get(
        'FIREBASE_API_KEY',
        fallback: const String.fromEnvironment('FIREBASE_API_KEY'),
      );

  static String get firebaseAuthDomain => get(
        'FIREBASE_AUTH_DOMAIN',
        fallback: const String.fromEnvironment('FIREBASE_AUTH_DOMAIN'),
      );

  static String get firebaseFirestoreDatabaseId => get(
        'FIREBASE_FIRESTORE_DATABASE_ID',
        fallback: const String.fromEnvironment('FIREBASE_FIRESTORE_DATABASE_ID'),
      );

  static String get firebaseStorageBucket => get(
        'FIREBASE_STORAGE_BUCKET',
        fallback: const String.fromEnvironment('FIREBASE_STORAGE_BUCKET'),
      );

  static String get firebaseMessagingSenderId => get(
        'FIREBASE_MESSAGING_SENDER_ID',
        fallback: const String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID'),
      );

  static String get firebaseMeasurementId => get(
        'FIREBASE_MEASUREMENT_ID',
        fallback: const String.fromEnvironment('FIREBASE_MEASUREMENT_ID'),
      );

  static String get firebaseOAuthClientId => get(
        'FIREBASE_OAUTH_CLIENT_ID',
        fallback: const String.fromEnvironment('FIREBASE_OAUTH_CLIENT_ID'),
      );

  static String get firebaseRecaptchaSiteKey => get(
        'FIREBASE_RECAPTCHA_SITE_KEY',
        fallback: const String.fromEnvironment('FIREBASE_RECAPTCHA_SITE_KEY'),
      );

  static String get firebaseAdminEmail => get(
        'FIREBASE_ADMIN_EMAIL',
        fallback: const String.fromEnvironment('FIREBASE_ADMIN_EMAIL'),
      );

  static String get geminiApiKey => get(
        'GEMINI_API_KEY',
        fallback: const String.fromEnvironment('GEMINI_API_KEY'),
      );

  static String get geminiModel {
    final m = get(
      'GEMINI_MODEL',
      fallback: const String.fromEnvironment('GEMINI_MODEL'),
    );
    return m.isNotEmpty ? m : 'gemini-3.5-flash-lite';
  }

  static String get vercelBlobUploadUrl => get(
        'VERCEL_BLOB_UPLOAD_URL',
        fallback: const String.fromEnvironment('VERCEL_BLOB_UPLOAD_URL'),
      );

  static String get vercelBlobToken {
    final v = get(
      'VERCEL_BLOB_READ_WRITE_TOKEN',
      fallback: const String.fromEnvironment('VERCEL_BLOB_READ_WRITE_TOKEN'),
    );
    if (v.trim().isNotEmpty) return v;
    return get(
      'BLOB_READ_WRITE_TOKEN',
      fallback: const String.fromEnvironment('BLOB_READ_WRITE_TOKEN'),
    );
  }

  static bool get hasVercelBlob =>
      vercelBlobUploadUrl.trim().isNotEmpty || vercelBlobToken.trim().isNotEmpty;

  static bool get hasGeminiApiKey => geminiApiKey.trim().isNotEmpty;

  static bool get isFirebaseConfigured =>
      firebaseProjectId.isNotEmpty &&
      firebaseAppId.isNotEmpty &&
      firebaseApiKey.isNotEmpty;

  static Map<String, dynamic> firebaseConfigMap() => {
        'projectId': firebaseProjectId,
        'appId': firebaseAppId,
        'apiKey': firebaseApiKey,
        'authDomain': firebaseAuthDomain,
        'firestoreDatabaseId': firebaseFirestoreDatabaseId,
        'storageBucket': firebaseStorageBucket,
        'messagingSenderId': firebaseMessagingSenderId,
        'measurementId': firebaseMeasurementId,
        'oAuthClientId': firebaseOAuthClientId,
        'recaptchaSiteKey': firebaseRecaptchaSiteKey,
        'adminEmail': firebaseAdminEmail,
      };
}
