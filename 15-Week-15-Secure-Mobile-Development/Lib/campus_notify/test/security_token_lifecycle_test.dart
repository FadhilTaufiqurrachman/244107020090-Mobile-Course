import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:campus_notify/core/failures.dart';
import 'package:campus_notify/data/api_client.dart';
import 'package:campus_notify/features/auth/data/datasources/token_store.dart';
import 'package:campus_notify/features/auth/domain/entities/auth_session.dart';
import 'package:campus_notify/features/auth/domain/repositories/auth_repository.dart';
import 'package:campus_notify/features/auth/presentation/providers/auth_providers.dart';

class InMemorySecureStorage extends Fake implements FlutterSecureStorage {
  final Map<String, String> values = {};

  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (value == null) {
      values.remove(key);
    } else {
      values[key] = value;
    }
  }

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    return values[key];
  }

  @override
  Future<void> delete({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    values.remove(key);
  }
}

class StubHttpAdapter implements HttpClientAdapter {
  StubHttpAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

class ConfigurableAuthRepository implements AuthRepository {
  ConfigurableAuthRepository({this.failRefresh = false});

  final bool failRefresh;
  int refreshCalls = 0;
  int revokeCalls = 0;
  String? lastRevokedRefresh;

  @override
  Future<({AuthSession? session, Failure? failure})> login({
    required String email,
    required String password,
  }) async {
    return (
      session: AuthSession(
        access: 'access-initial',
        refresh: 'refresh-initial',
        email: email,
      ),
      failure: null,
    );
  }

  @override
  Future<({String? refreshedToken, Failure? failure})> refresh(
    String refreshToken,
  ) async {
    refreshCalls++;
    if (failRefresh) {
      return (
        refreshedToken: null,
        failure: const AuthFailure('Refresh token dicabut server'),
      );
    }
    return (refreshedToken: 'access-renewed', failure: null);
  }

  @override
  Future<void> revokeSession(String? refreshToken) async {
    revokeCalls++;
    lastRevokedRefresh = refreshToken;
  }
}

void main() {
  group('TokenStore Secure Storage Isolation Tests', () {
    test('save dan clear hanya menghapus token sesi serta mempertahankan ai_api_key', () async {
      final storage = InMemorySecureStorage();
      await storage.write(key: 'ai_api_key', value: 'gemini-secret-key');

      final tokenStore = TokenStore(storage: storage);
      await tokenStore.save(access: 'acc-1', refresh: 'ref-1');

      expect(await tokenStore.readAccess(), 'acc-1');
      expect(await tokenStore.readRefresh(), 'ref-1');

      await tokenStore.clear();

      expect(await tokenStore.readAccess(), isNull);
      expect(await tokenStore.readRefresh(), isNull);
      expect(await storage.read(key: 'ai_api_key'), 'gemini-secret-key');
    });
  });

  group('ApiClient Token Lifecycle & 401 Negative Tests', () {
    test('401 token kedaluwarsa memicu refresh, menyimpan token baru, dan mengulang request', () async {
      final storage = InMemorySecureStorage();
      final store = TokenStore(storage: storage);
      await store.save(access: 'expired-token', refresh: 'valid-refresh');
      final auth = ConfigurableAuthRepository(failRefresh: false);

      var sessionExpiredCalled = false;
      final dio = buildApiClient(
        store,
        auth,
        enableRetry: false,
        onSessionExpired: () async => sessionExpiredCalled = true,
      );

      var requestAttempts = 0;
      dio.httpClientAdapter = StubHttpAdapter((options) async {
        requestAttempts++;
        if (options.headers['Authorization'] == 'Bearer access-renewed') {
          return ResponseBody.fromString(
            '{"ok":true}',
            200,
            headers: {
              Headers.contentTypeHeader: ['application/json'],
            },
          );
        }
        return ResponseBody.fromString('Unauthorized', 401);
      });

      final response = await dio.get('/announcements');

      expect(response.statusCode, 200);
      expect(requestAttempts, 2);
      expect(auth.refreshCalls, 1);
      expect(await store.readAccess(), 'access-renewed');
      expect(sessionExpiredCalled, isFalse);
    });

    test('refresh gagal saat 401 menghapus token lokal dan memanggil onSessionExpired', () async {
      final storage = InMemorySecureStorage();
      final store = TokenStore(storage: storage);
      await store.save(access: 'expired-token', refresh: 'revoked-refresh');
      final auth = ConfigurableAuthRepository(failRefresh: true);

      var sessionExpiredCalled = false;
      final dio = buildApiClient(
        store,
        auth,
        enableRetry: false,
        onSessionExpired: () async => sessionExpiredCalled = true,
      );

      dio.httpClientAdapter = StubHttpAdapter((options) async {
        return ResponseBody.fromString('Unauthorized', 401);
      });

      await expectLater(
        dio.get('/announcements'),
        throwsA(isA<DioException>()),
      );

      expect(auth.refreshCalls, 1);
      expect(await store.readAccess(), isNull);
      expect(await store.readRefresh(), isNull);
      expect(sessionExpiredCalled, isTrue);
    });

    test('guard retried mencegah loop 401 tak berujung jika server tetap menolak token baru', () async {
      final storage = InMemorySecureStorage();
      final store = TokenStore(storage: storage);
      await store.save(access: 'expired-token', refresh: 'valid-refresh');
      final auth = ConfigurableAuthRepository(failRefresh: false);

      var sessionExpiredCalled = false;
      final dio = buildApiClient(
        store,
        auth,
        enableRetry: false,
        onSessionExpired: () async => sessionExpiredCalled = true,
      );

      var requestAttempts = 0;
      dio.httpClientAdapter = StubHttpAdapter((options) async {
        requestAttempts++;
        return ResponseBody.fromString('Always Unauthorized', 401);
      });

      await expectLater(
        dio.get('/announcements'),
        throwsA(isA<DioException>()),
      );

      expect(requestAttempts, 2);
      expect(auth.refreshCalls, 1);
      expect(await store.readAccess(), isNull);
      expect(sessionExpiredCalled, isTrue);
    });

    test(
      'logout mencabut sesi melalui repository dan membersihkan token lokal',
      () async {
        final storage = InMemorySecureStorage();
        final store = TokenStore(storage: storage);
        await store.save(access: 'acc-live', refresh: 'ref-live');
        final auth = ConfigurableAuthRepository();

        final container = ProviderContainer(
          overrides: [
            tokenStoreProvider.overrideWithValue(store),
            authRepositoryProvider.overrideWithValue(auth),
          ],
        );
        addTearDown(container.dispose);

        final initialAuth = await container.read(authStateProvider.future);
        expect(initialAuth, isTrue);

        await container.read(authStateProvider.notifier).logout();

        expect(auth.revokeCalls, 1);
        expect(auth.lastRevokedRefresh, 'ref-live');
        expect(await store.readAccess(), isNull);
        expect(container.read(authStateProvider).value, isFalse);
      },
    );

    test('403 Forbidden (akses ditolak) langsung menolak tanpa memicu token refresh', () async {
      final storage = InMemorySecureStorage();
      final store = TokenStore(storage: storage);
      await store.save(access: 'acc-student', refresh: 'ref-student');
      final auth = ConfigurableAuthRepository();

      var sessionExpiredCalled = false;
      final dio = buildApiClient(
        store,
        auth,
        enableRetry: false,
        onSessionExpired: () async => sessionExpiredCalled = true,
      );

      dio.httpClientAdapter = StubHttpAdapter((options) async {
        return ResponseBody.fromString('Forbidden', 403);
      });

      await expectLater(
        dio.get('/admin/audit-logs'),
        throwsA(
          predicate((e) => e is DioException && e.response?.statusCode == 403),
        ),
      );

      expect(auth.refreshCalls, 0);
      expect(sessionExpiredCalled, isFalse);
      expect(await store.readAccess(), 'acc-student');
    });

    test('403 Forbidden (akses ditolak) langsung menolak tanpa memicu token refresh', () async {
      final storage = InMemorySecureStorage();
      final store = TokenStore(storage: storage);
      await store.save(access: 'acc-student', refresh: 'ref-student');
      final auth = ConfigurableAuthRepository();

      var sessionExpiredCalled = false;
      final dio = buildApiClient(
        store,
        auth,
        enableRetry: false,
        onSessionExpired: () async => sessionExpiredCalled = true,
      );

      dio.httpClientAdapter = StubHttpAdapter((options) async {
        return ResponseBody.fromString('Forbidden', 403);
      });

      await expectLater(
        dio.get('/admin/audit-logs'),
        throwsA(
          predicate((e) => e is DioException && e.response?.statusCode == 403),
        ),
      );

      expect(auth.refreshCalls, 0);
      expect(sessionExpiredCalled, isFalse);
      expect(await store.readAccess(), 'acc-student');
    });
  });
}
