import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:campus_notify/core/screen_security.dart';
import 'package:campus_notify/core/secure_logger.dart';
import 'package:campus_notify/features/announcements/presentation/providers/announcements_providers.dart';
import 'package:campus_notify/features/auth/data/datasources/token_store.dart';
import 'package:campus_notify/features/auth/presentation/providers/auth_providers.dart';

import 'security_token_lifecycle_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Privacy, Data Minimization & Screen Security Tests', () {
    test(
      'ScreenSecurity.setSecureScreen aman dipanggil di lingkungan test',
      () async {
        await expectLater(ScreenSecurity.setSecureScreen(true), completes);
        await expectLater(ScreenSecurity.setSecureScreen(false), completes);
      },
    );

    test(
      'logDebugEvent tidak melempar error saat dipanggil dengan teks sensitif',
      () {
        expect(
          () => logDebugEvent('Bearer secret-jwt-123 user=mhs@kampus.ac.id'),
          returnsNormally,
        );
      },
    );

    test('logout membersihkan cache pengumuman agar data sesi sebelumnya tidak tersisa', () async {
      final storage = InMemorySecureStorage();
      final store = TokenStore(storage: storage);
      await store.save(access: 'acc-1', refresh: 'ref-1');
      final auth = ConfigurableAuthRepository();

      final container = ProviderContainer(
        overrides: [
          tokenStoreProvider.overrideWithValue(store),
          authRepositoryProvider.overrideWithValue(auth),
        ],
      );
      addTearDown(container.dispose);

      container
          .read(cacheStorageProvider)
          .write('announcement_detail_1', 'cached');
      expect(container.read(cacheStorageProvider).length, 1);

      await container.read(authStateProvider.notifier).logout();

      expect(container.read(cacheStorageProvider).length, 0);
    });
  });
}
