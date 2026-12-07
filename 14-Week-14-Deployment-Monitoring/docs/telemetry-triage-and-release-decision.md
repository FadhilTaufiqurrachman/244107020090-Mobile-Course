# Verifikasi Telemetry, Triage & Keputusan Rilis — Campus Notify

**Kandidat Rilis:** `v1.1.0+3` (`versionName: 1.1.0`, `versionCode: 3`)  
**Proyek Firebase:** `campus-notify-9332` (`com.example.campus_notify`)  
**Komponen Uji:** [telemetry_service.dart](file:///d:/Semester%205/Pemrograman%20Mobile/244107020090-Mobile-Course/14-Week-14-Deployment-Monitoring/Lib/campus_notify/lib/core/telemetry_service.dart), [home_page.dart](file:///d:/Semester%205/Pemrograman%20Mobile/244107020090-Mobile-Course/14-Week-14-Deployment-Monitoring/Lib/campus_notify/lib/features/announcements/presentation/pages/home_page.dart), [telemetry_service_test.dart](file:///d:/Semester%205/Pemrograman%20Mobile/244107020090-Mobile-Course/14-Week-14-Deployment-Monitoring/Lib/campus_notify/test/telemetry_service_test.dart)

---

## 1. Checklist Verifikasi Telemetry

| Langkah | Skenario Uji | Bukti / Status Verifikasi | Catatan Keamanan (Anti-PII) |
| :---: | :--- | :--- | :--- |
| 1 | Pemicu event Analytics non-sensitif (`beta_feedback_sent`, `announcement_list_opened`, `announcement_detail_viewed`, `ai_assistant_opened`) | Terverifikasi otomatis via `FakeTelemetrySink` di `test/telemetry_service_test.dart`; siap diuji pada perangkat/emulator Android (`adb` / Firebase DebugView) | Hanya parameter `screen_name`, `source`, `announcement_id`; key PII diblokir oleh `TelemetryService.sanitizeParameters()` |
| 2 | Kirim satu error non-fatal terkontrol (`Uji Error Non-Fatal` di `HomePage`) | Memicu `TelemetryService.recordError(..., fatal: false)` dan mencatat `telemetry_nonfatal_test_sent` | Pesan & `reason` statis tanpa token, email, atau payload pengguna |
| 3 | Uji crash fatal resmi (`Uji Crash Fatal` di `HomePage` dengan dialog konfirmasi) | Memanggil `FirebaseCrashlytics.instance.crash()` hanya setelah konfirmasi tester pada build/perangkat uji | Dibatasi dialog konfirmasi eksplisit agar tidak terpicu tidak sengaja |
| 4 | Pemeriksaan dashboard (event, versi `1.1.0+3`, perangkat, stack trace) | `<Isi setelah verifikasi Firebase Console atau catat keterbatasan tanpa perangkat fisik>` | Pastikan tidak ada kredensial/email muncul di *Crashlytics Keys/Logs* |

---

## 2. Matriks Pemantauan & Triage Sinyal Rilis

| Sinyal Pemantauan | Ambang Evaluasi Sehat (Go) | Sinyal Triage / Investigasi (Hold / Rollback) | Prinsip Rekayasa |
| :--- | :--- | :--- | :--- |
| **Crash-free users / sessions** | $\ge 99.5\%$ pada build uji internal | Turun $< 99.0\%$ atau terdapat crash berulang pada alur utama (`/login`, `/`, `/pengumuman`) | Angka agregat hanyalah sinyal awal, bukan bukti tunggal akar masalah |
| **Issue baru & stack trace** | 0 *fatal issue* pada fungsi produksi | Muncul *fatal stack trace* yang dapat direproduksi di versi `1.1.0+3` | Wajib direproduksi dan dicocokkan baris kode vs *stack trace* sebelum menyimpulkan perbaikan |
| **Analytics Engagement** | Event `beta_feedback_sent` & `announcement_list_opened` tercatat wajar | Penurunan drastis navigasi setelah perubahan tertentu (indikasi UI macet/error tertelan) | Selalu bandingkan dengan laporan *tester* dan log non-fatal |

### Prosedur Penghentian / Rollback Track & Catatan Keputusan

- **Status Keputusan Kandidat Saat Ini:** **HOLD (Menunggu Verifikasi Perangkat Fisik / Beta Tester)** — seluruh gerbang kualitas lokal (`dart format`, `flutter analyze --fatal-infos`, `63/63` unit/widget tests, dan build `APK`/`AAB`) **LULUS**, namun instalasi pada perangkat fisik belum dijalankan karena keterbatasan pengujian perangkat (*build v1.1.0+2 hanya diunduh*).
- **Prosedur jika ditemukan bug berdampak pada alur utama:**
  1. Hentikan perluasan *rollout* di Google Play Internal Testing (`Halt release`) atau nonaktifkan rilis aktif di Firebase App Distribution (`Disable release`).
  2. Catat keputusan rollback secara tertulis:
     - **Alasan & Bukti:** `<Tautan Issue Crashlytics + stack trace + laporan reproduksi>`
     - **Penanggung Jawab (PIC):** `Fadhil Taufiqurrachman`
     - **Versi Perbaikan Target:** `v1.1.1+4` (wajib menaikkan `versionCode` secara monoton)

---

## 3. Contoh Penerapan AI untuk Analisis Log (Dengan Sanitasi PII)

Sebelum log dikirim ke AI untuk mencari hipotesis akar masalah, jalankan melalui `TelemetryService.sanitizeLogForAi(rawLog)`:

- **Log Mentah (Dilarang dikirim ke AI):**  
  `POST https://internal.kampus.local/v1/auth?key=AIzaSecret123 Authorization: Bearer eyJhbGci... user=mahasiswa@kampus.ac.id`
- **Log Tersanitasi (Aman dikirim ke AI):**  
  `POST [REDACTED_URL] Authorization: Bearer [REDACTED_TOKEN] user=[REDACTED_EMAIL]`
- **Format Prompt Verifikasi ke AI:**  
  *"Berdasarkan potongan stack trace tersanitasi berikut, berikan 2 hipotesis akar masalah, bukti baris yang mendukung di log, dan langkah reproduksi. Jangan ubah kode sebelum diverifikasi oleh unit test."*
