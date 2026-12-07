# Laporan Rilis & Evaluasi Beta — Campus Notify (`docs/release-report.md`)

**Aplikasi:** `campus_notify` (`com.example.campus_notify`)  
**Kandidat Rilis Final Minggu 14:** `v1.1.0+3` (`versionName: 1.1.0`, `versionCode: 3`)  
**Kandidat Awal (Pra-Telemetry):** `v1.1.0+2` (`versionCode: 2`)  
**Branch Pengembangan:** `feat/week-14-deployment-monitoring`  
**Tanggal Evaluasi:** 7 Desember 2026  

---

## 1. Ringkasan Kandidat Rilis & Hasil Pemeriksaan Kualitas

| Parameter Kandidat | Nilai / Bukti Terverifikasi |
| :--- | :--- |
| **Versi Aplikasi (`pubspec.yaml`)** | `1.1.0+3` (naik dari `1.0.0+1` Minggu 13 $\rightarrow$ `1.1.0+2` Bagian 3 $\rightarrow$ `1.1.0+3` Bagian 6) |
| **Artefak Android App Bundle (AAB)** | `14-Week-14-Deployment-Monitoring/Lib/campus_notify/build/app/outputs/bundle/release/app-release.aab` (`51.8 MB`) |
| **Artefak Android APK** | `14-Week-14-Deployment-Monitoring/Lib/campus_notify/build/app/outputs/flutter-apk/app-release.apk` (`51.9 MB`) |
| **Format Kode (`dart format`)** | **Lulus** — `Formatted 51 files (0 changed)` |
| **Analisis Statis (`flutter analyze --fatal-infos`)** | **Lulus** — `No issues found!` |
| **Pengujian Otomatis (`flutter test --coverage`)** | **Lulus** — `63/63 passed` (`594 / 1102` baris / `53.9%` mencakup 29 berkas sumber termasuk rute/auth/push yang sebelumnya tidak masuk penyebut LCOV) |

---

## 2. Bukti Distribusi & Keterbatasan Pengujian Perangkat

- **Saluran Distribusi yang Dipilih:** **Firebase App Distribution** (proyek `Campus Notify` / `My Campus Notify`).
- **Status Distribusi Aktual (Jujur & Terverifikasi):**
  - Kandidat rilis **`1.1.0 (2)`** diunggah dan didistribusikan melalui Firebase App Distribution pada `7 Desember 2026, 10:10:23 AM UTC+7` dengan metrik tercatat **`2 Invited`**, **`1 Accepted`**, **`1 Downloaded`**, dan **`0 Feedback`** (bukti pada [`../Screenshots/firebase.jpg`](../Screenshots/firebase.jpg)).
  - Artefak kandidat terbaru **`1.1.0+3`** (dengan integrasi Crashlytics & Analytics) juga telah selesai dikompilasi bersih menjadi `app-release.apk` (`51.9 MB`) dan `app-release.aab` (`51.8 MB`).
  - **Keterbatasan Layanan / Perangkat:** Pengembang **tidak menginstal** build ke perangkat Android fisik dan belum memiliki akun **Google Play Console** berbayar. Oleh karena itu, tangkapan layar instalasi perangkat maupun dashboard Crashlytics/Analytics produksi secara langsung **tidak dibuat/dipalsukan**.
  - Seluruh perilaku integrasi (`beta_feedback_sent`, sanitasi parameter anti-PII, error non-fatal, dialog konfirmasi crash fatal, dan sanitasi log untuk AI) telah diverifikasi melalui `FakeTelemetrySink` pada suite `test/telemetry_service_test.dart` (`7` skenario test lulus) serta kompilasi penuh plugin Gradle `com.google.firebase.crashlytics:3.0.8` pada build release Android.

---

## 3. Konfigurasi Firebase Crashlytics & Analytics Non-Sensitif

1. **Inisialisasi & Global Crash Handlers (`lib/main.dart`):**
   - `FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;`
   - `PlatformDispatcher.instance.onError = (error, stack) { FirebaseCrashlytics.instance.recordError(error, stack, fatal: true); return true; };`
   - `await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(true);`
2. **Telemetry Service & Anti-PII Guardrail (`lib/core/telemetry_service.dart`):**
   - Mencatat event non-sensitif: `beta_feedback_sent`, `announcement_list_opened`, `announcement_detail_viewed`, `ai_assistant_opened`, dan `telemetry_nonfatal_test_sent`.
   - `TelemetryService.sanitizeParameters()` secara otomatis memblokir key sensitif (`email`, `password`, `token`, `api_key`, `nik`, `phone`, `message`, `query`, `nim`, dll.) dan menyaring nilai berpola email, NIK 16 digit, maupun nomor telepon Indonesia.
   - Rincian kamus event terdokumentasi di [`docs/telemetry-analytics-spec.md`](telemetry-analytics-spec.md).

---

## 4. Hasil Uji, Temuan, Dampak, Keputusan, dan Langkah Berikutnya

### Temuan & Dampak Teknis Selama Praktikum Minggu 14
| No | Temuan | Dampak | Status Penanganan |
| :---: | :--- | :--- | :--- |
| 1 | `registerDeviceToken()` di `push_service.dart` sebelumnya mencetak token FCM utuh ke log | Risiko kebocoran kredensial push perangkat di `logcat` | **Diperbaiki** — disamarkan menjadi 12 karakter awal (`maskedToken`) |
| 2 | `AndroidManifest.xml` belum mendeklarasikan izin `INTERNET` secara eksplisit | Ketergantungan pada manifest merging plugin pihak ketiga di build release | **Diperbaiki** — ditambahkan `<uses-permission android:name="android.permission.INTERNET"/>` |
| 3 | `android/app/build.gradle.kts` belum mendukung konfigurasi `key.properties` terpisah | Risiko pengembang menaruh kredensial signing langsung di Gradle | **Diperbaiki** — membaca `android/key.properties` (gitignored) secara kondisional |
| 4 | Belum ada pengujian perangkat fisik & verifikasi dashboard Firebase Console | Sinyal *crash-free users* dan *DebugView* dari perangkat nyata belum terkumpul | **Terbuka** — menjadi syarat mutlak sebelum promosi ke *Closed/Open Beta* |
| 5 | `applicationId` masih `com.example.campus_notify` dengan fallback *debug signing* lokal | Ditolak oleh Google Play Store apabila diunggah langsung ke track publik | **Dicatat** — memerlukan penggantian ID paket & upload keystore produksi |

### Keputusan Rilis Saat Ini
- **Keputusan:** **HOLD (Tahan Perluasan Distribusi Beta / Produksi)**
- **Alasan & Penanggung Jawab:** Meskipun seluruh 63 pengujian otomatis, analisis statis ketat (`--fatal-infos`), dan kompilasi APK/AAB **lulus**, aplikasi belum diinstal dan diuji pada perangkat Android fisik serta belum memiliki sinyal *crash-free sessions* nyata di Firebase Crashlytics.
- **Penanggung Jawab (PIC):** `Fadhil Taufiqurrachman`

### Langkah Berikutnya
1. Menguji `v1.1.0+3` pada minimal 1 perangkat Android / emulator uji dan memverifikasi kemunculan `beta_feedback_sent` serta uji error di **Firebase Console (`campus-notify-9332`)**.
2. Menyiapkan *upload keystore* (`.jks`) yang aman di GitHub Secrets dan mengganti `applicationId` sebelum pengajuan Play Console.
3. Melanjutkan penguatan keamanan aplikasi pada **Minggu 15 (Secure Mobile Development)** — termasuk memperbaiki penghapusan kunci AI di `TokenStore.clear()` dan celah regex `+62` pada `ChatScreen`.

---

## 5. Catatan Penggunaan AI, Sanitasi Log & Cara Verifikasi Saran AI

### Penggunaan AI & Sanitasi Konteks Log
- **Peran AI:** Membantu merancang abstraksi `TelemetrySink`, pola regex sanitasi log, struktur dokumen rilis, serta tinjauan kompatibilitas plugin Gradle `com.google.firebase.crashlytics` (`3.0.8`) dengan AGP `9.1.1`.
- **Pencegahan Kebocoran Konteks (`TelemetryService.sanitizeLogForAi`):**  
  Sebelum log atau *stack trace* dikirim ke AI untuk analisis *triage*, string mentah dibersihkan terlebih dahulu:
  - *Log Mentah:* `POST https://internal.kampus.local/v1/auth?key=AIzaSecret123 Authorization: Bearer eyJhbGci... user=mahasiswa@kampus.ac.id nik=3578012345678901 phone=+6281234567890`
  - *Log Tersanitasi:* `POST [REDACTED_URL] Authorization: Bearer [REDACTED_TOKEN] user=[REDACTED_EMAIL] nik=[REDACTED_NIK] phone=[REDACTED_PHONE]`

### Cara Memverifikasi Saran AI
1. **Verifikasi Kompatibilitas Build & Plugin:** Menguji konfigurasi Gradle AI secara nyata dengan `flutter build apk --release` dan `flutter build appbundle --release` (bukan sekadar membaca saran teks).
2. **Audit Guardrail Privasi:** Memeriksa langsung baris demi baris agar tidak ada pemanggilan `FirebaseAnalytics`/`Crashlytics` yang menerima email, token, atau isi form, serta memverifikasi `.gitignore` tetap memblokir `key.properties` dan `*.jks`.
3. **Gerbang Statis & Formatting:** Menjalankan `dart format --output=none --set-exit-if-changed lib test integration_test` dan `flutter analyze --fatal-infos`.
4. **Pengujian Otomatis Terisolasi:** Menulis dan menjalankan `test/telemetry_service_test.dart` (`63/63` lulus) untuk memastikan filter PII, event non-sensitif, dialog konfirmasi crash, dan `sanitizeLogForAi` berjalan deterministik.
