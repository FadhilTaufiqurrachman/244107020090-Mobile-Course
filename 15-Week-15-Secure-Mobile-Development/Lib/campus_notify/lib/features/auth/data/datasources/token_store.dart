import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Kontrak abstrak penyimpanan token agar mudah diganti dengan implementasi palsu saat pengujian.
abstract interface class TokenStore {
  factory TokenStore({FlutterSecureStorage? storage}) = SecureTokenStore;

  /// Konfigurasi aman bawaan `flutter_secure_storage` v11+ (KeyStore Android & Keychain iOS).
  static const FlutterSecureStorage defaultSecureStorage =
      SecureTokenStore.defaultSecureStorage;

  Future<void> save({required String access, required String refresh});
  Future<String?> readAccess();
  Future<String?> readRefresh();
  Future<void> clear();
}

/// Implementasi produksi berbasis Keystore (Android) dan Keychain (iOS).
class SecureTokenStore implements TokenStore {
  SecureTokenStore({FlutterSecureStorage? storage})
    : _storage = storage ?? defaultSecureStorage;

  static const FlutterSecureStorage defaultSecureStorage = FlutterSecureStorage(
    aOptions: AndroidOptions(resetOnError: true, migrateWithBackup: false),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );

  final FlutterSecureStorage _storage;

  static const _accessKey = 'access_token';
  static const _refreshKey = 'refresh_token';

  @override
  Future<void> save({required String access, required String refresh}) async {
    await _storage.write(key: _accessKey, value: access);
    await _storage.write(key: _refreshKey, value: refresh);
  }

  @override
  Future<String?> readAccess() => _storage.read(key: _accessKey);

  @override
  Future<String?> readRefresh() => _storage.read(key: _refreshKey);

  /// Menghapus hanya token autentikasi sesi agar key lain (misal ai_api_key) tidak ikut terhapus.
  @override
  Future<void> clear() async {
    await _storage.delete(key: _accessKey);
    await _storage.delete(key: _refreshKey);
  }
}
