# Minggu 15 — Secure Mobile Development

> Dokumentasi Praktikum Mata Kuliah **Pemrograman Mobile**.

[![Dart](https://img.shields.io/badge/Dart-3.13.2-0175C2?logo=dart&logoColor=white)](https://dart.dev/)
[![Flutter](https://img.shields.io/badge/Flutter-Material%203-02569B?logo=flutter&logoColor=white)](https://flutter.dev/)
[![OWASP](https://img.shields.io/badge/OWASP-Mobile%20Top%2010%202024-B71C1C)](https://owasp.org/www-project-mobile-top-10/)
[![Security](https://img.shields.io/badge/Security-TLS%20Pinning%20%26%20R8-1B5E20)](./docs/api-security-and-pinning.md)
[![Storage](https://img.shields.io/badge/Storage-FlutterSecureStorage-00695C)](./docs/credential-storage-audit.md)
[![Coverage](https://img.shields.io/badge/Coverage-66.19%25-brightgreen)](#)
[![Tests Passing](https://img.shields.io/badge/Tests-93%2F93%20Passing-brightgreen)](#)

## 🧭 Ringkasan

Minggu kelima belas mengangkat penerapan **Secure Mobile Development** pada aplikasi **Campus Notify** (*Clean Architecture* + *Riverpod*) yang melanjutkan basis kode rilis dan observabilitas dari Minggu 14. Mengacu prinsip dasar ***never trust the client***, perangkat mobile berisiko hilang, di-*root*, disadap di jaringan Wi-Fi publik, atau dibongkar binernya sehingga keamanan harus dibangun secara berlapis dari kode sumber hingga konfigurasi platform.

Sepanjang Bagian 1 sampai Bagian 11, praktikum ini mengeksekusi penguatan nyata dan terdokumentasi:
1. **Threat Modeling & OWASP Mobile Top 10 (2024):** Pemetaan 6 kelompok aset kritis, aktor ancaman, dan permukaan serangan pada `campus_notify`;
2. **Secure Storage, Secrets & Jaringan:** Pemisahan penghapusan selektif token sesi vs kunci AI di `FlutterSecureStorage`, guard anti-loop `401`, pemisahan konfigurasi `--dart-define` melalui `AppConfig`, pemindahan API key ke HTTP header `x-goog-api-key`, serta implementasi *certificate pinning* dengan pin cadangan di `Dio` plus penguncian `AndroidManifest.xml`;
3. **Hardening Build, Privasi & Verifikasi:** Aktivasi R8 shrinking + `--obfuscate --split-debug-info`, penghapusan izin transitif `AD_ID`, proteksi layar `FLAG_SECURE`, perbaikan regex guardrail `+62`/email dan cache `no-store`/`Authorization`, review *AI Challenge* berverifikasi, pengujian terotomatisasi (**93/93 unit & widget tests** + **3 E2E integration tests**), serta penyusunan **Security Review**, **Risk Register**, dan **Mini Project**.

## 🎯 Tujuan Pembelajaran

Setelah menyelesaikan praktikum ini, saya mampu:

1. Memodelkan ancaman aplikasi mobile terhadap aset nyata menggunakan kerangka kerja **OWASP Mobile Top 10 (2024)**;
2. Mengamankan siklus hidup kredensial lokal (`FlutterSecureStorage`), mencegah kebocoran rahasia melalui repositori/URL query string, serta membedakan konfigurasi `--dart-define` dari *secrets*;
3. Menerapkan komunikasi jaringan aman berbasis HTTPS ketat, *network security config* Android, dan *certificate pinning* beserta rencana rotasi pin cadangan;
4. Melakukan hardening artefak rilis (`APK`/`AAB`) melalui R8, `--obfuscate --split-debug-info`, audit manifes gabungan (*merged manifest*), dan evaluasi rantai pasok dependensi;
5. Menerapkan prinsip *data minimization* sesuai **UU No. 27 Tahun 2022 (UU PDP)** dan menutup kebocoran melalui log, tangkapan layar, clipboard, cache, dan izin berlebih;
6. Memverifikasi kontrol keamanan dengan pengujian negatif, regresi, triase hasil review AI secara kritis, serta menyusun keputusan risiko (*Risk Register*).

## 🧰 Teknologi dan Tools

| Komponen | Penggunaan |
| :--- | :--- |
| **Dart (`3.13.2`) & Flutter (`Material 3`)** | Bahasa aplikasi, static typing ketat (`flutter analyze --fatal-infos`), dan formatting |
| **`flutter_secure_storage (^11.2.0)`** | Penyimpanan kredensial terenkripsi perangkat keras (Android KeyStore / iOS Keychain) |
| **`dio (^5.11.1)` (`IOHttpClientAdapter`)** | Klien API dengan guard `401`/`retried`, `CacheInterceptor`, `RetryInterceptor` idempoten, & TLS pinning |
| **`AppConfig` (`--dart-define`)** | Injeksi URL konfigurasi lingkungan non-rahasia (`API_BASE_URL`, `APP_ENV`, `AI_ENDPOINT_URL`) |
| **Android R8/ProGuard & `--obfuscate`** | Minifikasi kode JVM, resource shrinking, pemisahan simbol ABI ke `build/symbols/`, & hardening APK/AAB |
| **Android `WindowManager.FLAG_SECURE`** | Channel native `com.example.campus_notify/security` untuk memblokir screenshot pada layar sensitif |
| **`TelemetryService` & `logDebugEvent`** | Redaksi token/PII/URL dan pembatasan log diagnostik khusus `kDebugMode` |
| **`flutter_test` & `integration_test`** | 93 pengujian unit/widget/negatif/regresi (`66.19%` LCOV) + 3 skenario E2E `integration_test` |
| **OWASP Mobile Top 10 (2024) & UU PDP** | Standar referensi audit ancaman aplikasi mobile dan kepatuhan pelindungan data pribadi |

## 📂 Struktur Folder

```text
15-Week-15-Secure-Mobile-Development/
├── README.md                                          # Dokumentasi utama praktikum Minggu 15 (Bagian 1–11)
├── Screenshots/                                       # Direktori bukti visual (lihat catatan keterbatasan di bawah)
├── docs/                                              # Artefak analisis, review, & tata kelola risiko
│   ├── threat-model.md                                # Bagian 2: Aset, OWASP 2024 mapping & risiko awal
│   ├── credential-storage-audit.md                    # Bagian 3: Audit FlutterSecureStorage & siklus hidup token
│   ├── secrets-and-config-policy.md                   # Bagian 4: Kebijakan --dart-define, header key & Git hygiene
│   ├── api-security-and-pinning.md                    # Bagian 5: Network security config, TLS pinning & rotasi pin
│   ├── build-hardening-and-supply-chain.md            # Bagian 6: R8/ProGuard, obfuscation, manifest & pub deps audit
│   ├── privacy-and-compliance.md                      # Bagian 7: Klasifikasi UU PDP, FLAG_SECURE, PII regex & AD_ID removal
│   ├── security-review.md                             # Bagian 8: 7-tahap review & katalog temuan SEC-001..SEC-010
│   ├── risk-register.md                               # Bagian 8: Pelacakan risiko sisa & keputusan penerimaan risiko
│   ├── ai-security-review.md                          # Bagian 9: AI Prompt Challenge, verifikasi & refactoring
│   ├── security-testing-strategy.md                   # Bagian 10: Arsitektur TokenStore testable & matriks 5 uji keamanan
│   └── mini-project-security-review.md                # Bagian 11: Laporan Mini Project / Industry Challenge
└── Lib/
    └── campus_notify/                                 # Proyek Flutter yang telah melalui hardening bertahap
        ├── .env.example                               # Contoh variabel lingkungan publik (non-rahasia)
        ├── .gitignore                                 # Pemblokiran .env*, *.jks, *.keystore, & key.properties
        ├── assets/certs/
        │   ├── api_ca.pem                             # Sertifikat CA publik utama untuk pinning API kampus
        │   └── api_ca_backup.pem                      # Sertifikat CA cadangan untuk jendela rotasi aman
        ├── android/app/
        │   ├── build.gradle.kts                       # R8 isMinifyEnabled = true & isShrinkResources = true
        │   ├── proguard-rules.pro                     # Aturan keep untuk embedding Flutter & notifikasi
        │   └── src/main/
        │       ├── AndroidManifest.xml                # allowBackup=false, usesCleartextTraffic=false, removal AD_ID
        │       ├── kotlin/com/example/campus_notify/MainActivity.kt  # MethodChannel FLAG_SECURE
        │       └── res/xml/network_security_config.xml               # Penolakan cleartext & pembatasan CA sistem
        ├── coverage/lcov.info                         # Laporan line coverage LCOV (783 / 1183 = 66.19%)
        ├── integration_test/app_test.dart             # 3 skenario uji integrasi E2E (termasuk login -> logout)
        ├── lib/
        │   ├── ai/ai_service.dart                     # Pengiriman API key via header x-goog-api-key & HTTPS guard
        │   ├── core/
        │   │   ├── app_config.dart                    # Konfigurasi --dart-define & validator HTTPS
        │   │   ├── screen_security.dart               # Wrapper MethodChannel FLAG_SECURE
        │   │   ├── secure_logger.dart                 # Logger kDebugMode + redaksi PII otomatis
        │   │   └── telemetry_service.dart             # Sanitasi parameter analytics & log AI
        │   ├── data/
        │   │   ├── api_client.dart                    # buildPinnedDio, SecurityContext pinning & anti-loop 401
        │   │   └── network_cache.dart                 # TTL cache, skip Authorization/no-store & retry idempoten
        │   └── features/
        │       ├── chat_screen.dart                   # Guardrail NIK/+62/email, FLAG_SECURE & no-selection key
        │       ├── auth/data/datasources/token_store.dart             # Kontrak TokenStore + SecureTokenStore
        │       ├── auth/data/repositories/auth_repository_impl.dart   # revokeSession & pesan error aman
        │       ├── auth/presentation/pages/login_page.dart            # Prefill kDebugMode-only & FLAG_SECURE
        │       └── auth/presentation/providers/auth_providers.dart    # Logout + handleSessionExpired + clear cache
        └── test/                                      # 18 berkas test (93 pengujian unit, widget, TLS, & privasi)
```

## 🚀 Cara Menjalankan

### Prasyarat Lingkungan

- **Flutter SDK** & **Dart `3.13.2`** terinstal di `PATH`.
- **Android SDK & Java JDK 17** untuk kompilasi artefak Android (`APK`/`AAB`).
- Gunakan [`.env.example`](./Lib/campus_notify/.env.example) hanya sebagai referensi variabel publik; **jangan menyimpan API key atau password rahasia di `.env` atau `--dart-define`**.

### Menjalankan Aplikasi & Verifikasi Keamanan Otomatis

```bash
cd 15-Week-15-Secure-Mobile-Development/Lib/campus_notify

# 1. Unduh dependensi terkunci (pubspec.lock)
flutter pub get

# 2. Jalankan aplikasi secara eksplisit dengan konfigurasi lingkungan HTTPS
flutter run --dart-define=API_BASE_URL=https://staging.example.ac.id --dart-define=APP_ENV=staging

# 3. Verifikasi gerbang kualitas statis & seluruh rangkaian 93 tes keamanan
dart format --output=none --set-exit-if-changed lib test integration_test
flutter analyze --fatal-infos
flutter test --coverage
```

### Kompilasi Build Release Terobfuskasi (`APK` & `AAB`)

```bash
flutter build apk --release --obfuscate --split-debug-info=build/symbols --dart-define=API_BASE_URL=https://api.example.ac.id --dart-define=APP_ENV=prod
flutter build appbundle --release --obfuscate --split-debug-info=build/symbols --dart-define=API_BASE_URL=https://api.example.ac.id --dart-define=APP_ENV=prod
```

---

## 🛡️ Bagian 2: OWASP Mobile Top 10 (2024) & Threat Modeling

Berdasarkan prinsip *never trust the client*, pemodelan ancaman dijabarkan melalui empat pertanyaan utama (aset, aktor ancaman, permukaan serangan, dan kontrol awal) terhadap 6 aset kritis `campus_notify`—selengkapnya di [`docs/threat-model.md`](./docs/threat-model.md).

```mermaid
flowchart LR
    A["Aset Kritis\nToken, AI Key, PII Mahasiswa, API, APK"] --> B["Permukaan Serangan\nStorage Lokal, Wi-Fi MitM, Logcat, Manifest, Biner"]
    B --> C["Ancaman OWASP 2024\nM1, M2, M3, M4, M5, M6, M7, M8, M9"]
    C --> D["Kontrol Berlapis Minggu 15\nKeyStore, --dart-define, TLS Pinning, R8, FLAG_SECURE, PII Regex"]
```

---

## 🔐 Bagian 3–4: Secure Storage, Token Lifecycle & Secrets Management

Audit terhadap penyimpanan kredensial dan pengelolaan konfigurasi ([`credential-storage-audit.md`](./docs/credential-storage-audit.md) & [`secrets-and-config-policy.md`](./docs/secrets-and-config-policy.md)) menghasilkan perbaikan nyata:

1. **Opsi Hardened `flutter_secure_storage` (`^11.2.0`):** Pada [`token_store.dart`](./Lib/campus_notify/lib/features/auth/data/datasources/token_store.dart), dikonfigurasi `AndroidOptions(resetOnError: true, migrateWithBackup: false)` dan `IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device)`.
2. **Pembersihan Selektif & Anti-Loop `401`:** `SecureTokenStore.clear()` kini hanya menghapus `access_token` dan `refresh_token` agar `ai_api_key` pengguna tidak ikut terhapus saat logout. Pada [`api_client.dart`](./Lib/campus_notify/lib/data/api_client.dart), interceptor memberi tanda `extra['retried'] = true`, memanggil `AuthRepository.revokeSession` saat logout, dan memicu `onSessionExpired` $\rightarrow$ `AuthNotifier.handleSessionExpired()` sehingga `GoRouter` mengembalikan pengguna ke `/login`.
3. **Kredensial Demo Debug-Only:** [`login_page.dart`](./Lib/campus_notify/lib/features/auth/presentation/pages/login_page.dart) hanya mengisi email/kata sandi contoh ketika `kDebugMode == true`.
4. **Pemisahan `--dart-define` & Header `x-goog-api-key`:** [`app_config.dart`](./Lib/campus_notify/lib/core/app_config.dart) menyimpan konfigurasi non-rahasia (`API_BASE_URL`, `APP_ENV`, `AI_ENDPOINT_URL`) disertai `isValidHttpsBaseUrl`. Pada [`ai_service.dart`](./Lib/campus_notify/lib/ai/ai_service.dart), kunci Gemini dipindahkan dari query URL `?key=` ke HTTP header `x-goog-api-key` dengan model default `gemini-1.5-flash`, sedangkan `.gitignore` memblokir `.env*` (kecuali `.env.example`), `*.jks`, `*.keystore`, dan `key.properties`.

---

## 🌐 Bagian 5: Keamanan API, Certificate Pinning & Otorisasi

Implementasi penuh didokumentasikan pada [`docs/api-security-and-pinning.md`](./docs/api-security-and-pinning.md):

- **Hardening Jaringan Android:** [`AndroidManifest.xml`](./Lib/campus_notify/android/app/src/main/AndroidManifest.xml) mengaktifkan `android:allowBackup="false"`, `android:usesCleartextTraffic="false"`, serta `@xml/network_security_config` ([`network_security_config.xml`](./Lib/campus_notify/android/app/src/main/res/xml/network_security_config.xml)) yang memblokir lalu lintas HTTP biasa dan hanya mempercayai CA sistem.
- **Certificate Pinning dengan Backup Pin di Dio:** Fungsi `buildPinnedHttpClientAdapter`, `buildPinnedDio`, dan `buildPinnedDioFromAssets` di [`api_client.dart`](./Lib/campus_notify/lib/data/api_client.dart) menggunakan `SecurityContext(withTrustedRoots: false)` yang memuat gabungan sertifikat CA utama (`assets/certs/api_ca.pem`) dan cadangan rotasi (`assets/certs/api_ca_backup.pem`) dalam satu pemanggilan `setTrustedCertificatesBytes`, serta `client.badCertificateCallback = (_, _, _) => false;`.
- **Verifikasi Handshake TLS Nyata & Domain Pihak Ketiga:** `test/api_pinning_test.dart` menguji jabat tangan TLS sungguhan memakai `HttpServer.bindSecure` lokal (pin utama diterima, pin cadangan diterima saat rotasi, sertifikat asing gagal keras dengan `HandshakeException`). Endpoint pihak ketiga (`generativelanguage.googleapis.com` & Firebase) sengaja tidak di-pin untuk menghindari *app lockout*.

---

## 🏗️ Bagian 6: Hardening Build Release & Rantai Pasok

Dokumentasi lengkap tersedia pada [`docs/build-hardening-and-supply-chain.md`](./docs/build-hardening-and-supply-chain.md):

- **R8 Shrinking & Dart Obfuscation:** [`build.gradle.kts`](./Lib/campus_notify/android/app/build.gradle.kts) mengaktifkan `isMinifyEnabled = true` & `isShrinkResources = true` dengan aturan menjaga embedding Flutter dan refleksi notifikasi di [`proguard-rules.pro`](./Lib/campus_notify/android/app/proguard-rules.pro).
- **Artefak Release Final Terverifikasi (Pasca-Bagian 10):**
  - `build/app/outputs/flutter-apk/app-release.apk`: **`49.1 MB`** (`51,498,106` bytes, `141` entri arsip ZIP — 0 berkas `.env`/`.key`/`.jks`/`key.properties`).
  - `build/app/outputs/bundle/release/app-release.aab`: **`49.1 MB`** (`51,449,178` bytes).
  - Peta simbol terpisah di `build/symbols/` (*diabaikan Git*): `app.android-arm.symbols` (`2,467,052` bytes), `app.android-arm64.symbols` (`2,882,080` bytes), dan `app.android-x64.symbols` (`2,883,184` bytes).
- **Audit Rantai Pasok (`flutter pub outdated` & `pubspec.lock`):** Seluruh dependensi utama (`dio 5.11.1`, `flutter_secure_storage 11.2.0`, `go_router 18.0.2`, `flutter_riverpod 3.4.3`, seri `firebase_*`) dikunci di `pubspec.lock` dan ditinjau risikonya; pembaruan mayor dengan *breaking changes* ditunda secara sadar sambil mencatat rencana konsolidasi `http` ke `dio`.

---

## 🕵️ Bagian 7: Privacy, Data Minimization & Kepatuhan (UU PDP)

Selaras dengan **UU No. 27 Tahun 2022 (UU PDP)** dan [`docs/privacy-and-compliance.md`](./docs/privacy-and-compliance.md):

1. **Penghapusan Izin Pelacakan Iklan (`AD_ID`):** Izin transitif `com.google.android.gms.permission.AD_ID`, `android.permission.ACCESS_ADSERVICES_ATTRIBUTION`, dan `android.permission.ACCESS_ADSERVICES_AD_ID` dari `firebase_analytics` dihapus di `AndroidManifest.xml` memakai `tools:node="remove"`. Pemeriksaan langsung pada `build/app/intermediates/merged_manifest/release/processReleaseMainManifest/AndroidManifest.xml` memastikan **`0` kemunculan `AD_ID`/`ACCESS_ADSERVICES`**.
2. **Proteksi Layar Sensitif (`FLAG_SECURE`) & Clipboard:** [`MainActivity.kt`](./Lib/campus_notify/android/app/src/main/kotlin/com/example/campus_notify/MainActivity.kt) dan [`screen_security.dart`](./Lib/campus_notify/lib/core/screen_security.dart) mengaktifkan `WindowManager.LayoutParams.FLAG_SECURE` saat pengguna berada di `LoginPage` maupun `ChatScreen`, disertai `enableInteractiveSelection: false` pada kolom kata sandi & input Gemini API Key.
3. **Perbaikan Regex Guardrail PII & Kebijakan Retensi Cache:** [`chat_screen.dart`](./Lib/campus_notify/lib/features/chat_screen.dart) memperbaiki pola nomor `+62` (memakai *lookbehind* non-word `(?<!\w)` dan dukungan spasi/strip) serta memblokir alamat email pribadi sebelum prompt keluar ke jaringan. [`network_cache.dart`](./Lib/campus_notify/lib/data/network_cache.dart) menegakkan `entry.isExpired` + batas `maxEntries = 100`, serta otomatis memanggil `clear()` saat logout atau sesi habis.
4. **Pembatasan Log Diagnostik:** [`secure_logger.dart`](./Lib/campus_notify/lib/core/secure_logger.dart) menyediakan `logDebugEvent()` yang hanya mencatat log di `kDebugMode` setelah melewati `TelemetryService.sanitizeLogForAi`.

---

## 📋 Bagian 8: Security Review & Risk Register

Metodologi 7 tahap dan katalog lengkap seluruh temuan tersedia pada [`docs/security-review.md`](./docs/security-review.md) dan [`docs/risk-register.md`](./docs/risk-register.md):

| ID | Ringkasan Temuan / Risiko | OWASP 2024 | Severity Awal | Status Akhir & Keputusan |
| :---: | :--- | :---: | :---: | :--- |
| `SEC-001` | `TokenStore.clear()` memanggil `deleteAll()` menghapus `ai_api_key` + tanpa `migrateWithBackup: false` | **M1, M9** | Tinggi | **Diperbaiki** (hapus selektif + KeyStore hardening) |
| `SEC-002` | Gemini API key dikirim lewat URL query `?key=` | **M1, M5** | Tinggi | **Diperbaiki** (dipindah ke header `x-goog-api-key` + HTTPS) |
| `SEC-003` | Risiko loop refresh `401` & desinkronisasi UI saat sesi habis | **M3** | Tinggi | **Diperbaiki** (flag `retried`, `revokeSession`, `onSessionExpired`) |
| `SEC-004` | Kredensial uji `LoginPage` tertanam pada build release | **M1, M7** | Sedang | **Diperbaiki** (dibatasi `kDebugMode` + `FLAG_SECURE`) |
| `SEC-005` | Tidak ada pinning Dio, `allowBackup="false"`, dan pemblokiran cleartext | **M5, M8** | Tinggi | **Diperbaiki** (`buildPinnedDio` + `network_security_config.xml`) |
| `SEC-006` | Regex guardrail `ChatScreen` lolos nomor `+62` dan email pribadi | **M6** | Tinggi | **Diperbaiki** (`(?<!\w)(?:\+?62\|08)...` + blokir email) |
| `SEC-007` | Izin `AD_ID` & `ACCESS_ADSERVICES_*` terbawa SDK analytics | **M6, M8** | Sedang | **Diperbaiki** (`tools:node="remove"`, terverifikasi `0` di manifest) |
| `SEC-008` | Cache tanpa eviction TTL, `debugPrint` di release, tanpa R8/obfuscation | **M6, M7** | Sedang | **Diperbaiki** (TTL eviction, `logDebugEvent`, R8 + `--obfuscate`) |
| `SEC-009` | `google-services.json` publik di repo & fallback debug signing lokal | **M1, M2** | Rendah | **Diterima (Sementara)** — pembatasan Package+SHA-1; bukan Admin SDK |
| `SEC-010` | Panggilan LLM & pembatas kuota di klien (backend auth/AI belum ter-host) | **M3, M4** | Sedang | **Terbuka** — terjadwal ditutup lewat BFF proxy saat integrasi produksi |

---

## 🤖 Bagian 9: AI Challenge — Review Keamanan dengan Verifikasi

Pada [`docs/ai-security-review.md`](./docs/ai-security-review.md), potongan kode jaringan & cache yang sudah disamarkan ditinjau dengan AI menggunakan 6 pertanyaan **AI Verification Checklist**:
- **Temuan Valid (*True Positive*) yang Diperbaiki:**
  1. `CacheInterceptor` menyimpan respons `GET 200` yang membawa header `Authorization` maupun `Cache-Control: no-store`/`private` — diperbaiki di `lib/data/network_cache.dart` dengan mengecualikan request ber-`Authorization` (kecuali opt-in eksplisit `allow_auth_cache == true`) dan header `no-store`/`private`.
  2. `RetryInterceptor.onError`, `ChatScreen._handleAiError`, dan `AuthNotifier.login` berpotensi memaparkan detail exception/URL mentah — diperbaiki memakai `TelemetryService.sanitizeLogForAi` dan pesan statis.
- **Temuan AI yang Ditolak (*False Positive*):** Klaim bahwa `InMemoryCacheStorage` belum menegakkan TTL dan `Dio` masih menerima `http://` ditolak karena kedua kontrol tersebut sudah diimplementasikan pada file lengkapnya.
- **Celah Luput dari AI (*False Negative* yang Ditambahkan Manusia):** `RetryInterceptor` sebelumnya mencoba ulang seluruh method termasuk `POST`/`PUT` non-idempoten; kini dibatasi hanya untuk method idempoten (`GET`, `HEAD`, `OPTIONS`, atau flag `extra['idempotent'] == true`).

---

## 🧪 Bagian 10: Strategi Testing & Verifikasi Keamanan

Desain abstraksi keamanan yang dapat diuji dirangkum pada [`docs/security-testing-strategy.md`](./docs/security-testing-strategy.md):

1. **Desain Testable (`TokenStore`):** Diubah menjadi `abstract interface class TokenStore` dengan implementasi produksi `SecureTokenStore` dan implementasi uji `FakeTokenStore` tanpa mencampurkan kredensial produksi ke dalam test.
2. **Hasil Eksekusi Otomatis Final (Terverifikasi Setelah Perubahan Terakhir):**
   - `dart format --output=none --set-exit-if-changed lib test integration_test` $\rightarrow$ **`59 files (0 changed)`**
   - `flutter analyze --fatal-infos` $\rightarrow$ **`No issues found!`**
   - `flutter test --coverage` $\rightarrow$ **`93/93 passed`** (unit test siklus token, real TLS `HttpServer.bindSecure` handshake/penolakan sertifikat asing, `AppConfig`, privasi/cache `no-store` + retry idempoten, widget test `GoRouter` auth-guard/`403`/logout/`handleSessionExpired`, serta regresi) dengan cakupan kode LCOV **`783 / 1183` baris (`66.19%`)**.
   - `integration_test/app_test.dart` memuat **`3` skenario uji E2E** (termasuk alur login $\rightarrow$ `HomePage` $\rightarrow$ logout) yang siap dijalankan pada emulator/perangkat uji Android.

---

## 🏆 Bagian 11: Tugas, Mini Project, Refleksi, dan Evaluasi

### Pemenuhan Daftar Tugas Minggu 15

| No | Ketentuan Tugas Minggu 15 | Status Pemenuhan & Artefak |
| :---: | :--- | :--- |
| 1 | `README.md` menjelaskan tujuan, ruang lingkup, dan ringkasan hasil | ✅ Terpenuhi pada dokumen ini |
| 2 | `docs/threat-model.md` berisi aset, ancaman, kontrol, dan tingkat risiko awal | ✅ Terpenuhi ([`docs/threat-model.md`](./docs/threat-model.md)) |
| 3 | `docs/security-review.md` berisi temuan, bukti, dampak, mitigasi, dan status | ✅ Terpenuhi ([`docs/security-review.md`](./docs/security-review.md)) |
| 4 | `docs/risk-register.md` berisi risiko sisa dan keputusan menerima risiko | ✅ Terpenuhi ([`docs/risk-register.md`](./docs/risk-register.md)) |
| 5 | Hardening nyata pada kode (secure storage, secrets, log redaction, build/network config) | ✅ Terpenuhi penuh di `Lib/campus_notify` |
| 6 | Test atau bukti verifikasi untuk setiap perbaikan berprioritas tinggi | ✅ Terpenuhi (`93/93` unit/widget tests, TLS `bindSecure`, audit APK/manifest) |
| 7 | `screenshots/` berisi bukti yang telah disamarkan *(atau dokumentasi alternatif jujur)* | ⚠️ Folder [`Screenshots/`](./Screenshots) disiapkan; lihat subbagian keterbatasan pengujian di bawah |

### Ringkasan Mini Project / Industry Challenge

Dokumen keputusan lengkap tersedia di [`docs/mini-project-security-review.md`](./docs/mini-project-security-review.md) dengan skenario **Campus Notify** sebagai portal akademik & asisten AI mahasiswa:
- **3 Aset Kritis:** (1) Token sesi autentikasi mahasiswa (`access_token`, `refresh_token`), (2) Kunci API Gemini & kuota LLM (`ai_api_key`), dan (3) Data pribadi mahasiswa (NIK, nomor HP `+62`, email, log, izin `AD_ID`).
- **2 Kontrol Wajib:** (1) Penyimpanan kredensial hardware-backed + transport TLS ketat (`Certificate Pinning` ber-backup pin & blokir cleartext/backup), serta (2) Sanitasi PII berlapis sesuai UU PDP (`+62`/NIK/email, redaksi log `kDebugMode`, `FLAG_SECURE`, penghapusan `AD_ID`, TTL & clear cache).
- **2 Risiko Diterima Secara Sadar:** (1) Tidak menerapkan *hard root detection* agar tidak memblokir mahasiswa pengguna *custom ROM* (*kompensasi:* KeyStore `migrateWithBackup: false`, `FLAG_SECURE`, otorisasi server; dicabut jika menangani UKT/nilai resmi), dan (2) Konfigurasi klien `google-services.json` + pemakaian kunci AI uji dari KeyStore pengguna sementara waktu hingga BFF proxy tersedia (*time-boxed* pada `SEC-009` & `SEC-010`).
- **Rencana Verifikasi 1 Sprint (10 Hari) & *Trade-off*:** Mencakup gerbang statis/supply chain (Hari 1–2), rangkaian uji negatif/TLS otomatis (Hari 3–5), audit biner R8/obfuscation (Hari 6–7), smoke test emulator & `run-as` (Hari 8–9), hingga sign-off Risk Register (Hari 10) dengan keseimbangan antara perlindungan PII, kenyamanan pengguna kampus, dan jadwal rilis 1 sprint.

### Refleksi Minggu 15

1. **Risiko keamanan apa yang paling berdampak pada aplikasi Anda dan mengapa?**  
   Kombinasi kebocoran kredensial/sesi (`SEC-001`–`SEC-003`, `SEC-005`: penghapusan `ai_api_key`, pengiriman API key lewat URL query `?key=`, loop `401` tanpa `retried`, serta ketiadaan TLS pinning) bersama celah privasi PII (`SEC-006`: nomor `+62` lolos dari regex `\b` di `ChatScreen`). Kebocoran kredensial membuka pengambilalihan akun dan biaya API pihak ketiga, sedangkan kebocoran PII ke layanan eksternal melanggar UU PDP dan dampaknya tidak dapat ditarik kembali.
2. **Kontrol mana yang gagal atau belum ada, dan bagaimana Anda memprioritaskannya?**  
   Kontrol yang belum ada atau gagal di awal antara lain: penghapusan total `deleteAll()` di `TokenStore`, tidak adanya pembatas `retried` dan `onSessionExpired`, prefill kredensial uji di luar `kDebugMode`, tidak adanya pinning + `network_security_config.xml` + `allowBackup="false"`, kegagalan regex `+62`, terikutnya izin `AD_ID` dari SDK analytics, absennya `FLAG_SECURE`/R8/`--obfuscate`, serta `CacheInterceptor` yang men-cache header `Authorization`. Penanganan diprioritaskan berdasarkan matriks *Likelihood × Impact*: perbaikan akses token/API key & kebocoran PII (M1/M3/M5/M6) didahulukan pada Bagian 3–5 & 7, disusul hardening build/manifest & audit rantai pasok (M7/M8/M2).
3. **Bagian mana dari hasil AI yang Anda tolak setelah verifikasi, dan apa alasannya?**  
   Dua klaim AI pada Bagian 9 saya tolak sebagai *false positive*: AI menyebut `InMemoryCacheStorage` belum memeriksa `entry.isExpired` dan `Dio` masih menerima endpoint `http://`, padahal pemeriksaan langsung pada berkas lengkap membuktikan kedua kontrol sudah ada pada kode saat itu—AI terkecoh oleh potongan *snippet* konteks yang terbatas. Sebaliknya, verifikasi manusia menemukan satu *false negative* yang luput dari AI, yaitu `RetryInterceptor` yang ikut mengulang method non-idempoten `POST`, yang kemudian langsung diperbaiki dan diuji.
4. **Risiko sisa apa yang Anda terima, dan dengan justifikasi apa?**  
   Saya menerima risiko `SEC-009` (`google-services.json` di repositori & fallback debug signing lokal saat `android/key.properties` absen) dengan justifikasi bahwa `google-services.json` hanya memuat pengenal publik klien Android Firebase yang dibatasi *Package Name + SHA-1* di Google Cloud Console (bukan Admin SDK secret atau *keystore*), serta menerima keputusan tidak memblokir perangkat *root* secara keras demi aksesibilitas mahasiswa dengan kompensasi KeyStore & `FLAG_SECURE`. Risiko `SEC-010` (panggilan LLM langsung dari klien & kuota di RAM) dicatat sebagai **Terbuka** agar diselesaikan pada sprint pembuatan backend BFF produksi.

---

## 🖼️ Dokumentasi Screenshots & Batasan Verifikasi

> **Catatan Kejujuran & Batasan Lingkungan Pengujian (Sesuai Ketentuan Tugas Minggu 15):**  
> Pada sesi pengerjaan di lingkungan Windows/CLI saat ini, aplikasi **belum dijalankan pada emulator Android maupun perangkat fisik nyata**, sehingga direktori [`Screenshots/`](./Screenshots) **masih kosong** dan tidak ada tangkapan layar aplikasi, output `adb shell run-as`, maupun eksekusi `integration_test/app_test.dart` pada emulator yang disertakan. Tidak ada bukti pengujian atau tangkapan layar buatan yang dibuat tanpa eksekusi sebenarnya.
>
> **Alternatif Verifikasi Nyata yang Telah Dijalankan & Keterbatasannya:**
> - **Seluruh logika & jalur gagal jaringan diuji lewat kode nyata:** `93/93` pengujian di `flutter test --coverage` (`66.19%` LCOV), mencakup uji jabat tangan HTTPS sungguhan (`HttpServer.bindSecure`) untuk menerima pin utama/cadangan dan menolak sertifikat palsu dengan `HandshakeException`, uji guardrail `+62`/NIK/email, cache `Authorization`/`no-store`, retry idempoten, dan widget test `GoRouter` auth-guard.
> - **Artefak rilis & manifes diaudit langsung:** Build `APK` (`49.1 MB`) & `AAB` (`49.1 MB`) terobfuskasi R8 selesai dikompilasi, seluruh simbol dipisah ke `build/symbols/`, pemeriksaan ZIP `app-release.apk` memverifikasi `0` berkas `.env`/`.jks`/`key.properties`, dan `processReleaseMainManifest/AndroidManifest.xml` memverifikasi `0` izin `AD_ID`/`ACCESS_ADSERVICES_*`.
> - **Keterbatasan alternatif ini:** Unit/widget test memakai `FakeTokenStore` dan `InMemorySecureStorage` serta menangkap `MissingPluginException` pada `ScreenSecurity`, sehingga perilaku enkripsi hardware Android KeyStore/iOS Keychain dan pemblokiran tangkapan layar `FLAG_SECURE` di tingkat OS Android baru dapat dipastikan sepenuhnya melalui uji asap pada emulator/perangkat uji resmi sebelum rilis Play Store.

---

## 📚 Referensi Pendukung

- [OWASP Mobile Top 10 (2024)](https://owasp.org/www-project-mobile-top-10/)
- [OWASP Mobile Application Security (MASVS & MASTG)](https://mas.owasp.org/)
- [Flutter Documentation — Security & Obfuscating Dart Code](https://docs.flutter.dev/deployment/obfuscate)
- [Android Developers — Network Security Configuration](https://developer.android.com/privacy-and-security/security-config)
- [Android Developers — Shrink, Obfuscate, and Optimize Your App (R8)](https://developer.android.com/build/shrink-code)
- [Undang-Undang Nomor 27 Tahun 2022 tentang Pelindungan Data Pribadi (UU PDP)](https://peraturan.bpk.go.id/Details/229798/uu-no-27-tahun-2022)
- [`flutter_secure_storage` Package Documentation](https://pub.dev/packages/flutter_secure_storage)
- [`dio` Package Documentation](https://pub.dev/packages/dio)

---

📌 **Repository:** [244107020090-Mobile-Course](https://github.com/FadhilTaufiqurrachman/244107020090-Mobile-Course)  
👨‍💻 **Mahasiswa:** Fadhil Taufiqurrachman · **NIM:** 244107020090
