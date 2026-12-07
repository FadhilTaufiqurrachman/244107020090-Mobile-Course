import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:campus_notify/core/failures.dart';
import 'package:campus_notify/core/telemetry_service.dart';
import 'package:campus_notify/features/auth/data/datasources/token_store.dart';
import 'package:campus_notify/features/auth/domain/entities/auth_session.dart';
import 'package:campus_notify/features/auth/domain/repositories/auth_repository.dart';
import 'package:campus_notify/features/auth/presentation/providers/auth_providers.dart';
import 'package:campus_notify/main.dart';
import 'package:campus_notify/task_page.dart';

class _FakeIntegrationTokenStore implements TokenStore {
  String? _access;
  String? _refresh;

  @override
  Future<void> save({required String access, required String refresh}) async {
    _access = access;
    _refresh = refresh;
  }

  @override
  Future<String?> readAccess() async => _access;

  @override
  Future<String?> readRefresh() async => _refresh;

  @override
  Future<void> clear() async {
    _access = null;
    _refresh = null;
  }
}

class _FakeIntegrationAuthRepo implements AuthRepository {
  @override
  Future<({AuthSession? session, Failure? failure})> login({
    required String email,
    required String password,
  }) async {
    return (
      session: AuthSession(
        access: 'e2e-access',
        refresh: 'e2e-refresh',
        email: email,
      ),
      failure: null,
    );
  }

  @override
  Future<({String? refreshedToken, Failure? failure})> refresh(
    String refreshToken,
  ) async => (refreshedToken: 'e2e-renewed', failure: null);

  @override
  Future<void> revokeSession(String? refreshToken) async {}
}

class _NoopTelemetrySink implements TelemetrySink {
  @override
  Future<void> logEvent(String name, Map<String, Object>? parameters) async {}

  @override
  Future<void> recordError(
    Object error,
    StackTrace stack, {
    String? reason,
    bool fatal = false,
  }) async {}

  @override
  void triggerTestCrash() {}
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('End-to-End Integration & Security Regression Tests', () {
    testWidgets(
      'pengguna dapat menambahkan tugas dan memverifikasi di daftar',
      (tester) async {
        await tester.pumpWidget(const MaterialApp(home: TaskPage()));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('task-title-field')),
          'Baca materi',
        );
        await tester.tap(find.byKey(const Key('save-task-button')));
        await tester.pumpAndSettle();

        expect(find.text('Baca materi'), findsOneWidget);
      },
    );

    testWidgets(
      'mencegah regresi: penolakan input kosong tidak menambahkan tugas baru',
      (tester) async {
        await tester.pumpWidget(const MaterialApp(home: TaskPage()));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('task-title-field')),
          '   ',
        );
        await tester.tap(find.byKey(const Key('save-task-button')));
        await tester.pumpAndSettle();

        expect(find.text('Judul tugas tidak boleh kosong'), findsOneWidget);
        expect(find.text('Belum ada tugas tersimpan'), findsOneWidget);
      },
    );

    testWidgets(
      'alur E2E keamanan: login -> HomePage -> logout menghapus token',
      (tester) async {
        final tokenStore = _FakeIntegrationTokenStore();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              tokenStoreProvider.overrideWithValue(tokenStore),
              authRepositoryProvider.overrideWithValue(
                _FakeIntegrationAuthRepo(),
              ),
              telemetryServiceProvider.overrideWithValue(
                TelemetryService(sink: _NoopTelemetrySink()),
              ),
            ],
            child: Consumer(
              builder: (context, ref, _) =>
                  MaterialApp.router(routerConfig: ref.watch(goRouterProvider)),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('LOGIN'), findsOneWidget);

        final fields = find.byType(TextField);
        await tester.enterText(fields.at(0), 'e2e@kampus.ac.id');
        await tester.enterText(fields.at(1), 'rahasia123');
        await tester.tap(find.text('LOGIN'));
        await tester.pumpAndSettle();

        expect(find.text('Beranda Kampus'), findsOneWidget);
        expect(await tokenStore.readAccess(), 'e2e-access');

        await tester.tap(find.byIcon(Icons.logout));
        await tester.pumpAndSettle();

        expect(await tokenStore.readAccess(), isNull);
        expect(find.text('LOGIN'), findsOneWidget);
      },
    );
  });
}
