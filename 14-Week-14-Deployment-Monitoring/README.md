# Minggu 14 — Deployment dan Monitoring

> Dokumentasi Praktikum Mata Kuliah **Pemrograman Mobile**.

[![Dart](https://img.shields.io/badge/Dart-3.13.2-0175C2?logo=dart&logoColor=white)](https://dart.dev/)
[![Flutter](https://img.shields.io/badge/Flutter-Material%203-02569B?logo=flutter&logoColor=white)](https://flutter.dev/)
[![Firebase Crashlytics](https://img.shields.io/badge/Monitoring-Firebase%20Crashlytics-FFCA28?logo=firebase&logoColor=black)](https://firebase.google.com/docs/crashlytics)
[![Firebase Analytics](https://img.shields.io/badge/Analytics-Non--PII%20Events-F57C00?logo=firebase&logoColor=white)](https://firebase.google.com/docs/analytics)
[![Release Candidate](https://img.shields.io/badge/Release-v1.1.0%2B3-1976D2)](#)
[![Coverage](https://img.shields.io/badge/Coverage-53.9%25%20(29%20files)-yellowgreen)](#)
[![Tests Passing](https://img.shields.io/badge/Tests-63%2F63%20Passing-brightgreen)](#)

## 🧭 Ringkasan

Minggu keempat belas membahas tahapan **Deployment dan Monitoring** pasca-otomasi CI/CD: bagaimana menyiapkan kandidat rilis beta yang terlacakan (*traceable*), mendistribusikannya secara terbatas (*Internal Testing* / *Firebase App Distribution*), mengumpulkan sinyal kesalahan (*crash*) serta analitik penggunaan yang bebas data pribadi, hingga mengambil keputusan rilis berbasis bukti (*Go / Hold / Rollback*).

Melanjutkan aplikasi **Campus Notify** dari Minggu 13, seluruh rangkaian praktikum dari **Bagian 1 hingga Bagian 7** diterapkan secara berurutan:
1. **Alur Rilis Beta & Penyiapan Kandidat (`Bagian 1–3`):** Menaikkan versi aplikasi dari `1.0.0+1` menuju `1.1.0+2` lalu `1.1.0+3`, mendeklarasikan izin jaringan eksplisit (`INTERNET`), menyiapkan mekanisme *release signing* kondisional (`key.properties` terisolasi oleh `.gitignore`), menyamarkan log token FCM, serta membangun paket **AAB** dan **APK** rilis setelah lulus pemeriksaan kualitas;
2. **Distribusi Terbatas & Pelaporan Bukti (`Bagian 4`):** Mendokumentasikan alur **Google Play Internal Testing** dan jalur alternatif privat **Firebase App Distribution** beserta catatan keterbatasan distribusi lokal (artefak diunduh tanpa instalasi ke perangkat fisik);
3. **Pengumpulan Crash & Event Analytics (`Bagian 5`):** Mengintegrasikan `firebase_crashlytics` (`^5.4.1`) dan `firebase_analytics` (`^12.6.1`), plugin Gradle Crashlytics `3.0.8`, penangkap error global (`FlutterError.onError` & `PlatformDispatcher.instance.onError`), serta layanan `TelemetryService` dengan *guardrail* anti-PII;
4. **Verifikasi Telemetry, Triage & Keputusan Rilis (`Bagian 6–7`):** Menyediakan tombol uji telemetry terkontrol (non-fatal dan fatal berkonfirmasi), fitur sanitasi log sebelum dikirim ke AI (`sanitizeLogForAi`), pengujian otomatis (`63/63` lulus), laporan akhir [`docs/release-report.md`](docs/release-report.md), serta refleksi pembelajaran.

---

## 🎯 Tujuan Pembelajaran

Setelah menyelesaikan praktikum ini, saya diharapkan mampu:

1. Menjelaskan alur kandidat rilis dari pipeline CI hingga distribusi pengujian beta;
2. Menyiapkan versi aplikasi (*version name* + *build number*) dan **Android App Bundle (AAB)** untuk pengujian internal;
3. Mengonfigurasi **Firebase Crashlytics** dan **Firebase Analytics** secara aman tanpa mengirim data pribadi (*PII*);
4. Meninjau sinyal rilis (*crash-free rate*, *stack trace*, event analitik) dan menentukan tindak lanjut (*Go / Hold / Rollback*) berdasarkan bukti;
5. Menggunakan AI secara bertanggung jawab saat menganalisis log dengan menyamarkan konteks sensitif terlebih dahulu.

---

## 🧰 Teknologi dan Tools

| Komponen | Penggunaan |
| :--- | :--- |
| **Dart (3.13.2) & Flutter** | Pengembangan aplikasi `campus_notify` dengan Material 3 dan Clean Architecture |
| **Firebase Crashlytics (`^5.4.1`) & Gradle Plugin (`3.0.8`)** | Pelaporan *fatal crash* (`FlutterError.onError`, `PlatformDispatcher.onError`) dan *non-fatal error* |
| **Firebase Analytics (`^12.6.1`)** | Pencatatan event penggunaan fitur yang bersifat non-sensitif (*non-PII*) |
| **TelemetryService (`lib/core/telemetry_service.dart`)** | Abstraksi sink *offline-testable*, filter parameter anti-PII, dan sanitasi log untuk AI |
| **Android App Bundle (`app-release.aab`) & APK (`app-release.apk`)** | Artefak distribusi kandidat rilis `v1.1.0+3` untuk Play Console Internal Testing / Firebase App Distribution |
| **Riverpod (`^3.4.3`) & GoRouter (`^18.0.2`)** | Injeksi dependensi `telemetryServiceProvider` dan proteksi rute aplikasi |
| **Flutter Test (`flutter_test`)** | Eksekusi 63 skenario automated tests (unit, widget, regresi, & telemetry privacy tests) |
| **Android Gradle Plugin (`9.1.1`) & Java JDK 17** | Kompilasi rilis Android dengan *conditional keystore signing* (`key.properties`) |

---

## 📂 Struktur Folder

```text
14-Week-14-Deployment-Monitoring/
├── README.md                                          # Laporan komprehensif praktikum Minggu 14 (Bagian 1–7)
├── docs/
│   ├── release-notes.md                               # Catatan perubahan & batasan kandidat v1.1.0+2 -> v1.1.0+3
│   ├── internal-testing-report.md                     # Bukti distribusi terbatas, template tester, & alur uji
│   ├── telemetry-analytics-spec.md                    # Spesifikasi Crashlytics & kamus event Analytics anti-PII
│   ├── telemetry-triage-and-release-decision.md       # Matriks triage sinyal rilis, prosedur rollback, & AI log
│   └── release-report.md                              # Laporan rilis final (Tugas #4 Bagian 7)
├── Screenshots/
│   └── firebase.jpg                                   # Bukti distribusi rilis 1.1.0 (2) di Firebase App Distribution
└── Lib/
    └── campus_notify/                                 # Basis kode Campus Notify v1.1.0+3
        ├── pubspec.yaml                               # Versi 1.1.0+3 + firebase_crashlytics & firebase_analytics
        ├── android/
        │   ├── settings.gradle.kts                    # Plugin com.google.firebase.crashlytics v3.0.8
        │   └── app/
        │       ├── build.gradle.kts                   # Release signing kondisional key.properties + Crashlytics
        │       ├── google-services.json               # Konfigurasi Firebase proyek campus-notify-9332
        │       └── src/main/AndroidManifest.xml       # Deklarasi eksplisit permission INTERNET
        ├── lib/
        │   ├── main.dart                              # Global FlutterError & PlatformDispatcher Crashlytics handler
        │   ├── core/
        │   │   └── telemetry_service.dart             # TelemetrySink, anti-PII sanitizer, & sanitizeLogForAi
        │   ├── messaging/
        │   │   └── push_service.dart                  # Perbaikan keamanan: masking token FCM pada log
        │   └── features/announcements/presentation/pages/
        │       ├── home_page.dart                     # Trigger beta_feedback_sent & kontrol uji telemetry
        │       └── paginated_announcements_page.dart  # Pelaporan error non-fatal saat gagal muat halaman
        ├── test/
        │   └── telemetry_service_test.dart            # 7 unit & widget tests untuk TelemetryService & HomePage
        └── coverage/
            └── lcov.info                              # Laporan cakupan LCOV terbaru (594/1102 = 53.9%, 29 file)
```

---

## 🚀 Cara Menjalankan

### Persyaratan

- Flutter SDK (`>= 3.47.0`) dan Dart SDK (`^3.13.2`);
- Java JDK 17 dan Android SDK untuk kompilasi APK/AAB;
- Proyek Firebase Android (`campus-notify-9332`, `android/app/google-services.json` sudah tersedia).

### Verifikasi Lokal & Build Kandidat Rilis

```bash
# 1. Pindah ke direktori proyek
cd "14-Week-14-Deployment-Monitoring/Lib/campus_notify"

# 2. Pasang dependencies
flutter pub get

# 3. Verifikasi pemformatan berkas sumber & test
dart format --output=none --set-exit-if-changed lib test integration_test

# 4. Analisis statis ketat (warning/info dianggap gagal)
flutter analyze --fatal-infos

# 5. Jalankan seluruh 63 pengujian otomatis beserta cakupan LCOV
flutter test --coverage

# 6. Bangun paket distribusi rilis APK dan AAB
flutter build apk --release
flutter build appbundle --release
```

---

## 🏛️ Bagian 1–2: Alur Rilis Beta, Track Pengujian, dan Monitoring

### 1. Dari CI ke Rilis Beta

```mermaid
flowchart LR
    A["1. CI Lulus (Format, Analyze, Test)"] --> B["2. Naikkan Build Number & Build AAB/APK"]
    B --> C["3. Distribusi Internal (Play Console / Firebase App Distribution)"]
    C --> D["4. Pantau Crashlytics & Event Analytics Non-PII"]
    D --> E{"5. Triage & Reproduksi"}
    E -->|"Stabil / Bebas Blocker"| F["Lanjutkan / Perluas Beta"]
    E -->|"Temuan Kritis"| G["Hold / Rollback Track & Rilis Perbaikan"]
```

Setiap kandidat rilis yang keluar dari pipeline CI tidak langsung dilempar ke pengguna publik. Kandidat melewati tahap distribusi terbatas terlebih dahulu agar setiap perubahan dapat ditelusuri (*commit* + *versionCode*), dipantau sinyal stabilitasnya melalui telemetri, dan dihentikan seketika bila muncul regresi pada alur utama.

### 2. Perbandingan Track Pengujian & Jalur Alternatif

| Jalur Distribusi | Peruntukan Utama | Kelebihan & Keterbatasan |
| :--- | :--- | :--- |
| **Google Play Console — Internal Testing** | Uji cepat *Android App Bundle (AAB)* ke maksimal 100 tester terundang sebelum *Closed/Open Beta*. | Mendukung konversi AAB otomatis via Dynamic Delivery, namun memerlukan akun Developer Google Play, *upload keystore* produksi, serta `applicationId` non-`com.example`. |
| **Firebase App Distribution** *(Jalur Alternatif)* | Distribusi privat *APK* (atau AAB jika ditautkan ke Play Console) kepada daftar tester melalui undangan email. | Gratis dan langsung terhubung dengan proyek Firebase `campus-notify-9332`; distribusi AAB tetap mensyaratkan penautan akun Play Console, sehingga untuk distribusi mandiri digunakan format **APK release**. |

---

## 📦 Bagian 3–4: Penyiapan Kandidat Rilis & Distribusi Pengujian Internal

### 1. Manajemen Versi, Keamanan Log & Konfigurasi Release

1. **Penomoran Versi & Build (`pubspec.yaml`):**  
   Versi dinaikkan secara bertahap dari baseline Minggu 13 (`1.0.0+1`) menjadi **`1.1.0+2`** pada Bagian 3 (penyiapan awal kandidat) dan **`1.1.0+3`** pada Bagian 6 (kandidat final dengan integrasi penuh Crashlytics & Analytics). Kenaikan *build number* (`+2` $\rightarrow$ `+3`) wajib dilakukan monoton agar setiap unggahan dapat dibedakan pada track distribusi dan dashboard Crashlytics.
2. **Keamanan Signing & Kredensial (`android/app/build.gradle.kts`):**  
   Konfigurasi Gradle membaca berkas `android/key.properties` secara kondisional apabila tersedia secara lokal/CI (`signingConfigs.create("release")`), dan jatuh ke *debug signing* khusus pengujian lokal bila file tersebut belum dibuat. Berkas `key.properties`, `*.jks`, dan `*.keystore` diblokir oleh `android/.gitignore` agar tidak pernah masuk ke repositori Git maupun tercetak ke log.
3. **Penguatan Manifes & Penyamaran Log (`AndroidManifest.xml` & `push_service.dart`):**
   - Menambahkan `<uses-permission android:name="android.permission.INTERNET"/>` secara eksplisit di `AndroidManifest.xml`.
   - Memperbaiki temuan audit Minggu 13 pada `registerDeviceToken()` di `lib/messaging/push_service.dart` dengan menyamarkan token FCM menjadi `12` karakter awal (`maskedToken`) agar tidak membocorkan token penuh ke log sistem.

### 2. Hasil Verifikasi & Build Artefak Lokal (`v1.1.0+3`)

```text
dart format --output=none --set-exit-if-changed lib test integration_test
# Output: Formatted 51 files (0 changed) in 0.93 seconds.

flutter analyze --fatal-infos
# Output: Analyzing campus_notify... No issues found!

flutter test --coverage
# Output: 00:06 +63: All tests passed!
# LCOV: 594 / 1102 lines (53.9%, meliputi 29 berkas sumber)

flutter build apk --release
# Output: √ Built build\app\outputs\flutter-apk\app-release.apk (51.9MB)

flutter build appbundle --release
# Output: √ Built build\app\outputs\bundle\release\app-release.aab (51.8MB)
```

### 3. Pelaksanaan Distribusi Internal & Keterbatasan (Bagian 4)

- Catatan rilis, daftar peran tester, serta checklist skenario alur utama (`Login` $\rightarrow$ `Home` $\rightarrow$ `Daftar Pengumuman` $\rightarrow$ `Tanya AI` $\rightarrow$ `Logout`) disiapkan pada [`docs/internal-testing-report.md`](docs/internal-testing-report.md).
- **Bukti Distribusi Privat (`Firebase App Distribution`):** Kandidat rilis **`1.1.0 (2)`** telah diunggah dan didistribusikan melalui **Firebase App Distribution** pada proyek **Campus Notify** tanggal `7 Desember 2026, 10:10:23 AM UTC+7` dengan catatan **`2 Invited`**, **`1 Accepted`**, **`1 Downloaded`**, dan **`0 Feedback`** (terlihat pada [`Screenshots/firebase.jpg`](./Screenshots/firebase.jpg)).
- **Keterbatasan yang Didokumentasikan Secara Jujur:** Pada praktikum ini, distribusi berhenti pada tahap pengunduhan artefak oleh tester (**`Downloaded: 1`**) dan **tidak diinstal pada perangkat Android fisik** (serta belum menggunakan akun Google Play Console berbayar). Sesuai ketentuan integritas praktikum, tidak ada tangkapan layar instalasi perangkat maupun bukti dashboard Crashlytics/Analytics live yang dibuat-buat.

---

## 📊 Bagian 5–6: Integrasi Crashlytics, Event Analytics, Triage & Sanitasi Log AI

### 1. Penanganan Error Global (`lib/main.dart`)

Setelah `await Firebase.initializeApp()`, seluruh pengecualian yang tidak tertangani diikat ke Firebase Crashlytics dengan mengimpor `dart:ui` (`PlatformDispatcher`):

```dart
FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
PlatformDispatcher.instance.onError = (error, stack) {
  FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
  return true;
};

await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(true);
```

Pada sisi Android, plugin `com.google.firebase.crashlytics` versi `3.0.8` diaktifkan pada [`android/settings.gradle.kts`](Lib/campus_notify/android/settings.gradle.kts#L25) dan [`android/app/build.gradle.kts`](Lib/campus_notify/android/app/build.gradle.kts#L73).

### 2. Kamus Event Analytics Non-Sensitif & Anti-PII Guardrail

Seluruh pencatatan event dan error dibungkus oleh [`TelemetryService`](Lib/campus_notify/lib/core/telemetry_service.dart) yang menyaring parameter melalui `sanitizeParameters()` (memblokir key seperti `email`, `password`, `token`, `api_key`, `nik`, `phone`, `nim`, `query`, serta pola nilai email/NIK/telepon):

| Nama Event | Pemicu | Parameter Aman | Tujuan Evaluasi |
| :--- | :--- | :--- | :--- |
| `beta_feedback_sent` | Tombol **Kirim Feedback Beta** di `HomePage` | `screen_name: 'home'` | Mengukur keterlibatan pengiriman sinyal umpan balik beta |
| `announcement_list_opened` | Tombol **Daftar Pengumuman** di `HomePage` | `screen_name: 'home'` | Memantau penggunaan daftar pengumuman berpaginasi |
| `announcement_detail_viewed` | Buka **Cek Pengumuman BEM** | `screen_name: 'home'`, `announcement_id: '99'` | Mengetahui pengumuman yang paling sering dibuka |
| `ai_assistant_opened` | Tombol **Tanya AI** (AppBar / FAB) | `screen_name: 'home'`, `source` | Mengevaluasi titik masuk (*entry point*) asisten AI |
| `telemetry_nonfatal_test_sent` | Tombol **Uji Error Non-Fatal** di `HomePage` | `screen_name: 'home'` | Menandai eksekusi simulasi error non-fatal pada build uji |

Spesifikasi lengkap beserta kebijakan privasi tersimpan di [`docs/telemetry-analytics-spec.md`](docs/telemetry-analytics-spec.md).

### 3. Verifikasi Telemetry, Triage Sinyal & Sanitasi Log AI (`Bagian 6`)

1. **Kontrol Uji Telemetry (`HomePage`):**  
   Menambahkan kartu **"Uji Telemetry (Khusus Build Uji)"** dengan tombol **Uji Error Non-Fatal** (`recordError(..., fatal: false)`) serta **Uji Crash Fatal** yang dilindungi dialog konfirmasi (`Konfirmasi Uji Crash Fatal`) sebelum memanggil `FirebaseCrashlytics.instance.crash()`.
2. **Keputusan Rilis & Prosedur Rollback (`docs/telemetry-triage-and-release-decision.md`):**  
   Menetapkan status kandidat saat ini sebagai **HOLD** karena meskipun seluruh gerbang kualitas lokal lulus (`63/63` tests, 0 lint issues, build APK & AAB sukses), bukti *crash-free sessions* pada perangkat fisik belum dikumpulkan. Jika kelak ditemukan bug berdampak pada alur utama, distribusi dihentikan di track console dan versi perbaikan dinaikkan (`v1.1.1+4`).
3. **Sanitasi Log Sebelum Analisis AI (`TelemetryService.sanitizeLogForAi`):**  
   Menyediakan fungsi pembersih log otomatis yang mengganti URL privat, *Bearer token*, parameter `?key=...`, email, NIK 16 digit, dan nomor telepon (`+62`/`08`) menjadi placeholder `[REDACTED_*]` sebelum potongan *stack trace* diberikan ke AI untuk mencari hipotesis dan langkah reproduksi.
4. **Pengujian Otomatis (`test/telemetry_service_test.dart`):**  
   Menambahkan 7 unit & widget tests menggunakan `FakeTelemetrySink` yang memverifikasi pencatatan `beta_feedback_sent`, penyaringan parameter PII, pelaporan error non-fatal, fungsi `sanitizeLogForAi`, tombol non-fatal, serta dialog konfirmasi crash fatal.

---

## 🏆 Bagian 7: Tugas, Refleksi, dan Evaluasi

### 📌 Ringkasan Pemenuhan Tugas Praktikum

| Butir Tugas | Status | Bukti & Lokasi Implementasi |
| :--- | :---: | :--- |
| **1. Siapkan kandidat beta dengan versi/build number, commit, AAB, dan hasil pemeriksaan yang tercatat.** | ✅ **Selesai** | Versi `1.1.0+3` di [`pubspec.yaml`](Lib/campus_notify/pubspec.yaml), AAB (`51.8 MB`) & APK (`51.9 MB`) terbangun bersih, hasil `dart format`, `flutter analyze --fatal-infos`, dan `63/63` test tercatat di [`docs/release-notes.md`](docs/release-notes.md) & [`docs/release-report.md`](docs/release-report.md). |
| **2. Distribusikan ke Internal testing atau Firebase App Distribution dan uji pada perangkat.** | ⚠️ **Didokumentasikan dengan Bukti & Keterbatasan** | Rilis `1.1.0 (2)` diunggah ke **Firebase App Distribution** (`2 Invited`, `1 Accepted`, `1 Downloaded`, [`Screenshots/firebase.jpg`](./Screenshots/firebase.jpg)); seluruh catatan & keterbatasan tanpa instalasi perangkat fisik terdokumentasi jujur di [`docs/internal-testing-report.md`](docs/internal-testing-report.md). |
| **3. Konfigurasikan Crashlytics serta satu event Analytics non-sensitif; verifikasi pada dashboard.** | ✅ **Terintegrasi & Diuji Offline** | `FlutterError.onError`, `PlatformDispatcher.onError`, plugin Gradle Crashlytics `3.0.8`, serta event `beta_feedback_sent` terpasang di [`main.dart`](Lib/campus_notify/lib/main.dart) & [`telemetry_service.dart`](Lib/campus_notify/lib/core/telemetry_service.dart); terverifikasi via `test/telemetry_service_test.dart` (dashboard live dicatat sebagai batasan tanpa perangkat). |
| **4. Buat `docs/release-report.md` yang berisi bukti distribusi, hasil uji, temuan, dampak, keputusan, dan langkah berikutnya.** | ✅ **Selesai** | Disusun lengkap, jujur, dan terstruktur pada [`docs/release-report.md`](docs/release-report.md). |
| **5. Catat penggunaan AI, konteks log yang disamarkan, dan cara memverifikasi saran AI.** | ✅ **Selesai** | Didokumentasikan pada [`docs/release-report.md`](docs/release-report.md) & [`docs/telemetry-triage-and-release-decision.md`](docs/telemetry-triage-and-release-decision.md), disertai implementasi nyata `TelemetryService.sanitizeLogForAi`. |

---

## 💭 Refleksi Pembelajaran

### 1. Bukti apa yang diperlukan sebelum memperluas distribusi beta?
> **Jawaban:**  
> Sebelum memperluas distribusi dari kalangan internal ke beta tertutup/terbuka, diperlukan kombinasi bukti objektif lintas teknik dan pengalaman nyata:
> 1. **Keterlacakan Artefak & Gerbang CI Hijau:** Nomor *commit* / *tag* Git yang pasti, kenaikan `versionCode` yang monoton (`1.1.0+3`), serta bukti lulus `dart format`, `flutter analyze --fatal-infos`, dan seluruh suite tes (`63/63`).
> 2. **Bukti Stabilitas Telemetry Nyata:** Persentase *crash-free users/sessions* yang sehat ($\ge 99.5\%$) pada build uji yang terpasang di perangkat nyata, serta konfirmasi bahwa *fatal crash* pada alur inti (`/login`, `/`, `/pengumuman`, `/chat`) bernilai nol.
> 3. **Uji Alur Utama oleh Tester & Verifikasi Konfigurasi Rilis:** Catatan reproduksi tester lintas variasi OS/layar tanpa temuan *blocker*, izin `AndroidManifest.xml` yang sesuai, dan verifikasi *release signing* (bukan *debug key*) sebelum menyentuh track produksi.

### 2. Bagaimana Anda memutuskan untuk menahan atau melanjutkan rilis?
> **Jawaban:**  
> Keputusan **Go**, **Hold**, atau **Rollback** diambil berbasis bukti dampak terhadap alur utama pengguna dan reproduksi teknis, bukan sekadar asumsi angka tunggal:
> - **Lanjutkan (*Go*):** Jika *crash-free rate* stabil tinggi, seluruh event analitik utama tercatat wajar, tidak ada laporan *blocker* dari tester, dan tidak ada *stack trace* baru yang merusak fungsi inti.
> - **Tahan atau Rollback (*Hold / Rollback*):** Jika ditemukan kegagalan pada alur inti (seperti gagal login, daftar pengumuman kosong akibat error jaringan tertelan, atau *crash* berulang pada satu versi Android tertentu), atau bila verifikasi perangkat fisik belum dilakukan sama sekali seperti kondisi kandidat saat ini (**HOLD**). Saat menahan/rollback, pengembang menghentikan perluasan *rollout* di console, mencatat bukti *stack trace*, menetapkan PIC, dan menaikkan `versionCode` untuk build perbaikan.

### 3. Data apa yang tidak perlu dikirim ke layanan monitoring?
> **Jawaban:**  
> Layanan *monitoring* (Crashlytics dan Analytics) **tidak boleh** menerima data pribadi pengguna (*Personally Identifiable Information / PII*), rahasia autentikasi, maupun isi konten sensitif:
> 1. **Kredensial & Rahasia Keamanan:** Kata sandi, *access/refresh token*, token FCM lengkap, kunci API (`ai_api_key`), dan informasi *keystore*.
> 2. **Identitas Pribadi (UU PDP):** Nama lengkap, alamat email kampus/pribadi, NIM, NIK 16 digit, dan nomor telepon (`+62`/`08`).
> 3. **Muatan Mentah Formulir & Percakapan AI:** Teks bebas yang diketik pengguna pada kolom login, pencarian, maupun *prompt* di layar **Tanya AI**.  
> Sebagai gantinya, Analytics hanya perlu menerima metadata aksi yang ringkas dan anonim seperti `screen_name`, `source`, atau `announcement_id`.

---

## 🖼️ Dokumentasi Screenshots

Tangkapan layar bukti distribusi rilis internal pada **Firebase App Distribution** yang tersimpan di folder `Screenshots/` dicantumkan pada tabel di bawah:

| Nama Tampilan / Pengujian | Tangkapan Layar |
| :--- | :--- |
| **Distribusi Rilis Beta di Firebase App Distribution (`v1.1.0 (2)`)**<br>Menampilkan halaman *Releases* proyek **Campus Notify** (`7 Desember 2026, 10:10:23 AM UTC+7`) dengan metrik `Invited: 2`, `Accepted: 1`, `Downloaded: 1`, dan `Feedback: 0` (build diunduh oleh tester tanpa instalasi pada perangkat fisik). | ![Firebase App Distribution Release](./Screenshots/firebase.jpg) |

> [!NOTE]
> Sesuai prinsip integritas praktikum pada **Bagian 7**, tidak disertakan tangkapan layar instalasi perangkat fisik ataupun dashboard Crashlytics/Analytics live karena build hanya diunduh dan belum dijalankan di perangkat uji nyata. Bukti lokal lainnya diverifikasi melalui `dart format`, `flutter analyze --fatal-infos`, `flutter test --coverage` (`63/63`), serta kompilasi `app-release.apk` / `app-release.aab` pada [`docs/release-report.md`](docs/release-report.md).

---

## 📚 Referensi Pendukung

* [Slide Minggu 14: Deployment dan Monitoring (Indonesia)](https://jti-polinema.github.io/flutter-codelab/14-minggu-14-deployment-monitoring/)
* [Flutter: Build and release an Android app](https://docs.flutter.dev/deployment/android)
* [Google Play: Internal testing](https://support.google.com/googleplay/android-developer/answer/9845334)
* [Firebase Crashlytics for Flutter](https://firebase.google.com/docs/crashlytics/get-started?platform=flutter)
* [Firebase Analytics for Flutter](https://firebase.google.com/docs/analytics/get-started?platform=flutter)
* [Firebase App Distribution](https://firebase.google.com/docs/app-distribution/android/distribute-console)

---

📌 **Repository:** [244107020090-Mobile-Course](https://github.com/FadhilTaufiqurrachman/244107020090-Mobile-Course)

👨‍💻 **Mahasiswa:** Fadhil Taufiqurrachman · **NIM:** 244107020090
