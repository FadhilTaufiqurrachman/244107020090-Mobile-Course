# Threat Modeling & Pemetaan OWASP Mobile Top 10 (2024) — Campus Notify

**Aplikasi:** `campus_notify` (`v1.1.0+3`, `com.example.campus_notify`)  
**Cakupan Basis Kode:** `15-Week-15-Secure-Mobile-Development/Lib/campus_notify`  
**Prinsip Dasar:** *Never trust the client* — perangkat dapat hilang, di-*root*, disadap di jaringan publik, atau dibongkar binernya.

---

## 1. Analisis Empat Pertanyaan Threat Modeling

1. **Apa yang dilindungi (*Assets*)?**  
   Token sesi (`access_token`, `refresh_token`), kunci API Gemini (`ai_api_key`), token push FCM, data pribadi mahasiswa (email, NIM, NIK, nomor telepon, prompt AI), integritas alur otorisasi, serta biner rilis APK/AAB & konfigurasi signing.
2. **Siapa yang berpotensi menyalahgunakan (*Threat Actors*)?**  
   Penyerang di jaringan Wi-Fi publik (*MitM*), pihak dengan akses fisik/ADB ke perangkat yang hilang atau di-*root*, pengguna jahat yang memodifikasi/mendekompilasi APK (*tampering/reverse engineering*), serta pihak ketiga pada rantai pasok dependensi (*supply chain*).
3. **Bagaimana jalur serangannya (*Attack Surfaces*)?**  
   Penyimpanan lokal (`FlutterSecureStorage`, cache memori), lalu lintas HTTPS (`Dio` & `http`), log sistem (`debugPrint`/`logcat`) dan laporan crash/analytics, *deep link* notifikasi FCM, *backup* Android (`allowBackup`), serta biner APK tanpa *obfuscation*/R8.
4. **Kontrol apa yang tersedia (*Existing Controls*)?**  
   `FlutterSecureStorage`, `TelemetryService` anti-PII & `sanitizeLogForAi` (Minggu 14), *guardrail* NIK/HP di `ChatScreen`, *masking* token FCM di `push_service.dart`, `GoRouter` *auth guard*, `pubspec.lock`, serta `.gitignore` untuk *keystore*.

---

## 2. Tabel Aset, Ancaman OWASP 2024, Kontrol & Risiko Awal

| No | Aset Aplikasi & Lokasi Kode | Kategori OWASP 2024 | Ancaman Relevan & Jalur Serangan | Kontrol yang Sudah Ada | Celah / Temuan Saat Ini | Tingkat Risiko Awal (*Likelihood × Impact*) |
| :---: | :--- | :--- | :--- | :--- | :--- | :---: |
| 1 | **Token Sesi Autentikasi (`access_token`, `refresh_token`)**<br>`token_store.dart`, `login_page.dart`, `api_client.dart` | **M1** Improper Credential Usage<br>**M3** Insecure Auth<br>**M9** Insecure Data Storage | Pencurian kredensial uji praisi di APK, *session desync* saat *refresh* gagal, loop `401` tanpa batas, atau pembacaan storage di perangkat *rooted*. | Disimpan via `FlutterSecureStorage` (`TokenStore`); header `Authorization: Bearer`. | `LoginPage` mengisi email/password default di luar `kDebugMode`; `401` interceptor belum punya flag `retried` dan belum memicu logout state UI; `clear()` memakai `deleteAll()`. | **Tinggi (*High*)** |
| 2 | **Kunci API Gemini (`ai_api_key`) & Kuota AI**<br>`ai_service.dart`, `chat_screen.dart` | **M1** Improper Credential Usage<br>**M5** Insecure Communication | Kebocoran API key lewat URL query `?key=` di log proxy, penghapusan kunci AI saat logout akun kampus, serta bypass kuota harian `maxDailyRequests`. | Disimpan di `FlutterSecureStorage` lewat input `obscureText: true`; batas `maxDailyRequests = 30` & cache lokal. | API key dikirim lewat query string URL (bukan header `x-goog-api-key`); `TokenStore.clear()` menghapus seluruh storage termasuk `ai_api_key`; `AiService` ter-reset tiap navigasi ulang & endpoint multimodal tidak menghitung kuota. | **Tinggi (*High*)** |
| 3 | **Data Pribadi Mahasiswa (NIK, Telepon, Email, Prompt AI)**<br>`chat_screen.dart`, `telemetry_service.dart`, `push_service.dart` | **M6** Inadequate Privacy Controls<br>**M4** Insufficient Input/Output Validation | Kebocoran PII ke layanan AI eksternal, log sistem, atau laporan telemetry akibat bypass validasi format input dan *clipboard*/pesan. | `_detectSensitiveData` di `ChatScreen`; `TelemetryService.sanitizeParameters` & `sanitizeLogForAi`; token FCM di-mask di `push_service.dart`. | Regex `\b(\+62\|62\|08)...` di `ChatScreen` gagal menangkap nomor berawalan `+62` karena `\b` sebelum `+`; form/prompt belum mendeteksi format dengan spasi/strip (`0812-3456-7890`). | **Sedang–Tinggi (*Medium–High*)** |
| 4 | **Komunikasi Jaringan API & Endpoint Push**<br>`api_client.dart`, `network_cache.dart`, `push_service.dart`, `routes.dart` | **M5** Insecure Communication<br>**M8** Security Misconfiguration | Serangan *Man-in-the-Middle* (MitM) di jaringan publik dengan CA proxy tepercaya di perangkat uji/kompromi, atau penyalahgunaan *cleartext HTTP*. | Seluruh URL dasar memakai `https://`; timeout koneksi `10s`/terima `15s`; `parseRouteFromMessage` menormalisasi payload rute. | Belum ada mekanisme *certificate/SPKI pinning* pada `Dio`; `AndroidManifest.xml` belum memblokir `usesCleartextTraffic="false"` dan belum menonaktifkan `allowBackup="false"`. | **Sedang–Tinggi (*Medium–High*)** |
| 5 | **Biner Rilis (`APK`/`AAB`), Signing Key & Rantai Pasok**<br>`build.gradle.kts`, `pubspec.yaml`, `pubspec.lock`, `.github/workflows/` | **M2** Inadequate Supply Chain<br>**M7** Insufficient Binary Protections<br>**M8** Security Misconfiguration | Dekompilasi kode Dart dan ekstraksi string via JADX/`strings`, fallback *debug signing* di build release, serta ketergantungan paket usang/rentan. | `pubspec.lock` mengunci versi; `.gitignore` memblokir `key.properties`/`*.jks`; CI menjalankan `flutter analyze --fatal-infos` & 63 test. | Build release belum mengaktifkan R8 (`isMinifyEnabled`) maupun `--obfuscate --split-debug-info`; `applicationId` masih `com.example.campus_notify`; fallback *debug signing* aktif jika `key.properties` absen. | **Sedang–Tinggi (*Medium–High*)** |
| 6 | **Cache Lokal & Otorisasi Rute Klien**<br>`network_cache.dart`, `announcement_repository_impl.dart`, `main.dart` | **M3** Insecure Authorization<br>**M9** Insecure Data Storage | Pembacaan cache yang sudah kedaluwarsa (*stale*) tanpa batas TTL, atau manipulasi state klien pada aplikasi tanpa otorisasi server. | `GoRouter.redirect` memvalidasi `authStateProvider`; `GetAnnouncementDetail` menolak ID kosong/spasi. | `InMemoryCacheStorage.read()` tidak memeriksa `entry.isExpired`; belum ada `CacheStorage.clear()` saat logout untuk membersihkan sisa data sesi sebelumnya. | **Sedang (*Medium*)** |

---

## 3. Prioritas Penanganan untuk Tahap Praktikum Berikutnya

1. **Prioritas Tinggi (Bagian 3–5):** Memisahkan penghapusan kunci `TokenStore.clear()` agar tidak menghapus `ai_api_key`, memperbaiki celah regex `+62` & `LoginPage` *debug-only prefill*, memperbaiki loop `401` + header `x-goog-api-key`, serta menerapkan konsep & mekanisme *certificate/SPKI pinning* pada klien jaringan.
2. **Prioritas Menengah (Bagian 6–8):** Memperkuat `AndroidManifest.xml` (`allowBackup="false"`, `usesCleartextTraffic="false"`), mengaktifkan R8/ProGuard & panduan `--obfuscate --split-debug-info`, menertibkan TTL cache & pembersihan cache saat logout, serta menyusun **Risk Register** dan **Security Checklist**.
