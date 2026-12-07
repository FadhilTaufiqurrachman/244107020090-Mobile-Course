# Spesifikasi Telemetry, Crashlytics, dan Analytics — Campus Notify

**Aplikasi:** `campus_notify` (`v1.1.0+2`)  
**Proyek Firebase:** `campus-notify-9332` (`com.example.campus_notify`)  
**Komponen Kode:** [telemetry_service.dart](file:///d:/Semester%205/Pemrograman%20Mobile/244107020090-Mobile-Course/14-Week-14-Deployment-Monitoring/Lib/campus_notify/lib/core/telemetry_service.dart), [main.dart](file:///d:/Semester%205/Pemrograman%20Mobile/244107020090-Mobile-Course/14-Week-14-Deployment-Monitoring/Lib/campus_notify/lib/main.dart)

---

## 1. Konfigurasi Firebase Crashlytics & Global Error Handler

Di dalam `main()` setelah `await Firebase.initializeApp()`, seluruh error yang tidak tertangani diarahkan ke **Firebase Crashlytics**:

1. **`FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;`**  
   Menangkap *exception* sinkron pada fase build/layout/rendering widget Flutter.
2. **`PlatformDispatcher.instance.onError = (error, stack) { ... };`**  
   Menangkap *unhandled asynchronous errors* di luar kerangka widget pada *root isolate* dengan `fatal: true`.
3. **Pelaporan Non-Fatal (`TelemetryService.recordError`):**  
   Digunakan untuk mencatat kegagalan pemuatan halaman paginasi atau jaringan kritis tanpa menjatuhkan aplikasi pengguna.
4. **Integrasi Gradle Android:**  
   Plugin `com.google.firebase.crashlytics` (`3.0.8`) dan dependensi `com.google.firebase:firebase-crashlytics` diaktifkan pada `android/settings.gradle.kts` dan `android/app/build.gradle.kts`.

---

## 2. Kamus Event Firebase Analytics (Non-Sensitif)

Seluruh event melewati `TelemetryService.sanitizeParameters()` sebelum dikirim ke `FirebaseAnalytics.instance.logEvent(...)`.

| Nama Event | Pemicu (*Trigger*) | Parameter | Tipe & Contoh Nilai | Tujuan Evaluasi Rilis |
| :--- | :--- | :--- | :--- | :--- |
| `beta_feedback_sent` | Pengguna menekan tombol **Kirim Feedback Beta** di `HomePage` | `screen_name` | `String`: `'home'` | Mengukur partisipasi tester dalam mengirim sinyal umpan balik beta |
| `announcement_list_opened` | Pengguna menekan **Daftar Pengumuman** di `HomePage` | `screen_name` | `String`: `'home'` | Mengukur keterjangkauan (*engagement*) daftar pengumuman |
| `announcement_detail_viewed` | Pengguna membuka detail pengumuman tertentu | `screen_name`, `announcement_id` | `String`: `'home'`, `'99'` | Mengetahui tingkat konsumsi detail pengumuman per ID konten |
| `ai_assistant_opened` | Pengguna membuka **Tanya AI** dari AppBar atau FAB | `screen_name`, `source` | `String`: `'home'`, `'appbar'` / `'fab'` | Mengevaluasi titik masuk (*entry point*) UI yang paling sering dipakai |

---

## 3. Kebijakan Privasi & Guardrail Parameter (Anti-PII)

`TelemetryService` secara otomatis **memblokir dan membuang** setiap parameter yang berpotensi mengandung data pribadi atau kredensial:
- **Daftar Key Terlarang (`_blockedKeys`):** `email`, `password`, `token`, `access_token`, `refresh_token`, `fcm_token`, `api_key`, `ai_api_key`, `nik`, `phone`, `phone_number`, `no_hp`, `message`, `prompt`, `query`, `body`, `content`, `user_id`, `nim`.
- **Deteksi Pola Nilai PII:** Alamat email (`@`), NIK 16 digit (`\b\d{16}\b`), serta nomor telepon Indonesia (`+62` / `62` / `08`).
- **Pembatasan Panjang Karakter Firebase:** Kunci dipotong maksimal `40` karakter dan nilai string maksimal `100` karakter.
