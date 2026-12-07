# Kebijakan Manajemen Secrets, Konfigurasi & Higiene Repositori — Campus Notify

**Modul Terkait:** [app_config.dart](../Lib/campus_notify/lib/core/app_config.dart), [api_client.dart](../Lib/campus_notify/lib/data/api_client.dart), [ai_service.dart](../Lib/campus_notify/lib/ai/ai_service.dart), [.gitignore](../Lib/campus_notify/.gitignore), [.env.example](../Lib/campus_notify/.env.example)  
**Pengujian Terkait:** [app_config_and_secrets_test.dart](../Lib/campus_notify/test/app_config_and_secrets_test.dart)

---

## 1. Pemisahan Konfigurasi Lingkungan vs Secrets

| Kategori | Contoh Data di `campus_notify` | Mekanisme Penyimpanan | Status Keamanan |
| :--- | :--- | :--- | :--- |
| **Konfigurasi Lingkungan Non-Rahasia** | `API_BASE_URL`, `APP_ENV`, `AI_ENDPOINT_URL` | `String.fromEnvironment(...)` via `--dart-define` pada `AppConfig` | ✅ Tepat (publik, hanya membedakan *staging/prod*) |
| **Kredensial Sesi & API Key Pengguna** | `access_token`, `refresh_token`, `ai_api_key` | `FlutterSecureStorage` (Android KeyStore / iOS Keychain) + dikirim via HTTP header (`Authorization` / `x-goog-api-key`) | ✅ Aman & tidak pernah muncul di URL query string |
| **Rahasia Build & Signing** | Keystore `.jks`, `key.properties` | Lokal di luar Git (`.gitignore`) atau GitHub Actions Secrets | ✅ Tidak pernah masuk ke repositori |
| **Rahasia Server / Proxy AI** | Kunci AI terpusat produksi, kunci Admin SDK Firebase | Backend Secret Manager *(di luar klien)* | ⚠️ Wajib menggunakan backend proxy saat integrasi produksi |

---

## 2. Konfigurasi Eksplisit via `--dart-define`

`AppConfig` menyediakan konfigurasi lingkungan eksplisit:
- `flutter run --dart-define=API_BASE_URL=https://staging.example.ac.id --dart-define=APP_ENV=staging`
- `flutter build appbundle --release --dart-define=API_BASE_URL=https://api.example.ac.id --dart-define=APP_ENV=prod`

> **Batas Keamanan `--dart-define`:** Nilai `--dart-define` dikompilasi ke dalam biner aplikasi dan dapat diekstraksi (*reverse engineering*). Oleh sebab itu `AppConfig` hanya menyimpan alamat URL publik, bukan API key atau rahasia backend.

---

## 3. Perbaikan Kebocoran Query String & Higiene Repositori

1. **Pemindahan `ai_api_key` dari Query URL ke Header (`ai_service.dart`):**  
   Sebelumnya Gemini API dipanggil via `Uri.parse('$_apiUrl?key=$apiKey')` (berisiko tersimpan di log proxy/router) dan memakai model usang `gemini-pro`. Kini dipindahkan ke HTTP header `x-goog-api-key` dengan model default `gemini-1.5-flash` serta validasi wajib HTTPS (`AppConfig.isValidHttpsBaseUrl`).
2. **Penambahan Aturan `.gitignore` & `.env.example`:**  
   `.env`, `.env.*` (kecuali `.env.example`), `*.jks`, `*.keystore`, dan `key.properties` diblokir agar tidak pernah ter-*commit*.
3. **Catatan Mengenai `google-services.json` & Prosedur Rotasi Secret:**  
   - `android/app/google-services.json` berisi pengenal konfigurasi klien Firebase Android (`campus-notify-9332`) dan dibatasi di Google Cloud Console berdasarkan *package name* serta sidik jari SHA-1 sertifikat; bukan kunci Admin SDK server.
   - Apabila di masa depan sebuah token, *keystore*, atau file `.env` sensitif terlanjur masuk ke riwayat *commit* Git, rahasia tersebut **harus segera dirotasi/dicabut** di penyedia layanan—bukan sekadar dihapus pada *commit* baru.
