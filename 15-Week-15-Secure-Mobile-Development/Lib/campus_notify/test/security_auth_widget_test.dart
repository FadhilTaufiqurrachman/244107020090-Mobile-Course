import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:campus_notify/core/failures.dart';
import 'package:campus_notify/core/telemetry_service.dart';
import 'package:campus_notify/features/auth/domain/entities/auth_session.dart';
import 'package:campus_notify/features/auth/domain/repositories/auth_repository.dart';
import 'package:campus_notify/features/auth/presentation/providers/auth_providers.dart';
import 'package:campus_notify/main.dart';

import 'telemetry_service_test.dart';
import 'widget_test.dart';

class _TestAuthRepository implements AuthRepository {
  @override
  Future<({AuthSession? session, Failure? failure})> login({
    required String email,
    required String password,
  }) async {
    if (!email.contains('@') || password.length < 6) {
      return (
        session: null,
        failure: const AuthFailure(
          'Email tidak valid atau kata sandi kurang dari 6 karakter',
        ),
      );
    }
    return (
      session: AuthSession(
        access: 'test-access-token',
        refresh: 'test-refresh-token',
        email: email,
      ),
      failure: null,
    );
  }

  @override
  Future<({String? refreshedToken, Failure? failure})> refresh(
    String refreshToken,
  ) async {
    return (refreshedToken: 'renewed-token', failure: null);
  }

  @override
  Future<void> revokeSession(String? refreshToken) async {}
}

Widget _buildAuthTestApp({
  required FakeTokenStore store,
  required TelemetryService telemetry,
}) {
  return ProviderScope(
    overrides: [
      tokenStoreProvider.overrideWithValue(store),
      authRepositoryProvider.overrideWithValue(_TestAuthRepository()),
      telemetryServiceProvider.overrideWithValue(telemetry),
    ],
    child: Consumer(
      builder: (context, ref, _) {
        final router = ref.watch(goRouterProvider);
        return MaterialApp.router(routerConfig: router);
      },
    ),
  );
}

void main() {
  group('Security Auth Guard & Session Widget Tests', () {
    testWidgets(
      'menolak akses rute utama saat belum login dan mengarahkan ke LoginPage',
      (tester) async {
        final store = FakeTokenStore();
        final telemetry = TelemetryService(sink: FakeTelemetrySink());

        await tester.pumpWidget(
          _buildAuthTestApp(store: store, telemetry: telemetry),
        );
        await tester.pumpAndSettle();

        expect(find.text('Campus Notify'), findsOneWidget);
        expect(find.text('LOGIN'), findsOneWidget);
        expect(find.text('Beranda Kampus'), findsNothing);
      },
    );

    testWidgets(
      'menolak kredensial tidak valid di LoginPage dan menampilkan pesan aman',
      (tester) async {
        final store = FakeTokenStore();
        final telemetry = TelemetryService(sink: FakeTelemetrySink());

        await tester.pumpWidget(
          _buildAuthTestApp(store: store, telemetry: telemetry),
        );
        await tester.pumpAndSettle();

        final fields = find.byType(TextField);
        await tester.enterText(fields.at(0), 'bukan-email');
        await tester.enterText(fields.at(1), '123');
        await tester.tap(find.text('LOGIN'));
        await tester.pumpAndSettle();

        expect(
          find.text('Email tidak valid atau kata sandi kurang dari 6 karakter'),
          findsOneWidget,
        );
        expect(await store.readAccess(), isNull);
        expect(find.text('Beranda Kampus'), findsNothing);
      },
    );

    testWidgets(
      'login sukses masuk HomePage dan logout menghapus token serta kembali ke LoginPage',
      (tester) async {
        final store = FakeTokenStore();
        final telemetry = TelemetryService(sink: FakeTelemetrySink());

        await tester.pumpWidget(
          _buildAuthTestApp(store: store, telemetry: telemetry),
        );
        await tester.pumpAndSettle();

        final fields = find.byType(TextField);
        await tester.enterText(fields.at(0), 'uji@kampus.ac.id');
        await tester.enterText(fields.at(1), 'rahasia123');
        await tester.tap(find.text('LOGIN'));
        await tester.pumpAndSettle();

        expect(find.text('Beranda Kampus'), findsOneWidget);
        expect(await store.readAccess(), 'test-access-token');

        await tester.tap(find.byIcon(Icons.logout));
        await tester.pumpAndSettle();

        expect(await store.readAccess(), isNull);
        expect(find.text('LOGIN'), findsOneWidget);
      },
    );

    testWidgets(
      'sesi kedaluwarsa (handleSessionExpired) otomatis mengeluarkan pengguna ke LoginPage',
      (tester) async {
        final store = FakeTokenStore()
          ..access = 'active-access'
          ..refresh = 'active-refresh';
        final telemetry = TelemetryService(sink: FakeTelemetrySink());

        await tester.pumpWidget(
          _buildAuthTestApp(store: store, telemetry: telemetry),
        );
        await tester.pumpAndSettle();

        expect(find.text('Beranda Kampus'), findsOneWidget);

        final container = ProviderScope.containerOf(
          tester.element(find.text('Beranda Kampus')),
        );
        await store.clear();
        container.read(authStateProvider.notifier).handleSessionExpired();
        await tester.pumpAndSettle();

        expect(find.text('LOGIN'), findsOneWidget);
        expect(find.text('Beranda Kampus'), findsNothing);
      },
    );
  });
}
