import 'package:flutter/services.dart';

/// Layanan pengaman tampilan layar sensitif (`FLAG_SECURE` pada Android)
/// untuk mencegah tangkapan layar dan pratinjau di task switcher.
class ScreenSecurity {
  const ScreenSecurity._();

  static const MethodChannel _channel = MethodChannel(
    'com.example.campus_notify/security',
  );

  static Future<void> setSecureScreen(bool enabled) async {
    try {
      await _channel.invokeMethod<void>('setSecureScreen', {
        'enabled': enabled,
      });
    } on MissingPluginException {
      // Aman diabaikan pada lingkungan unit/widget test atau platform desktop/web
    } on PlatformException {
      // Abaikan secara aman jika platform tidak mendukung perubahan flag window
    }
  }
}
