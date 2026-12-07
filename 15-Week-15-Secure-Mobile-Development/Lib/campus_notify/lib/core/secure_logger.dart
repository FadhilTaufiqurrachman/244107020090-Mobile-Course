import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';

import 'telemetry_service.dart';

/// Mencatat log debug hanya pada mode pengembangan (`kDebugMode`)
/// dengan menyamarkan token, email, NIK, nomor telepon, dan URL privat.
void logDebugEvent(String event) {
  if (kDebugMode) {
    developer.log(TelemetryService.sanitizeLogForAi(event), name: 'app.debug');
  }
}
