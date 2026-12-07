# Release Notes & Alur Distribusi Beta — Campus Notify

**Kandidat Rilis Terbaru:** `v1.1.0+3` (`versionName: 1.1.0`, `versionCode: 3`) — *mencakup integrasi Crashlytics & Analytics*  
**Kandidat Awal (Pra-Telemetry):** `v1.1.0+2` (`versionCode: 2`)  
**Aplikasi:** `campus_notify` (`com.example.campus_notify`)  
**Acuan Commit / Tag:** Branch `feat/week-14-deployment-monitoring` (rencana tag: `v1.1.0+3`)

---

## 1. Alur Rilis dari CI ke Pengujian Internal

1. **Verifikasi Pre-Release (CI Gate):** Memastikan kandidat lolos `flutter pub get`, `dart format --output=none --set-exit-if-changed .`, `flutter analyze --fatal-infos`, dan `flutter test` (`56/56` lulus).
2. **Versioning & Release Candidate:** Menaikkan versi aplikasi dari `1.0.0+1` (Minggu 13) menjadi `1.1.0+2` di `pubspec.yaml` dan mengompilasi artefak **Android App Bundle (`app-release.aab`)**.
3. **Distribusi Terbatas (Internal Testing):** Mengunggah AAB ke track pengujian internal dan mengundang daftar tester terbatas.
4. **Pengumpulan Telemetry (Bagian 5–6):** Memantau crash non-fatal/fatal dan event analitik penggunaan fitur sebelum memutuskan kelanjutan rilis (*Go / Hold / Rollback*).

---

## 2. Pemilihan Track Pengujian & Keterbatasan Layanan

| Opsi Jalur Distribusi | Tujuan & Peruntukan | Keterangan & Keterbatasan |
| :--- | :--- | :--- |
| **Google Play Console — Internal Testing Track** *(Utama jika akun tersedia)* | Distribusi cepat AAB bertanda tangan ke maksimal 100 tester terundang sebelum *Closed/Open Beta*. | Membutuhkan akun Google Play Developer aktif, proses verifikasi identitas/organisasi, serta *upload keystore* yang dikelola aman di luar repositori Git. |
| **Firebase App Distribution** *(Alternatif jika akun Play Console tidak tersedia)* | Distribusi privat APK/AAB langsung kepada tester terundang melalui tautan undangan Firebase + integrasi langsung dengan Firebase Crashlytics. | Terhubung langsung dengan proyek Firebase (`campus-notify-9332`). Jika membagikan AAB melalui Firebase App Distribution, Play Console tetap harus ditautkan untuk konversi AAB->APK; jika tidak terhubung ke Play Console, format distribusi langsung menggunakan **APK release**. |

---

## 3. Perubahan & Batasan Kandidat (`v1.1.0+2` $\rightarrow$ `v1.1.0+3`)

### Perubahan Konfigurasi Rilis & Monitoring
- **v1.1.0+2 (Bagian 3):** Naikkan versi `pubspec.yaml` (`1.0.0+1` $\rightarrow$ `1.1.0+2`), deklarasi eksplisit `<uses-permission android:name="android.permission.INTERNET"/>` di `AndroidManifest.xml`, *signing* kondisional `android/key.properties` di `build.gradle.kts`, dan *masking* log token FCM pada `registerDeviceToken()`.
- **v1.1.0+3 (Bagian 5–6):** Integrasi `firebase_crashlytics` (`^5.4.1`) & `firebase_analytics` (`^12.6.1`), plugin Gradle Crashlytics `3.0.8`, handler `FlutterError.onError` & `PlatformDispatcher.instance.onError`, `TelemetryService` anti-PII, sanitasi log AI (`sanitizeLogForAi`), serta kontrol uji telemetry pada `HomePage`.

### Batasan Kandidat Saat Ini
- Layanan autentikasi dan pengumuman masih menggunakan repositori *mock* lokal (belum terhubung ke backend produksi).
- Kandidat baru diverifikasi melalui pengunduhan artefak, build lokal APK/AAB, analisis statis, dan 63 pengujian otomatis; belum dipasang langsung pada perangkat fisik.
- **Catatan Keamanan:** File `key.properties`, `*.jks`, dan `*.keystore` diblokir oleh `.gitignore` dan tidak pernah disimpan di repositori maupun dicetak ke log.
