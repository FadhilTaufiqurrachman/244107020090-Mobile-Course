import 'package:flutter_test/flutter_test.dart';

import 'package:campus_notify/ai/ai_service.dart';
import 'package:campus_notify/core/app_config.dart';
import 'package:campus_notify/data/api_client.dart';
import 'package:campus_notify/features/auth/data/datasources/token_store.dart';

import 'security_token_lifecycle_test.dart';

void main() {
  group('AppConfig & Secrets Hygiene Tests', () {
    test(
      'AppConfig menyediakan default HTTPS eksplisit tanpa menanamkan rahasia',
      () {
        expect(AppConfig.apiBaseUrl, 'https://staging.example.ac.id');
        expect(AppConfig.appEnv, 'staging');
        expect(AppConfig.isValidHttpsBaseUrl(AppConfig.apiBaseUrl), isTrue);
        expect(AppConfig.isValidHttpsBaseUrl(AppConfig.aiEndpointUrl), isTrue);
      },
    );

    test(
      'isValidHttpsBaseUrl menolak endpoint HTTP cleartext atau host kosong',
      () {
        expect(
          AppConfig.isValidHttpsBaseUrl('http://staging.example.ac.id'),
          isFalse,
        );
        expect(AppConfig.isValidHttpsBaseUrl('https://'), isFalse);
        expect(AppConfig.isValidHttpsBaseUrl('not-a-url'), isFalse);
      },
    );

    test(
      'buildApiClient memakai AppConfig.apiBaseUrl dan menolak baseUrl HTTP',
      () {
        final store = TokenStore(storage: InMemorySecureStorage());
        final auth = ConfigurableAuthRepository();

        final dio = buildApiClient(store, auth, enableRetry: false);
        expect(dio.options.baseUrl, AppConfig.apiBaseUrl);

        expect(
          () => buildApiClient(
            store,
            auth,
            enableRetry: false,
            baseUrl: 'http://insecure.example.ac.id',
          ),
          throwsArgumentError,
        );
      },
    );

    test('AiService menolak endpoint HTTP tidak terenkripsi', () {
      expect(
        () => AiService(
          storage: InMemorySecureStorage(),
          apiUrl: 'http://insecure-ai.example.test',
        ),
        throwsArgumentError,
      );
    });
  });
}
