/// Konfigurasi build non-rahasia melalui `--dart-define`.
///
/// Nilai yang diberikan melalui `--dart-define` ikut dikompilasi ke dalam biner
/// aplikasi, sehingga hanya boleh dipakai untuk konfigurasi lingkungan (URL/flag),
/// BUKAN untuk menyimpan API key sensitif atau rahasia backend.
class AppConfig {
  const AppConfig._();

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://staging.example.ac.id',
  );

  static const String appEnv = String.fromEnvironment(
    'APP_ENV',
    defaultValue: 'staging',
  );

  static const String aiEndpointUrl = String.fromEnvironment(
    'AI_ENDPOINT_URL',
    defaultValue: 'https://generativelanguage.googleapis.com/v1beta/models/gemini-1.5-flash:generateContent',
  );

  /// Memastikan URL dasar menggunakan skema HTTPS dan host yang valid.
  static bool isValidHttpsBaseUrl(String url) {
    final uri = Uri.tryParse(url.trim());
    return uri != null &&
        uri.scheme.toLowerCase() == 'https' &&
        uri.host.isNotEmpty;
  }
}
