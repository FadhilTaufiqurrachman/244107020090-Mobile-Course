# Mini Project / Industry Challenge — Security Review Aplikasi Kampus (`Campus Notify`)

**Skenario Kasus:** Rilis Produksi **Aplikasi Portal Pengumuman & Asisten AI Kampus (`Campus Notify`)** berbasis Flutter untuk ekosistem mahasiswa (autentikasi akun kampus, pembacaan pengumuman publik, notifikasi push *deep-link*, serta fitur tanya-jawab AI akademik).  
**Penyusun:** Fadhil Taufiqurrachman (`244107020090`)  
**Cakupan:** Bagian 11 (*Mini Project / Industry Challenge*) — [Minggu 15: Secure Mobile Development](../README.md)

---

## 1. Konteks Arsitektur & Lingkup Keputusan

Dalam skenario kerja nyata di tim mobile kampus, rilis aplikasi harus menyeimbangkan tiga tuntutan sekaligus: perlindungan data mahasiswa sesuai **UU No. 27 Tahun 2022 (UU PDP)**, kelancaran pemakaian harian oleh ribuan mahasiswa dengan perangkat beragam (*usability*), serta tenggat rilis akademik satu sprint (*schedule*). Dokumen ini merangkum keputusan arsitektur keamanan yang diambil beserta justifikasi teknis dan batasannya, bukan sekadar daftar saran umum.

---

## 2. Identifikasi 3 Aset Paling Kritis & Ancaman Relevan

| No | Aset Kritis | Lokasi / Komponen di `campus_notify` | Kategori OWASP Mobile 2024 | Ancaman & Skenario Serangan Nyata | Dampak Bisnis & Teknis |
| :---: | :--- | :--- | :---: | :--- | :--- |
| **1** | **Token Sesi Autentikasi Mahasiswa** (`access_token`, `refresh_token`) | `TokenStore` (`token_store.dart`), `AuthNotifier`, `buildApiClient()` (`api_client.dart`) | **M1, M3, M5, M9** | **MitM di Wi-Fi publik kampus** menggunakan CA proxy asing; ekstraksi berkas via *ADB/cloud backup*; atau *loop* `401`/desinkronisasi sesi ketika token kedaluwarsa gagal diperbarui. | Pengambilalihan sesi mahasiswa tanpa kata sandi, akses ke rute terproteksi, dan beban berlebih (*retry storm*) ke server autentikasi. |
| **2** | **Kunci API Layanan AI (`ai_api_key`) & Kuota LLM** | `AiService` (`ai_service.dart`), `ChatScreen` (`chat_screen.dart`) | **M1, M2, M7** | Kebocoran kunci API melalui **query string URL** (`?key=...`) pada log proxy/router jaringan; ekstraksi rahasia apabila di-*hardcode* atau diletakkan di `--dart-define`; serta kehilangan kunci AI akibat pemanggilan `deleteAll()` saat logout. | Penyalahgunaan kuota LLM pihak ketiga dengan biaya tidak terduga serta kegagalan fungsi fitur asisten belajar mahasiswa. |
| **3** | **Data Pribadi Mahasiswa & Konteks Percakapan Akademik** (NIK, Nomor HP `+62`/08, Email, Token FCM, Log Diagnostik) | `ChatScreen._detectSensitiveData`, `TelemetryService`, `secure_logger.dart`, `InMemoryCacheStorage`, `AndroidManifest.xml` | **M6, M4** *(serta UU PDP)* | Mahasiswa tidak sengaja menempelkan NIK/email/nomor `+62` ke prompt AI eksternal; kebocoran token/PII melalui `debugPrint` di logcat, pratinjau task switcher / tangkapan layar, clipboard, sisa cache antar-pengguna, atau izin pelacakan iklan `AD_ID` yang terbawa SDK analytics. | Pelanggaran kepatuhan **UU PDP**, penyalahgunaan PII mahasiswa oleh pihak eksternal yang tidak dapat ditarik kembali (*irreversible breach*), dan penolakan *Data Safety* Play Store. |

---

## 3. Keputusan Kontrol: 2 Kontrol Wajib vs. 2 Risiko yang Secara Sadar Diterima

### A. Dua Kontrol yang Wajib Diterapkan Sebelum Rilis (*Non-Negotiable*)

1. **Kontrol Wajib #1 — Penyimpanan Kredensial Berbasis Perangkat Keras + Transport TLS Ketat (`Certificate Pinning` dengan Backup Pin & Blokir HTTP/Backup)**
   - **Implementasi Teknis:** Memisahkan siklus hidup token ke `TokenStore` berbasis `FlutterSecureStorage` (`AndroidOptions(resetOnError: true, migrateWithBackup: false)` & `IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device)`) dengan penghapusan selektif `clear()`, memindahkan kunci AI ke HTTP header `x-goog-api-key` wajib HTTPS (`AppConfig`), mematikan `allowBackup="false"` dan `usesCleartextTraffic="false"` di `AndroidManifest.xml`, serta memberlakukan `buildPinnedDio` (`SecurityContext(withTrustedRoots: false)`) yang memuat sertifikat utama + cadangan (`api_ca.pem` & `api_ca_backup.pem`).
   - **Justifikasi Pemilihan:** Kerentanan pada penyimpanan kredensial atau transportasi jaringan memungkinkan penyerang mencuri sesi secara diam-diam di jaringan Wi-Fi terbuka atau melalui ekstraksi cadangan perangkat—dua risiko dengan dampak tertinggi yang tidak dapat ditambal cepat dari sisi backend tanpa menumbangkan seluruh sesi klien. Penyertaan **backup pin** diwajibkan sejak awal agar rotasi sertifikat server tidak memutus akses pengguna (*app lockout*).

2. **Kontrol Wajib #2 — Minimasi Data, Sanitasi PII Berlapis, dan Pembatasan Kebocoran Sekunder (Log, Layar, Clipboard, Izin)**
   - **Implementasi Teknis:** Memperbaiki regex *guardrail* di `ChatScreen` agar menangkap nomor `+62` (dengan *lookbehind* non-word, spasi/strip) serta alamat email; menonaktifkan izin transitif `AD_ID`/`ACCESS_ADSERVICES_*` menggunakan `tools:node="remove"`; mengaktifkan `FLAG_SECURE` Android via `ScreenSecurity` hanya pada layar sensitif (`LoginPage`, `ChatScreen`) dan `enableInteractiveSelection: false` pada kolom kata sandi/API key; membatasi log lewat `logDebugEvent` (`kDebugMode` + `TelemetryService.sanitizeLogForAi`); serta menegakkan TTL/kapasitas `InMemoryCacheStorage` + pembersihan cache saat logout.
   - **Justifikasi Pemilihan:** Menurut **UU No. 27 Tahun 2022 (UU PDP)**, data pribadi yang telanjur terkirim ke API LLM pihak ketiga atau tercatat di log/analytics eksternal tidak dapat dihapus sepihak oleh pengembang aplikasi. Menegakkan kontrol *privacy-by-design* di klien juga membebaskan tim dari pemeliharaan aturan penghapusan izin ad-hoc pada setiap rilis Play Store.

### B. Dua Risiko yang Secara Sadar Diterima (*Consciously Accepted Risks*)

1. **Risiko Diterima #1 — Tidak Menerapkan Pemblokiran Keras Perangkat *Root* / *Custom ROM* (*Hard Root Detection*)**
   - **Pernyataan Risiko:** Pada perangkat yang di-*root* dengan hak akses sistem penuh atau *instrumentation framework* (misalnya Frida), penyerang lokal yang menguasai perangkat fisik tetap berpotensi membaca memori runtime proses aplikasi.
   - **Justifikasi Penerimaan Risiko:** Di lingkungan mahasiswa teknik informatika, persentase pengguna Android dengan *custom ROM* atau *root* untuk keperluan kuliah/riset tergolong signifikan. Mekanisme *root check* agresif di klien mudah memicu *false positive* (mengunci mahasiswa sah saat jadwal kuliah atau pengumuman penting), relatif mudah dilewati oleh skrip *bypass* standar, dan menambah beban pemeliharaan tiap pembaruan OS tanpa memberi jaminan mutlak.
   - **Kontrol Kompensasi & Batas Validitas:** Tidak menyimpan data rahasia dalam bentuk teks biasa (`SharedPreferences` bersih, hanya KeyStore `migrateWithBackup: false`), menerapkan `FLAG_SECURE` di layar autentikasi & AI chat, serta mengandalkan validasi token berumur pendek dan otorisasi penuh di server. *Batas tinjau ulang:* Keputusan ini harus dicabut dan diganti dengan *Play Integrity API* berbasis verifikasi server apabila aplikasi dikembangkan untuk menampung **pembayaran UKT** atau **dokumen nilai/ijazah resmi**.

2. **Risiko Diterima #2 — Konfigurasi Klien `google-services.json` Publik & Eksekusi Kunci AI Uji dari Klien Sebelum Layanan BFF (*Backend-for-Frontend*) Tersedia**
   - **Pernyataan Risiko:** `android/app/google-services.json` ikut dikemas di repositori & biner APK, sedangkan fitur Chat AI uji masih memanggil endpoint Gemini menggunakan kunci pengguna yang disimpan di `FlutterSecureStorage` dengan pembatas kuota di RAM widget (`SEC-009` & `SEC-010`).
   - **Justifikasi Penerimaan Risiko:** Secara arsitektural, `google-services.json` hanya memuat pengenal proyek publik Android Firebase (*App ID, Project Number, Client API Key*), bukan kunci privat Admin SDK maupun *upload keystore*. Di sisi lain, tim belum memiliki infrastruktur server proxy terdedikasi untuk meneruskan trafik LLM secara terpusat dalam kerangka waktu satu sprint akademik. Memaksa pembangunan server backend baru di sprint yang sama berisiko menunda seluruh rilis fitur inti atau mendorong pengembang melakukan kesalahan fatal menanamkan kunci API developer bersama ke dalam kode APK (*hardcoded global key*).
   - **Kontrol Kompensasi & Batas Validitas:** Kunci Google Firebase klien dibatasi pada *Google Cloud Console* hanya untuk pasangan *Package Name + SHA-1* sertifikat rilis; sementara untuk fitur AI, aplikasi tidak pernah menyematkan kunci API milik developer di biner (pengguna mengisi kunci masing-masing secara privat di KeyStore/Keychain dan dikirim melalui header HTTPS `x-goog-api-key`). Risiko `SEC-010` tetap berstatus **Terbuka (Terjadwal)** dan wajib ditutup dengan migrasi ke **BFF Proxy** sebelum peluncuran produksi massal berkuota institusi.

---

## 4. Rencana Verifikasi yang Dapat Dijalankan dalam 1 Sprint (10 Hari Kerja)

| Tahap & Jadwal | Aktivitas Verifikasi Konkret | Kriteria Lulus (*Acceptance Gate*) | Penanggung Jawab |
| :--- | :--- | :--- | :---: |
| **Hari 1–2**<br>*Static Analysis & Hygiene* | 1. Jalankan `dart format --output=none --set-exit-if-changed lib test integration_test` dan `flutter analyze --fatal-infos`.<br>2. Pindai string sensitif pada `lib/` dan periksa `.gitignore` / riwayat Git.<br>3. Audit `pubspec.lock` dan `flutter pub outdated`. | **0 error/warning/info**, tidak ada rahasia *hardcoded* di kode atau `.env` yang ikut ter-commit, seluruh paket kritikal terkunci versinya. | Mobile Engineer |
| **Hari 3–5**<br>*Automated Security & Negative Tests* | Jalankan `flutter test --coverage` mencakup:<br>• Siklus hidup token & penolakan `401`/`403` + anti-loop `retried`;<br>• Uji TLS jabat tangan nyata (`HttpServer.bindSecure`) untuk pin utama, pin cadangan, dan penolakan sertifikat asing (`HandshakeException`);<br>• Uji guardrail PII (`+62`, NIK, email), cache `Authorization`/`no-store`, retry idempoten, dan `GoRouter` auth-guard. | **100% tes lulus** (termasuk seluruh uji negatif dan regresi), tren coverage terjaga, tidak ada uji memakai kredensial produksi. | QA & Mobile Engineer |
| **Hari 6–7**<br>*Release Hardening & Artifact Audit* | 1. Kompilasi rilis: `flutter build apk --release --obfuscate --split-debug-info=build/symbols` dan `appbundle`.<br>2. Inspeksi isi entri arsip `app-release.apk`.<br>3. Periksa `processReleaseMainManifest/AndroidManifest.xml`. | Simbol Dart terpisah di `build/symbols/`, **0 file `.env`/`.jks`/`key.properties`** di dalam APK, `allowBackup="false"`, `usesCleartextTraffic="false"`, serta **0 izin `AD_ID`/`ACCESS_ADSERVICES_*`**. | Release / DevSecOps |
| **Hari 8–9**<br>*Dynamic & Emulator Smoke Test* | 1. Jalankan E2E `integration_test/app_test.dart` pada emulator Android terkendali (`LoginPage -> HomePage -> Logout`).<br>2. Uji manual `FLAG_SECURE` (layar gelap saat screenshot/recent apps pada `LoginPage` & `ChatScreen`).<br>3. Periksa `adb shell run-as com.example.campus_notify ls shared_prefs` pada build debug. | Alur login–logout berjalan normal tanpa regresi, tangkapan layar terblokir di layar sensitif, dan **0 token plaintext** di `shared_prefs`. | QA Engineer |
| **Hari 10**<br>*Triage, Risk Sign-Off & Release Gate* | Konsolidasikan temuan ke `docs/security-review.md` dan perbarui `docs/risk-register.md` termasuk penjadwalan rotasi `api_ca.pem` & rencana sprint BFF. | Seluruh temuan berprioritas tinggi berstatus **Diperbaiki**, seluruh risiko diterima memiliki *owner* & kontrol kompensasi terdokumentasi. | Tech Lead / Security |

---

## 5. Analisis *Trade-off*: Keamanan vs. Kegunaan (*Usability*) vs. Jadwal Pengembangan

```text
                       KEAMANAN MAKSIMAL
                      (Pinning, BFF, Root Block,
                       FLAG_SECURE Everywhere)
                             /        \
                            /          \
         Menambah waktu     /   ZONA    \   Menambah friksi
       setup server & CI   /  KEPUTUSAN  \  user & false positive
                          / SEIMBANG TIM  \
                         /_________________\
        JADWAL CEPAT                             KEGUNAAN TINGGI
     (Deploy Client-Only,                     (Tanpa Logout Paksa,
      Toleransi BFF Ditunda)                  Share Konten Publik Bebas)
```

1. **Keamanan vs. Kegunaan (*Usability*):**
   - *Penerapan selektif `FLAG_SECURE` & `enableInteractiveSelection: false`:* Jika diterapkan di **seluruh aplikasi**, mahasiswa tidak dapat membagikan tangkapan layar pengumuman jadwal kuliah atau menyalin tautan informasi akademik. Dengan membatasinya hanya pada **`LoginPage` dan `ChatScreen`** (+ kolom API Key), privasi kredensial dan percakapan AI terlindungi tanpa merusak fungsi utama aplikasi pengumuman.
   - *Menghindari Hard Root Block & Memakai Backup Pin CA:* Memblokir *root* secara kaku mengorbankan kegunaan mahasiswa dengan perangkat *custom ROM*, sementara *certificate pinning* tanpa sertifikat cadangan (*backup pin*) akan memutus akses seluruh pengguna secara serentak ketika sertifikat SSL server diperbarui. Menyertakan `api_ca_backup.pem` dan `clear()` selektif (yang mempertahankan `ai_api_key` saat akun kampus logout) melindungi sistem **tanpa mengorbankan kenyamanan pengguna sah**.

2. **Keamanan vs. Jadwal Pengembangan (*Schedule*):**
   - *Menunda migrasi BFF LLM (`SEC-010`) vs. Terburu-buru Menanamkan API Key Terpusat:* Membangun server backend proxy penuh melampaui alokasi 1 sprint mata kuliah/pilot awal. Alih-alih mengambil jalan pintas berbahaya berupa menyematkan API key developer bersama ke dalam APK (*M1 OWASP*), tim memilih kompromi *time-boxed*: pengguna memasok kunci uji pribadi di KeyStore yang dikirim lewat header HTTPS `x-goog-api-key`, sementara tim menjadwalkan migrasi BFF ke sprint integrasi produksi berikutnya.
   - *Memusatkan Kontrol di Layer Abstraksi (`TokenStore`, `AppConfig`, `ScreenSecurity`, `CacheInterceptor`):* Mengubah arsitektur di awal sprint memang menambah beberapa jam kerja refactoring dan penulisan uji negatif (total 92 unit/widget test + E2E integration tests), namun hal tersebut membuat pengujian regresi di CI berjalan otomatis hanya dalam hitungan puluhan detik untuk setiap rilis selanjutnya.

3. **Kegunaan vs. Jadwal Pengembangan:**
   - *Menghapus Izin `AD_ID` & Mematikan Prefill Kredensial Debug di Release:* Menghilangkan izin analytics iklan melalui `tools:node="remove"` dan membatasi kredensial demo dengan `kDebugMode` nyaris tidak memakan waktu implementasi maupun mengganggu UX, namun langsung menghindari penolakan administratif saat peninjauan Google Play Console yang sering menghambat jadwal peluncuran tim mobile.
