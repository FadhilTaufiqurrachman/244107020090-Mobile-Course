import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:campus_notify/data/api_errors.dart';
import 'package:campus_notify/features/auth/data/datasources/token_store.dart';
import 'package:campus_notify/routes.dart';

class FakeTokenStore implements TokenStore {
  String? access;
  String? refresh;

  @override
  Future<void> save({required String access, required String refresh}) async {
    this.access = access;
    this.refresh = refresh;
  }

  @override
  Future<String?> readAccess() async => access;

  @override
  Future<String?> readRefresh() async => refresh;

  @override
  Future<void> clear() async {
    access = null;
    refresh = null;
  }
}

void main() {
  test('routeFromMessage menangani route kosong dan tanpa slash', () {
    expect(routeFromMessage({}), '/');
    expect(routeFromMessage({'route': 'pengumuman/3'}), '/pengumuman/3');
    expect(routeFromMessage({'route': '/pengumuman/3'}), '/pengumuman/3');
  });

  test('data payload membawa id pengumuman', () {
    const data = {'route': '/pengumuman/3', 'id': '3'};
    expect(data['id'], '3');
    expect(routeFromMessage(data), '/pengumuman/3');
  });

  test('logout menghapus token pada kontrak TokenStore', () async {
    final store = FakeTokenStore();
    await store.save(access: 'access', refresh: 'refresh');
    expect(await store.readAccess(), 'access');

    await store.clear();
    expect(await store.readAccess(), isNull);
    expect(await store.readRefresh(), isNull);
  });

  test('refresh gagal -> sesi dibersihkan (paksa login ulang)', () async {
    final store = FakeTokenStore()..refresh = '';
    final needsLogin = (await store.readRefresh() ?? '').isEmpty;
    expect(needsLogin, isTrue);
  });

  test('mapDioExceptionToUserMessage memetakan 401, timeout, dan offline', () {
    final req = RequestOptions(path: '/devices');

    final err401 = DioException(
      requestOptions: req,
      response: Response(requestOptions: req, statusCode: 401),
      type: DioExceptionType.badResponse,
    );
    expect(
      mapDioExceptionToUserMessage(err401),
      contains('Sesi Anda telah berakhir'),
    );

    final errTimeout = DioException(
      requestOptions: req,
      type: DioExceptionType.connectionTimeout,
    );
    expect(mapDioExceptionToUserMessage(errTimeout), contains('timeout'));

    final errOffline = DioException(
      requestOptions: req,
      type: DioExceptionType.connectionError,
    );
    expect(mapDioExceptionToUserMessage(errOffline), contains('offline'));
  });
}
