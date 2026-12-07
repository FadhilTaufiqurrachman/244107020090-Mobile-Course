import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:campus_notify/data/api_client.dart';

class _PassthroughHttpOverrides extends HttpOverrides {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Certificate Pinning Configuration & Asset Tests', () {
    test(
      'buildPinnedDioFromAssets memuat sertifikat utama dan cadangan dari aset',
      () async {
        final dio = await buildPinnedDioFromAssets();
        expect(dio.options.baseUrl, startsWith('https://'));
      },
    );

    test(
      'buildPinnedDio menolak bytes kosong, PEM korup, dan endpoint HTTP',
      () {
        expect(() => buildPinnedDio(const []), throwsArgumentError);
        expect(
          () => buildPinnedDio([1, 2, 3, 4]),
          throwsA(isA<TlsException>()),
        );
        expect(
          () => buildPinnedDio(
            'invalid'.codeUnits,
            baseUrl: 'http://insecure.example.ac.id',
          ),
          throwsArgumentError,
        );
      },
    );
  });

  group('Real TLS Handshake & Rejection Tests (Local Ephemeral Server)', () {
    late Directory tempDir;
    late List<int> trustedCertBytes;
    late List<int> backupCertBytes;
    late SecurityContext trustedServerContext;
    late SecurityContext rogueServerContext;

    setUpAll(() {
      tempDir = Directory.systemTemp.createTempSync('campus_notify_tls_test_');
      trustedCertBytes = _generateSelfSignedCert(
        tempDir,
        name: 'trusted',
        commonName: '127.0.0.1',
      );
      backupCertBytes = _generateSelfSignedCert(
        tempDir,
        name: 'backup',
        commonName: '127.0.0.1',
      );
      _generateSelfSignedCert(tempDir, name: 'rogue', commonName: '127.0.0.1');

      trustedServerContext = SecurityContext()
        ..useCertificateChain('${tempDir.path}/trusted.pem')
        ..usePrivateKey('${tempDir.path}/trusted.key');

      rogueServerContext = SecurityContext()
        ..useCertificateChain('${tempDir.path}/rogue.pem')
        ..usePrivateKey('${tempDir.path}/rogue.key');
    });

    tearDownAll(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    test(
      'menerima koneksi HTTPS ketika sertifikat server cocok dengan pin utama',
      () async {
        await HttpOverrides.runWithHttpOverrides(() async {
          final server = await HttpServer.bindSecure(
            InternetAddress.loopbackIPv4,
            0,
            trustedServerContext,
          );
          addTearDown(() => server.close(force: true));
          server.listen((req) {
            req.response
              ..statusCode = 200
              ..write('ok')
              ..close();
          });

          final dio = buildPinnedDio(
            trustedCertBytes,
            backupCaBytes: backupCertBytes,
            baseUrl: 'https://127.0.0.1:${server.port}',
          );

          final response = await dio.get('/ping');
          expect(response.statusCode, 200);
          expect(response.data, 'ok');
        }, _PassthroughHttpOverrides());
      },
    );

    test('menerima koneksi HTTPS ketika server berotasi ke pin cadangan (backup pin)', () async {
      await HttpOverrides.runWithHttpOverrides(() async {
        final backupContext = SecurityContext()
          ..useCertificateChain('${tempDir.path}/backup.pem')
          ..usePrivateKey('${tempDir.path}/backup.key');

        final server = await HttpServer.bindSecure(
          InternetAddress.loopbackIPv4,
          0,
          backupContext,
        );
        addTearDown(() => server.close(force: true));
        server.listen((req) {
          req.response
            ..statusCode = 200
            ..write('ok-backup')
            ..close();
        });

        final dio = buildPinnedDio(
          trustedCertBytes,
          backupCaBytes: backupCertBytes,
          baseUrl: 'https://127.0.0.1:${server.port}',
        );

        final response = await dio.get('/ping');
        expect(response.statusCode, 200);
        expect(response.data, 'ok-backup');
      }, _PassthroughHttpOverrides());
    });

    test('menolak keras koneksi HTTPS ketika server memakai sertifikat tidak dikenal (MitM)', () async {
      await HttpOverrides.runWithHttpOverrides(() async {
        final server = await HttpServer.bindSecure(
          InternetAddress.loopbackIPv4,
          0,
          rogueServerContext,
        );
        addTearDown(() => server.close(force: true));
        server.listen((req) {
          req.response
            ..statusCode = 200
            ..write('should-never-reach')
            ..close();
        });

        final dio = buildPinnedDio(
          trustedCertBytes,
          backupCaBytes: backupCertBytes,
          baseUrl: 'https://127.0.0.1:${server.port}',
        );

        await expectLater(
          dio.get('/ping'),
          throwsA(
            predicate(
              (e) => e is DioException && e.error is HandshakeException,
            ),
          ),
        );
      }, _PassthroughHttpOverrides());
    });
  });
}

List<int> _generateSelfSignedCert(
  Directory dir, {
  required String name,
  required String commonName,
}) {
  final cnfPath = '${dir.path}/$name.cnf';
  final keyPath = '${dir.path}/$name.key';
  final pemPath = '${dir.path}/$name.pem';

  File(cnfPath).writeAsStringSync('''
[req]
distinguished_name = req_distinguished_name
x509_extensions = v3_ext
prompt = no

[req_distinguished_name]
CN = $commonName
O = CampusNotify-$name

[v3_ext]
basicConstraints = critical,CA:TRUE
subjectAltName = @alt_names

[alt_names]
IP.1 = 127.0.0.1
DNS.1 = localhost
''');

  final result = Process.runSync('openssl', [
    'req',
    '-x509',
    '-newkey',
    'rsa:2048',
    '-nodes',
    '-keyout',
    keyPath,
    '-out',
    pemPath,
    '-days',
    '1',
    '-config',
    cnfPath,
  ]);
  if (result.exitCode != 0) {
    throw StateError('OpenSSL gagal membuat sertifikat uji: ${result.stderr}');
  }

  return File(pemPath).readAsBytesSync();
}
