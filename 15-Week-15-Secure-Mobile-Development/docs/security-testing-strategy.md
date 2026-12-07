# Strategi Testing & Verifikasi Keamanan — Campus Notify

**Modul Terkait:** [token_store.dart](../Lib/campus_notify/lib/features/auth/data/datasources/token_store.dart), [api_client.dart](../Lib/campus_notify/lib/data/api_client.dart), [network_cache.dart](../Lib/campus_notify/lib/data/network_cache.dart), [chat_screen.dart](../Lib/campus_notify/lib/features/chat_screen.dart)

---

## 1. Desain yang Dapat Diuji (*Testable Security Architecture*)

`TokenStore` diubah menjadi `abstract interface class TokenStore` dengan implementasi produksi `SecureTokenStore` dan implementasi uji `FakeTokenStore`:
- Kode produksi tetap memanggil `TokenStore()` melalui *factory constructor*, tanpa mengikat lapisan presentasi maupun pengujian unit ke channel platform Android Keystore / iOS Keychain.
- Pengujian tidak pernah menggunakan kredensial, token, atau kunci API produksi sungguhan.

---

## 2. Matriks 5 Skenario Pengujian Keamanan

| Pilar Pengujian | Cakupan Skenario di `campus_notify` | Berkas Uji |
| :--- | :--- | :--- |
| **1. Unit Test** | Penyimpanan & pembersihan selektif `TokenStore` (`ai_api_key` tetap terjaga), penolakan HTTP cleartext di `AppConfig` & `AiService`, sanitasi parameter & log `TelemetryService`. | `test/security_token_lifecycle_test.dart`, `test/app_config_and_secrets_test.dart`, `test/telemetry_service_test.dart`, `test/widget_test.dart` |
| **2. Widget Test** | Penolakan akses rute terproteksi oleh `GoRouter` saat belum login, penolakan login tidak valid, alur login -> logout, pemaksaan keluar saat `handleSessionExpired()`, serta pemblokiran PII (`NIK`, `+62`, email) di `ChatScreen`. | `test/security_auth_widget_test.dart`, `test/chat_screen_test.dart` |
| **3. Integration Test** | Alur E2E `LoginPage` -> `HomePage` -> `Logout` (token terhapus) dan skenario regresi `TaskPage`. | `integration_test/app_test.dart` |
| **4. Uji Negatif** | `401` token kedaluwarsa + gagal refresh, guard anti-loop `401` (`retried`), `403 Forbidden` tanpa refresh, penolakan jabat tangan TLS terhadap sertifikat tidak dikenal (`HandshakeException`), penolakan caching ber-`Authorization`/`no-store`, dan penolakan retry `POST`. | `test/security_token_lifecycle_test.dart`, `test/api_pinning_test.dart`, `test/network_cache_test.dart` |
| **5. Regresi** | Memastikan seluruh *hardening* tidak merusak alur pengumuman berpaginasi, fallback mode offline AI, validasi tugas, dan telemetry. | `test/regression_test.dart`, `test/paginated_announcements_test.dart`, `test/privacy_minimization_test.dart` |

---

## 3. Batasan Pengujian Otomatis vs Verifikasi Perangkat Nyata

> **Catatan Penting:** Suite `flutter test` berbasis `FakeTokenStore` dan `InMemorySecureStorage` memverifikasi **logika aplikasi dan kontrak keamanan**, tetapi tidak membuktikan proteksi hardware KeyStore/Keychain atau `FLAG_SECURE` di sistem operasi nyata. Verifikasi perangkat/emulator sah tetap dibutuhkan sebelum publikasi produksi.
