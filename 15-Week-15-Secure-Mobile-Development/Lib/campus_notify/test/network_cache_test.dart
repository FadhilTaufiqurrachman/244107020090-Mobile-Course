import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:campus_notify/core/failures.dart';
import 'package:campus_notify/data/api_client.dart';
import 'package:campus_notify/data/network_cache.dart';
import 'package:campus_notify/features/announcements/data/repositories/announcement_repository_impl.dart';
import 'package:campus_notify/features/auth/data/datasources/token_store.dart';
import 'package:campus_notify/features/auth/domain/entities/auth_session.dart';
import 'package:campus_notify/features/auth/domain/repositories/auth_repository.dart';

class FakeTokenStore implements TokenStore {
  String? access;
  String? refresh;

  @override
  Future<void> clear() async {
    access = null;
    refresh = null;
  }

  @override
  Future<String?> readAccess() async => access;

  @override
  Future<String?> readRefresh() async => refresh;

  @override
  Future<void> save({required String access, required String refresh}) async {
    this.access = access;
    this.refresh = refresh;
  }
}

class FakeAuthRepo implements AuthRepository {
  @override
  Future<({AuthSession? session, Failure? failure})> login({
    required String email,
    required String password,
  }) async => (session: null, failure: null);

  @override
  Future<({String? refreshedToken, Failure? failure})> refresh(
    String refreshToken,
  ) async => (refreshedToken: null, failure: null);

  @override
  Future<void> revokeSession(String? refreshToken) async {}
}

void main() {
  group('Network Caching & Performance Tests', () {
    late InMemoryCacheStorage cacheStorage;

    setUp(() {
      cacheStorage = InMemoryCacheStorage();
    });

    test('InMemoryCacheStorage menyimpan, membaca, dan menghapus cache', () {
      cacheStorage.write('profile', {'name': 'Fadhil', 'nim': '244107020090'});
      expect(cacheStorage.hasValid('profile'), isTrue);

      final data = cacheStorage.read<Map<String, dynamic>>('profile');
      expect(data?['name'], 'Fadhil');
      expect(data?['nim'], '244107020090');

      cacheStorage.clear();
      expect(cacheStorage.read('profile'), isNull);
      expect(cacheStorage.hasValid('profile'), isFalse);
    });

    test(
      'CacheInterceptor melayani request dengan strategi Cache-First',
      () async {
        final dio = Dio();
        dio.interceptors.add(
          CacheInterceptor(
            storage: cacheStorage,
            policy: CachePolicy.cacheFirst,
          ),
        );

        // Isi cache terlebih dahulu
        const testUrl = 'https://api.test/profile';
        cacheStorage.write(testUrl, {'status': 'cached_data'});

        // Request GET ke URL tersebut akan langsung diselesaikan dari cache tanpa memukul server
        final response = await dio.get(testUrl);
        expect(response.statusCode, 200);
        expect(response.statusMessage, 'OK (From Cache)');
        expect(response.data['status'], 'cached_data');
      },
    );

    test(
      'CacheInterceptor melempar error pada Cache-Only jika cache kosong',
      () async {
        final dio = Dio();
        dio.interceptors.add(
          CacheInterceptor(
            storage: cacheStorage,
            policy: CachePolicy.cacheOnly,
          ),
        );

        expect(
          () async => await dio.get('https://api.test/missing'),
          throwsA(isA<DioException>()),
        );
      },
    );

    test(
      'buildApiClient terkonfigurasi dengan timeout dan header kompresi',
      () {
        final dio = buildApiClient(FakeTokenStore(), FakeAuthRepo());

        expect(dio.options.connectTimeout, const Duration(seconds: 10));
        expect(dio.options.receiveTimeout, const Duration(seconds: 15));
        expect(dio.options.headers['Accept-Encoding'], 'gzip, deflate, br');
        expect(
          dio.interceptors.any((element) => element is RetryInterceptor),
          isTrue,
        );
      },
    );

    test('AnnouncementRepositoryImpl menyimpan cache dan menyajikan data dari cache', () async {
      final repo = AnnouncementRepositoryImpl(cacheStorage: cacheStorage);

      // Fetch detail pengumuman
      final result = await repo.getAnnouncementById('101');
      expect(result.failure, isNull);
      expect(result.announcement, isNotNull);
      expect(result.announcement!.id, '101');

      // Pastikan tersimpan di cache
      expect(cacheStorage.hasValid('announcement_detail_101'), isTrue);

      // Fetch page 1
      final pageResult = await repo.fetchAnnouncementsPage(1, limit: 3);
      expect(pageResult.failure, isNull);
      expect(pageResult.announcements.length, 3);
      expect(cacheStorage.hasValid('announcements_page_1'), isTrue);
    });

    test('InMemoryCacheStorage menegakkan retensi TTL kedaluwarsa dan batas maxEntries', () async {
      final boundedCache = InMemoryCacheStorage(maxEntries: 2);
      boundedCache.write(
        'expired_key',
        'old',
        maxAge: const Duration(milliseconds: 1),
      );
      await Future<void>.delayed(const Duration(milliseconds: 15));

      expect(boundedCache.read<String>('expired_key'), isNull);
      expect(boundedCache.hasValid('expired_key'), isFalse);

      boundedCache.write('k1', 'v1');
      boundedCache.write('k2', 'v2');
      boundedCache.write('k3', 'v3');
      expect(boundedCache.length, 2);
      expect(boundedCache.read<String>('k1'), isNull);
      expect(boundedCache.read<String>('k3'), 'v3');
    });

    test('InMemoryCacheStorage menegakkan retensi TTL kedaluwarsa dan batas maxEntries', () async {
      final boundedCache = InMemoryCacheStorage(maxEntries: 2);
      boundedCache.write(
        'expired_key',
        'old',
        maxAge: const Duration(milliseconds: 1),
      );
      await Future<void>.delayed(const Duration(milliseconds: 15));

      expect(boundedCache.read<String>('expired_key'), isNull);
      expect(boundedCache.hasValid('expired_key'), isFalse);

      boundedCache.write('k1', 'v1');
      boundedCache.write('k2', 'v2');
      boundedCache.write('k3', 'v3');
      expect(boundedCache.length, 2);
      expect(boundedCache.read<String>('k1'), isNull);
      expect(boundedCache.read<String>('k3'), 'v3');
    });

    test('CacheInterceptor menolak caching untuk request ber-Authorization dan Cache-Control no-store', () async {
      final interceptor = CacheInterceptor(
        storage: cacheStorage,
        policy: CachePolicy.cacheFirst,
      );

      final authReq = RequestOptions(
        path: '/me/profile',
        headers: {'Authorization': 'Bearer secret-jwt-token'},
      );
      final authResp = Response(
        requestOptions: authReq,
        statusCode: 200,
        data: {'nim': '244107020090'},
      );
      interceptor.onResponse(authResp, ResponseInterceptorHandler());
      expect(cacheStorage.length, 0);

      final noStoreReq = RequestOptions(path: '/announcements/secret');
      final noStoreResp = Response(
        requestOptions: noStoreReq,
        statusCode: 200,
        headers: Headers.fromMap({
          'cache-control': ['no-store'],
        }),
        data: {'title': 'Rahasia'},
      );
      interceptor.onResponse(noStoreResp, ResponseInterceptorHandler());
      expect(cacheStorage.length, 0);
    });

    test('RetryInterceptor tidak mengulang method non-idempoten POST dan menyamarkan URL/token di log', () async {
      final dio = Dio();
      final logs = <String>[];
      final retry = RetryInterceptor(
        dio: dio,
        retries: 2,
        retryDelays: const [Duration(milliseconds: 1)],
        logPrint: logs.add,
      );

      final postErr = DioException(
        requestOptions: RequestOptions(method: 'POST', path: '/auth/login'),
        type: DioExceptionType.connectionTimeout,
        message: 'Timeout ke https://internal.kampus.local?token=abc Bearer secret-token',
      );
      final handler = _RecordingErrorHandler();
      await retry.onError(postErr, handler);

      expect(handler.forwardedNext, isTrue);
      expect(logs, isEmpty);

      final getErr = DioException(
        requestOptions: RequestOptions(method: 'GET', path: '/announcements'),
        type: DioExceptionType.connectionTimeout,
        message: 'Timeout ke https://internal.kampus.local?token=abc Bearer secret-token',
      );
      final getRetry = RetryInterceptor(
        dio: dio,
        retries: 1,
        retryDelays: const [Duration(milliseconds: 1)],
        logPrint: logs.add,
      );
      await getRetry.onError(getErr, _RecordingErrorHandler());
      expect(logs, hasLength(1));
      expect(logs.first, isNot(contains('internal.kampus.local')));
      expect(logs.first, isNot(contains('secret-token')));
      expect(logs.first, contains('[REDACTED_URL]'));
      expect(logs.first, contains('Bearer [REDACTED_TOKEN]'));
    });

    test('CacheInterceptor menolak caching untuk request ber-Authorization dan Cache-Control no-store', () async {
      final interceptor = CacheInterceptor(
        storage: cacheStorage,
        policy: CachePolicy.cacheFirst,
      );

      final authReq = RequestOptions(
        path: '/me/profile',
        headers: {'Authorization': 'Bearer secret-jwt-token'},
      );
      final authResp = Response(
        requestOptions: authReq,
        statusCode: 200,
        data: {'nim': '244107020090'},
      );
      interceptor.onResponse(authResp, ResponseInterceptorHandler());
      expect(cacheStorage.length, 0);

      final noStoreReq = RequestOptions(path: '/announcements/secret');
      final noStoreResp = Response(
        requestOptions: noStoreReq,
        statusCode: 200,
        headers: Headers.fromMap({
          'cache-control': ['no-store'],
        }),
        data: {'title': 'Rahasia'},
      );
      interceptor.onResponse(noStoreResp, ResponseInterceptorHandler());
      expect(cacheStorage.length, 0);
    });

    test('RetryInterceptor tidak mengulang method non-idempoten POST dan menyamarkan URL/token di log', () async {
      final dio = Dio();
      final logs = <String>[];
      final retry = RetryInterceptor(
        dio: dio,
        retries: 2,
        retryDelays: const [Duration(milliseconds: 1)],
        logPrint: logs.add,
      );

      final postErr = DioException(
        requestOptions: RequestOptions(method: 'POST', path: '/auth/login'),
        type: DioExceptionType.connectionTimeout,
        message: 'Timeout ke https://internal.kampus.local?token=abc Bearer secret-token',
      );
      final handler = _RecordingErrorHandler();
      await retry.onError(postErr, handler);

      expect(handler.forwardedNext, isTrue);
      expect(logs, isEmpty);

      final getErr = DioException(
        requestOptions: RequestOptions(method: 'GET', path: '/announcements'),
        type: DioExceptionType.connectionTimeout,
        message: 'Timeout ke https://internal.kampus.local?token=abc Bearer secret-token',
      );
      final getRetry = RetryInterceptor(
        dio: dio,
        retries: 1,
        retryDelays: const [Duration(milliseconds: 1)],
        logPrint: logs.add,
      );
      await getRetry.onError(getErr, _RecordingErrorHandler());
      expect(logs, hasLength(1));
      expect(logs.first, isNot(contains('internal.kampus.local')));
      expect(logs.first, isNot(contains('secret-token')));
      expect(logs.first, contains('[REDACTED_URL]'));
      expect(logs.first, contains('Bearer [REDACTED_TOKEN]'));
    });
  });
}

class _RecordingErrorHandler extends ErrorInterceptorHandler {
  bool forwardedNext = false;

  @override
  void next(DioException err) {
    forwardedNext = true;
  }
}
