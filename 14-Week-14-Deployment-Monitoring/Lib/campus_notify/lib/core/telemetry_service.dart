import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Abstraksi sink telemetry agar pencatatan Analytics & Crashlytics dapat diuji offline.
abstract interface class TelemetrySink {
  Future<void> logEvent(String name, Map<String, Object>? parameters);

  Future<void> recordError(
    Object error,
    StackTrace stack, {
    String? reason,
    bool fatal = false,
  });

  void triggerTestCrash();
}

/// Implementasi produksi yang meneruskan event ke Firebase Analytics & Crashlytics.
class FirebaseTelemetrySink implements TelemetrySink {
  const FirebaseTelemetrySink();

  @override
  Future<void> logEvent(String name, Map<String, Object>? parameters) async {
    if (Firebase.apps.isEmpty) return;
    await FirebaseAnalytics.instance.logEvent(
      name: name,
      parameters: parameters,
    );
  }

  @override
  Future<void> recordError(
    Object error,
    StackTrace stack, {
    String? reason,
    bool fatal = false,
  }) async {
    if (Firebase.apps.isEmpty) return;
    await FirebaseCrashlytics.instance.recordError(
      error,
      stack,
      reason: reason,
      fatal: fatal,
    );
  }

  @override
  void triggerTestCrash() {
    if (Firebase.apps.isEmpty) return;
    FirebaseCrashlytics.instance.crash();
  }
}

/// Layanan telemetry dengan guardrail privasi agar data pribadi tidak pernah terkirim.
class TelemetryService {
  final TelemetrySink _sink;

  const TelemetryService({TelemetrySink? sink})
    : _sink = sink ?? const FirebaseTelemetrySink();

  static const Set<String> _blockedKeys = {
    'email',
    'password',
    'token',
    'access_token',
    'refresh_token',
    'fcm_token',
    'api_key',
    'ai_api_key',
    'nik',
    'phone',
    'phone_number',
    'no_hp',
    'message',
    'prompt',
    'query',
    'body',
    'content',
    'user_id',
    'nim',
  };

  static final RegExp _emailPattern = RegExp(
    r'[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}',
  );
  static final RegExp _nikPattern = RegExp(r'\b\d{16}\b');
  static final RegExp _phonePattern = RegExp(
    r'(?:(?<!\w)\+62|\b(?:62|08))[0-9]{8,12}\b',
  );
  static final RegExp _bearerPattern = RegExp(
    r'Bearer\s+[A-Za-z0-9\-._~+/]+=*',
    caseSensitive: false,
  );
  static final RegExp _querySecretPattern = RegExp(
    r'([?&](?:key|token|secret|auth)=)[^&\s]+',
    caseSensitive: false,
  );
  static final RegExp _urlPattern = RegExp(r'https?://[^\s)\]]+');

  /// Membersihkan log mentah dari token, email, NIK, nomor telepon, dan URL privat
  /// sebelum dibagikan ke AI untuk analisis triage.
  static String sanitizeLogForAi(String rawLog) {
    return rawLog
        .replaceAll(_bearerPattern, 'Bearer [REDACTED_TOKEN]')
        .replaceAllMapped(_querySecretPattern, (m) => '${m[1]}[REDACTED]')
        .replaceAll(_urlPattern, '[REDACTED_URL]')
        .replaceAll(_emailPattern, '[REDACTED_EMAIL]')
        .replaceAll(_nikPattern, '[REDACTED_NIK]')
        .replaceAll(_phonePattern, '[REDACTED_PHONE]');
  }

  /// Membersihkan parameter dari key sensitif dan nilai PII sebelum dikirim ke Analytics.
  static Map<String, Object>? sanitizeParameters(
    Map<String, Object>? rawParameters,
  ) {
    if (rawParameters == null || rawParameters.isEmpty) return null;

    final sanitized = <String, Object>{};
    for (final entry in rawParameters.entries) {
      final normalizedKey = entry.key.trim().toLowerCase();
      if (normalizedKey.isEmpty || _blockedKeys.contains(normalizedKey)) {
        continue;
      }

      final safeKey = normalizedKey.length > 40
          ? normalizedKey.substring(0, 40)
          : normalizedKey;

      final value = entry.value;
      if (value is String) {
        if (_containsSensitivePii(value)) {
          continue;
        }
        sanitized[safeKey] = value.length > 100
            ? value.substring(0, 100)
            : value;
      } else if (value is int || value is double) {
        sanitized[safeKey] = value;
      } else if (value is bool) {
        sanitized[safeKey] = value ? 1 : 0;
      }
    }

    return sanitized.isEmpty ? null : sanitized;
  }

  static bool _containsSensitivePii(String value) {
    return _emailPattern.hasMatch(value) ||
        _nikPattern.hasMatch(value) ||
        _phonePattern.hasMatch(value);
  }

  /// Mencatat event non-sensitif ke Firebase Analytics.
  Future<void> logEvent(String name, {Map<String, Object>? parameters}) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) return;

    try {
      await _sink.logEvent(cleanName, sanitizeParameters(parameters));
    } catch (e) {
      debugPrint('Telemetry logEvent dilewati: $e');
    }
  }

  /// Mencatat error non-fatal atau fatal ke Firebase Crashlytics.
  Future<void> recordError(
    Object error,
    StackTrace stack, {
    String? reason,
    bool fatal = false,
  }) async {
    try {
      await _sink.recordError(error, stack, reason: reason, fatal: fatal);
    } catch (e) {
      debugPrint('Telemetry recordError dilewati: $e');
    }
  }

  /// Memicu crash uji resmi Crashlytics khusus pada build/perangkat uji.
  void triggerTestCrash() {
    try {
      _sink.triggerTestCrash();
    } catch (e) {
      debugPrint('Telemetry triggerTestCrash dilewati: $e');
    }
  }
}

final telemetryServiceProvider = Provider<TelemetryService>((ref) {
  return const TelemetryService();
});
