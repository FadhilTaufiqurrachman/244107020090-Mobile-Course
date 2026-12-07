import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:campus_notify/core/telemetry_service.dart';
import 'package:campus_notify/features/announcements/presentation/pages/home_page.dart';

class RecordedAnalyticsEvent {
  final String name;
  final Map<String, Object>? parameters;

  const RecordedAnalyticsEvent(this.name, this.parameters);
}

class RecordedTelemetryError {
  final Object error;
  final String? reason;
  final bool fatal;

  const RecordedTelemetryError(this.error, this.reason, this.fatal);
}

class FakeTelemetrySink implements TelemetrySink {
  final List<RecordedAnalyticsEvent> events = [];
  final List<RecordedTelemetryError> errors = [];
  int fatalCrashCalls = 0;

  @override
  Future<void> logEvent(String name, Map<String, Object>? parameters) async {
    events.add(RecordedAnalyticsEvent(name, parameters));
  }

  @override
  Future<void> recordError(
    Object error,
    StackTrace stack, {
    String? reason,
    bool fatal = false,
  }) async {
    errors.add(RecordedTelemetryError(error, reason, fatal));
  }

  @override
  void triggerTestCrash() {
    fatalCrashCalls++;
  }
}

void main() {
  group('TelemetryService Unit Tests', () {
    test('mencatat event non-sensitif beta_feedback_sent', () async {
      final sink = FakeTelemetrySink();
      final telemetry = TelemetryService(sink: sink);

      await telemetry.logEvent(
        'beta_feedback_sent',
        parameters: {'screen_name': 'home', 'build_number': 3},
      );

      expect(sink.events, hasLength(1));
      expect(sink.events.first.name, 'beta_feedback_sent');
      expect(sink.events.first.parameters, {
        'screen_name': 'home',
        'build_number': 3,
      });
    });

    test('menyaring key sensitif dan nilai PII sebelum dikirim', () async {
      final sink = FakeTelemetrySink();
      final telemetry = TelemetryService(sink: sink);

      await telemetry.logEvent(
        'beta_feedback_sent',
        parameters: {
          'screen_name': 'home',
          'email': 'mahasiswa@kampus.ac.id',
          'token': 'secret-token-123',
          'custom_note': 'Hubungi +6281234567890',
          'custom_nik': '3578012345678901',
          'is_beta': true,
        },
      );

      expect(sink.events, hasLength(1));
      expect(sink.events.first.parameters, {
        'screen_name': 'home',
        'is_beta': 1,
      });
    });

    test('meneruskan error non-fatal ke sink Crashlytics', () async {
      final sink = FakeTelemetrySink();
      final telemetry = TelemetryService(sink: sink);

      await telemetry.recordError(
        StateError('Simulasi gagal sinkronisasi'),
        StackTrace.current,
        reason: 'Unit test telemetry',
        fatal: false,
      );

      expect(sink.errors, hasLength(1));
      expect(sink.errors.first.reason, 'Unit test telemetry');
      expect(sink.errors.first.fatal, isFalse);
    });

    test('sanitizeLogForAi menghapus token, email, NIK, telepon, dan URL privat', () {
      const rawLog =
          'POST https://internal.kampus.local/v1/auth?key=AIzaSecret123 '
          'Authorization: Bearer eyJhbGciOiJIUzI1NiJ9.abc '
          'user=mahasiswa@kampus.ac.id nik=3578012345678901 phone=+6281234567890';

      final cleaned = TelemetryService.sanitizeLogForAi(rawLog);

      expect(cleaned, isNot(contains('internal.kampus.local')));
      expect(cleaned, isNot(contains('AIzaSecret123')));
      expect(cleaned, isNot(contains('eyJhbGciOiJIUzI1NiJ9')));
      expect(cleaned, isNot(contains('mahasiswa@kampus.ac.id')));
      expect(cleaned, isNot(contains('3578012345678901')));
      expect(cleaned, isNot(contains('+6281234567890')));
      expect(cleaned, contains('[REDACTED_URL]'));
      expect(cleaned, contains('Bearer [REDACTED_TOKEN]'));
      expect(cleaned, contains('[REDACTED_EMAIL]'));
      expect(cleaned, contains('[REDACTED_NIK]'));
      expect(cleaned, contains('[REDACTED_PHONE]'));
    });
  });

  group('HomePage Telemetry Widget Tests', () {
    testWidgets(
      'menekan Kirim Feedback Beta mencatat event beta_feedback_sent',
      (tester) async {
        final sink = FakeTelemetrySink();
        final telemetry = TelemetryService(sink: sink);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [telemetryServiceProvider.overrideWithValue(telemetry)],
            child: const MaterialApp(home: HomePage()),
          ),
        );

        await tester.tap(find.text('Kirim Feedback Beta'));
        await tester.pump();

        expect(sink.events, hasLength(1));
        expect(sink.events.first.name, 'beta_feedback_sent');
        expect(sink.events.first.parameters, {'screen_name': 'home'});
        expect(
          find.text('Sinyal feedback beta (non-sensitif) dicatat ke Analytics'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'menekan Uji Error Non-Fatal mengirim error non-fatal tanpa crash',
      (tester) async {
        final sink = FakeTelemetrySink();
        final telemetry = TelemetryService(sink: sink);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [telemetryServiceProvider.overrideWithValue(telemetry)],
            child: const MaterialApp(home: HomePage()),
          ),
        );

        final nonFatalBtn = find.text('Uji Error Non-Fatal');
        await tester.ensureVisible(nonFatalBtn);
        await tester.tap(nonFatalBtn);
        await tester.pump();

        expect(sink.errors, hasLength(1));
        expect(sink.errors.first.fatal, isFalse);
        expect(
          sink.errors.first.reason,
          'Verifikasi telemetry non-fatal Bagian 6',
        );
        expect(
          find.text('Error non-fatal dikirim ke Crashlytics'),
          findsOneWidget,
        );
      },
    );

    testWidgets('menekan Uji Crash Fatal meminta konfirmasi sebelum crash', (
      tester,
    ) async {
      final sink = FakeTelemetrySink();
      final telemetry = TelemetryService(sink: sink);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [telemetryServiceProvider.overrideWithValue(telemetry)],
          child: const MaterialApp(home: HomePage()),
        ),
      );

      final crashBtn = find.text('Uji Crash Fatal');
      await tester.ensureVisible(crashBtn);
      await tester.tap(crashBtn);
      await tester.pumpAndSettle();

      expect(find.text('Konfirmasi Uji Crash Fatal'), findsOneWidget);
      expect(sink.fatalCrashCalls, 0);

      await tester.tap(find.text('Jalankan Crash Uji'));
      await tester.pumpAndSettle();

      expect(sink.fatalCrashCalls, 1);
    });
  });
}
