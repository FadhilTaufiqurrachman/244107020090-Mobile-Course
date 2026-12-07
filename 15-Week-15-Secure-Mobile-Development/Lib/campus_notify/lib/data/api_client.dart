import 'dart:io';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter/services.dart';

import '../core/app_config.dart';
import '../features/auth/data/datasources/token_store.dart';
import '../features/auth/domain/repositories/auth_repository.dart';
import 'network_cache.dart';

/// Membangun adapter HTTP Dio yang menerapkan certificate pinning ketat.
///
/// Hanya menerima sertifikat CA/daun yang dimuat ke [SecurityContext] dengan
/// `withTrustedRoots: false`, serta menolak sertifikat tidak dikenal pada
/// `badCertificateCallback` (`=> false`). Mendukung [backupCaBytes] untuk rotasi.
IOHttpClientAdapter buildPinnedHttpClientAdapter(
  List<int> pinnedCaBytes, {
  List<int>? backupCaBytes,
}) {
  if (pinnedCaBytes.isEmpty) {
    throw ArgumentError.value(
      pinnedCaBytes,
      'pinnedCaBytes',
      'Bytes sertifikat pin utama tidak boleh kosong',
    );
  }

  final combinedCertBytes = <int>[
    ...pinnedCaBytes,
    if (backupCaBytes != null && backupCaBytes.isNotEmpty) ...[
      10,
      ...backupCaBytes,
    ],
  ];

  final context = SecurityContext(withTrustedRoots: false)
    ..setTrustedCertificatesBytes(combinedCertBytes);

  return IOHttpClientAdapter(
    createHttpClient: () {
      final client = HttpClient(context: context);
      // Tolak sertifikat tidak valid/tidak cocok; jangan pernah mengembalikan true.
      client.badCertificateCallback = (_, _, _) => false;
      return client;
    },
  );
}

/// Membangun instance Dio dengan certificate pinning aktif.
Dio buildPinnedDio(
  List<int> pinnedCaBytes, {
  List<int>? backupCaBytes,
  String? baseUrl,
}) {
  final effectiveBaseUrl = baseUrl ?? AppConfig.apiBaseUrl;
  if (!AppConfig.isValidHttpsBaseUrl(effectiveBaseUrl)) {
    throw ArgumentError.value(
      effectiveBaseUrl,
      'baseUrl',
      'Endpoint API wajib menggunakan skema HTTPS yang valid',
    );
  }

  return Dio(
      BaseOptions(
        baseUrl: effectiveBaseUrl,
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 15),
        headers: const {
          'Accept-Encoding': 'gzip, deflate, br',
          'Accept': 'application/json',
        },
      ),
    )
    ..httpClientAdapter = buildPinnedHttpClientAdapter(
      pinnedCaBytes,
      backupCaBytes: backupCaBytes,
    );
}

/// Memuat sertifikat utama dan sertifikat cadangan (rotasi) dari aset aplikasi.
Future<Dio> buildPinnedDioFromAssets({
  String primaryAssetPath = 'assets/certs/api_ca.pem',
  String? backupAssetPath = 'assets/certs/api_ca_backup.pem',
  String? baseUrl,
}) async {
  final primaryBytes = (await rootBundle.load(primaryAssetPath)).buffer
      .asUint8List();
  final backupBytes = backupAssetPath != null
      ? (await rootBundle.load(backupAssetPath)).buffer.asUint8List()
      : null;

  return buildPinnedDio(
    primaryBytes,
    backupCaBytes: backupBytes,
    baseUrl: baseUrl,
  );
}

Dio buildApiClient(
  TokenStore store,
  AuthRepository auth, {
  bool enableRetry = true,
  String? baseUrl,
  List<int>? pinnedCaBytes,
  List<int>? backupCaBytes,
  Future<void> Function()? onSessionExpired,
}) {
  final effectiveBaseUrl = baseUrl ?? AppConfig.apiBaseUrl;
  if (!AppConfig.isValidHttpsBaseUrl(effectiveBaseUrl)) {
    throw ArgumentError.value(
      effectiveBaseUrl,
      'baseUrl',
      'Endpoint API wajib menggunakan skema HTTPS yang valid',
    );
  }

  final dio = Dio(
    BaseOptions(
      baseUrl: effectiveBaseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 15),
      headers: {
        'Accept-Encoding': 'gzip, deflate, br',
        'Accept': 'application/json',
      },
    ),
  );

  if (pinnedCaBytes != null) {
    dio.httpClientAdapter = buildPinnedHttpClientAdapter(
      pinnedCaBytes,
      backupCaBytes: backupCaBytes,
    );
  }

  // Retry interceptor untuk mengatasi kegagalan transient network
  if (enableRetry) {
    dio.interceptors.add(
      RetryInterceptor(
        dio: dio,
        retries: 3,
        retryDelays: const [
          Duration(seconds: 1),
          Duration(seconds: 2),
          Duration(seconds: 5),
        ],
      ),
    );
  }

  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) async {
        // Setiap request ke server, sisipkan token jika ada
        final access = await store.readAccess();
        if (access != null && access.isNotEmpty) {
          options.headers['Authorization'] = 'Bearer $access';
        }
        handler.next(options);
      },
      onError: (e, handler) async {
        final alreadyRetried = e.requestOptions.extra['retried'] == true;

        // Jika error 401 (token mati/expired)
        if (e.response?.statusCode == 401) {
          if (alreadyRetried) {
            await store.clear();
            await onSessionExpired?.call();
            return handler.next(e);
          }

          final refresh = await store.readRefresh();

          // Kalau refresh token tidak ada/kosong, bersihkan sesi dan paksa login ulang
          if (refresh == null || refresh.isEmpty) {
            await store.clear();
            await onSessionExpired?.call();
            return handler.next(e);
          }

          try {
            // Minta akses baru menggunakan refresh token melalui repository domain
            final renewedResult = await auth.refresh(refresh);
            if (renewedResult.refreshedToken == null ||
                renewedResult.refreshedToken!.isEmpty) {
              throw Exception(
                renewedResult.failure?.message ?? 'Refresh gagal',
              );
            }

            final renewed = renewedResult.refreshedToken!;

            // Simpan token yang baru
            await store.save(access: renewed, refresh: refresh);

            // Tandai request sudah di-retry agar tidak terjebak loop 401 tanpa batas
            e.requestOptions.extra['retried'] = true;
            e.requestOptions.headers['Authorization'] = 'Bearer $renewed';

            // Ulangi request (fetch ulang) dengan token baru
            final retry = await dio.fetch(e.requestOptions);

            // Berhasil!
            return handler.resolve(retry);
          } catch (_) {
            // Jika refresh token juga gagal, hapus token sesi dan beri tahu auth state
            await store.clear();
            await onSessionExpired?.call();
          }
        }
        handler.next(e);
      },
    ),
  );

  return dio;
}
