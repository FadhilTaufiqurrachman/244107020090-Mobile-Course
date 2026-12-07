# Risk Register Keamanan — Campus Notify

**Aplikasi:** `campus_notify` (`v1.1.0+3`)  
**Pemilik Risiko:** Fadhil Taufiqurrachman (`244107020090`)  
**Acuan:** [threat-model.md](threat-model.md) & [security-review.md](security-review.md)

---

## 1. Tabel Pelacakan Risiko (*Risk Register*)

| ID Risiko | Kategori OWASP 2024 | Deskripsi Risiko | Risiko Awal | Kontrol / Hardening yang Diterapkan | Risiko Sisa (*Residual*) | Status | Penanggung Jawab & Bukti Verifikasi |
| :---: | :--- | :--- | :---: | :--- | :---: | :---: | :--- |
| `SEC-001` | **M1, M9** | `TokenStore.clear()` menghapus seluruh `FlutterSecureStorage` termasuk `ai_api_key` dan tidak menonaktifkan backup storage. | **Tinggi** | Penghapusan selektif `_accessKey` & `_refreshKey`; `AndroidOptions(migrateWithBackup: false)` & `IOSOptions(first_unlock_this_device)`. | **Rendah** | **Diperbaiki** | Fadhil · `test/security_token_lifecycle_test.dart` |
| `SEC-002` | **M1, M5** | API key Gemini dikirim lewat URL query string (`?key=...`) sehingga berisiko bocor ke log proxy/jaringan. | **Tinggi** | Dipindahkan ke header HTTP `x-goog-api-key` + validasi endpoint wajib HTTPS (`AppConfig`). | **Rendah** | **Diperbaiki** | Fadhil · `test/ai_service_test.dart` |
| `SEC-003` | **M3** | Loop `401` tanpa batas dan UI tetap di rute terproteksi saat refresh token gagal. | **Tinggi** | Flag anti-loop `extra['retried']`, callback `onSessionExpired`, revoke sesi saat logout. | **Rendah** | **Diperbaiki** | Fadhil · `test/security_token_lifecycle_test.dart` |
| `SEC-004` | **M1, M7** | Kredensial demo `LoginPage` tertanam permanen di biner release. | **Sedang** | Praisi dibatasi `kDebugMode` + `enableInteractiveSelection: false` + `FLAG_SECURE`. | **Rendah** | **Diperbaiki** | Fadhil · `login_page.dart` |
| `SEC-005` | **M5, M8** | Tidak ada certificate pinning, `allowBackup`, atau pemblokiran cleartext HTTP di Android. | **Tinggi** | `allowBackup="false"`, `usesCleartextTraffic="false"`, `network_security_config.xml`, Dio `SecurityContext(withTrustedRoots: false)` + backup pin. | **Rendah** | **Diperbaiki** | Fadhil · `test/api_pinning_test.dart` |
| `SEC-006` | **M6** | Nomor telepon `+62` dan email pribadi lolos dari guardrail PII `ChatScreen`. | **Tinggi** | Regex lookbehind non-word untuk `+62`/spasi/strip, blokir email, pembatasan clipboard key AI. | **Rendah** | **Diperbaiki** | Fadhil · `test/chat_screen_test.dart` |
| `SEC-007` | **M6, M8** | Izin `AD_ID` & `ACCESS_ADSERVICES_*` terbawa otomatis oleh library analytics. | **Sedang** | Dihapus di `AndroidManifest.xml` dengan `tools:node="remove"`. | **Sangat Rendah** | **Diperbaiki** | Fadhil · Inspeksi merged manifest release |
| `SEC-008` | **M6, M7** | Retensi cache tanpa batas TTL, log verbose di release, serta kode tanpa R8/obfuscation. | **Sedang** | Penegakan `isExpired` + `maxEntries = 100` + clear on logout; `logDebugEvent(kDebugMode)`; R8 + `--obfuscate --split-debug-info`. | **Rendah** | **Diperbaiki** | Fadhil · `test/network_cache_test.dart` & build APK/AAB |
| `SEC-009` | **M1, M2** | `google-services.json` berada di repositori publik akademik dan fallback *debug signing* lokal saat `key.properties` absen. | **Sedang** | Bukan kunci Admin SDK server; dilindungi pembatasan Package Name + SHA-1 di Google Cloud Console & `key.properties` masuk `.gitignore`. | **Rendah** | **Diterima** *(Sementara)* | Fadhil · Lihat justifikasi pada Bagian 2 |
| `SEC-010` | **M3, M4** | Panggilan LLM & kuota berjalan dari klien (dan backend auth/pengumuman masih *mock*). | **Sedang** | Guardrail input klien + pembatasan kuota harian sementara; validasi input tetap disiapkan untuk backend. | **Sedang** | **Terbuka** | Fadhil · Jadwal migrasi ke backend proxy produksi |

---

## 2. Alasan Eksplisit Penerimaan & Penundaan Risiko

1. **Alasan Penerimaan Risiko `SEC-009` (`Status: Diterima`):**  
   `android/app/google-services.json` hanya berisi pengenal klien publik Firebase Android (*project number, app ID, client API key*) yang secara arsitektur Firebase memang dibundel ke aplikasi klien dan keamanannya ditegakkan oleh aturan *Firebase Security Rules* serta pembatasan *SHA-1 + Package Name* di Google Cloud Console—bukan kunci privat Admin SDK atau *signing keystore*. Sementara itu, fallback *debug signing* di `build.gradle.kts` hanya aktif secara lokal ketika `android/key.properties` tidak tersedia agar proses build uji tetap berjalan tanpa pernah menyimpan *keystore* produksi di Git.
2. **Alasan Penundaan Risiko `SEC-010` (`Status: Terbuka`):**  
   Proyek praktikum `campus_notify` belum memiliki server backend produksi yang di-host (sehingga autentikasi dan daftar pengumuman berjalan melalui *mock repository* dan Gemini API diakses menggunakan kunci uji milik pengguna di `FlutterSecureStorage`). Penutupan penuh risiko ini membutuhkan deployment backend proxy BFF (*Backend-for-Frontend*) di luar ruang lingkup aplikasi klien Flutter.
