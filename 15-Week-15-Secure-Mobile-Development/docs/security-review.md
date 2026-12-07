# Laporan Security Review & Hardening — Campus Notify

**Aplikasi:** `campus_notify` (`v1.1.0+3`, `com.example.campus_notify`)  
**Basis Kode:** `15-Week-15-Secure-Mobile-Development/Lib/campus_notify`  
**Peninjau:** Fadhil Taufiqurrachman (`244107020090`)  
**Metodologi:** 7 Tahap *Security Review* (Inventaris $\rightarrow$ Review Statis $\rightarrow$ Uji Dinamis/Simulasi $\rightarrow$ Catat Temuan $\rightarrow$ Hardening $\rightarrow$ Uji Ulang $\rightarrow$ Risk Register)

---

## 1. Hasil Pemeriksaan Awal & Triase False Positive

### A. Ringkasan Eksekusi Pemeriksaan
1. **Analisis Statis Ketat (`flutter analyze --fatal-infos`):** `No issues found!`
2. **Suite Pengujian Otomatis (`flutter test`):** `82/82 passed` (mencakup unit, widget, regresi, token lifecycle, TLS pinning, dan privacy tests).
3. **Pemindaian Kata Kunci Sensitif (`(api[_-]?key|secret|password|token)` di `lib/`):**  
   Seluruh kemunculan telah ditinjau manual:
   - *False positive yang terverifikasi aman:* konstanta kunci storage (`'ai_api_key'`, `'access_token'`, `'refresh_token'`), nama parameter/variabel (`password`, `refreshToken`), label UI (`labelText: 'Password'`), daftar blokir sanitasi (`TelemetryService._blockedKeys`), serta log terpotong (`maskedToken` / `truncated` 12 karakter).
   - *Temuan nyata sebelum hardening* (`token_store.dart` `deleteAll()`, `?key=` query string, `LoginPage` prefill tanpa `kDebugMode`) dicatat pada bagian temuan di bawah dan telah diperbaiki.
4. **Inspeksi Isi Artefak APK Release (`build/app/outputs/flutter-apk/app-release.apk`, `49.1 MB`, `141` entri):**
   - Biner Dart terkompilasi AOT terobfuskasi (`lib/arm64-v8a/libapp.so`, `armeabi-v7a`, `x86_64`).
   - Aset sertifikat yang ikut dikemas hanya sertifikat CA publik (`assets/flutter_assets/assets/certs/api_ca.pem` & `api_ca_backup.pem`).
   - **0 file `.env`, `.key`, `.jks`, `.keystore`, atau `key.properties`** ditemukan di dalam APK.

---

## 2. Daftar Temuan Keamanan (*Security Findings*)

### `SEC-001` — Penghapusan Total Secure Storage Saat Logout Menghapus API Key AI
| Field | Isi |
| :--- | :--- |
| **ID** | `SEC-001` |
| **Temuan** | `TokenStore.clear()` memanggil `_storage.deleteAll()` dan `FlutterSecureStorage` memakai opsi default tanpa pembatasan backup. |
| **Bukti** | **Sebelum:** `lib/features/auth/data/datasources/token_store.dart` baris 20 (`Future<void> clear() => _storage.deleteAll();`).<br>**Sesudah:** `clear()` hanya menghapus `_accessKey` & `_refreshKey`, dengan `AndroidOptions(resetOnError: true, migrateWithBackup: false)` & `IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device)`. |
| **Dampak** | Pengguna kehilangan `ai_api_key` setiap kali logout akun kampus; potensi migrasi backup tidak terkendali. |
| **Kemungkinan** | Tinggi |
| **Severity** | **Tinggi (*High*)** |
| **Mitigasi** | Ubah `TokenStore.clear()` menjadi penghapusan selektif per key dan aktifkan `migrateWithBackup: false`. |
| **Verifikasi** | `test/security_token_lifecycle_test.dart` (*"save dan clear hanya menghapus token sesi serta mempertahankan ai_api_key"* — **Lulus**). |
| **Status** | **Diperbaiki** |

### `SEC-002` — API Key Gemini Dikirim via Query String URL
| Field | Isi |
| :--- | :--- |
| **ID** | `SEC-002` |
| **Temuan** | `AiService` mengirim kunci rahasia AI lewat query URL (`?key=$apiKey`) dan memakai model usang `gemini-pro`. |
| **Bukti** | **Sebelum:** `lib/ai/ai_service.dart` baris 70, 141, 183, 226 (`Uri.parse('$_apiUrl?key=$apiKey')`).<br>**Sesudah:** `AiService._postGemini()` mengirim API key melalui header HTTP `x-goog-api-key` dan memvalidasi endpoint HTTPS (`AppConfig.isValidHttpsBaseUrl`). |
| **Dampak** | Query URL mudah tercatat pada log proxy, gateway jaringan, atau crash/HTTP debug logs. |
| **Kemungkinan** | Tinggi |
| **Severity** | **Tinggi (*High*)** |
| **Mitigasi** | Pindahkan kredensial ke header `x-goog-api-key` dan wajibkan skema HTTPS. |
| **Verifikasi** | `test/ai_service_test.dart` (memeriksa `request.headers['x-goog-api-key']` & `containsKey('key') == false` — **Lulus**). |
| **Status** | **Diperbaiki** |

### `SEC-003` — Risiko Loop Refresh `401` & Desinkronisasi Sesi di Interceptor Dio
| Field | Isi |
| :--- | :--- |
| **ID** | `SEC-003` |
| **Temuan** | `buildApiClient` pada `lib/data/api_client.dart` tidak menandai request yang sudah diulang dan tidak memperbarui `authStateProvider` saat refresh gagal. |
| **Bukti** | **Sebelum:** `dio.fetch(e.requestOptions...)` tanpa flag `retried` dan `store.clear()` berdiri sendiri.<br>**Sesudah:** Penambahan `extra['retried'] == true`, pembersihan sesi saat `refresh` kosong/gagal, serta callback `onSessionExpired` terhubung ke `AuthNotifier.handleSessionExpired()` dan `cacheStorageProvider.clear()`. |
| **Dampak** | *Infinite retry loop* ke server auth saat `401` menetap, serta pengguna tetap berada di layar terproteksi walau token lokal sudah dihapus. |
| **Kemungkinan** | Sedang |
| **Severity** | **Tinggi (*High*)** |
| **Mitigasi** | Terapkan guard `retried` dan sinkronkan `onSessionExpired` dengan state `GoRouter`. |
| **Verifikasi** | 4 skenario uji negatif di `test/security_token_lifecycle_test.dart` — **Lulus**. |
| **Status** | **Diperbaiki** |

### `SEC-004` — Kredensial Demo Tertanam di `LoginPage` pada Build Release
| Field | Isi |
| :--- | :--- |
| **ID** | `SEC-004` |
| **Temuan** | `LoginPage` mengisi otomatis email & kata sandi (`mahasiswa@kampus.ac.id` / `rahasia123`) di seluruh mode build. |
| **Bukti** | **Sebelum:** `lib/features/auth/presentation/pages/login_page.dart` baris 14–17.<br>**Sesudah:** Dibatasi dengan `kDebugMode ? ... : ''` dan dilengkapi `enableInteractiveSelection: false` + `FLAG_SECURE`. |
| **Dampak** | Kredensial uji ikut dikompilasi ke string konstan biner release APK/AAB. |
| **Kemungkinan** | Tinggi |
| **Severity** | **Sedang (*Medium*)** |
| **Mitigasi** | Batasi praisi hanya saat `kDebugMode == true`. |
| **Verifikasi** | Inspeksi kode & `flutter analyze --fatal-infos` — **Lulus**. |
| **Status** | **Diperbaiki** |

### `SEC-005` — Ketiadaan Certificate Pinning, `allowBackup="false"`, dan `usesCleartextTraffic="false"`
| Field | Isi |
| :--- | :--- |
| **ID** | `SEC-005` |
| **Temuan** | Klien API Dio menerima semua CA sistem/user tanpa pinning dan manifes Android mengizinkan backup serta tidak mengunci cleartext traffic. |
| **Bukti** | **Sebelum:** `AndroidManifest.xml` tidak memiliki `allowBackup="false"`, `usesCleartextTraffic="false"`, atau `networkSecurityConfig`.<br>**Sesudah:** `AndroidManifest.xml` + `network_security_config.xml` aktif; `buildPinnedDio` & `buildPinnedDioFromAssets` menggunakan `SecurityContext(withTrustedRoots: false)` dengan bundle pin utama + cadangan dan `badCertificateCallback = (_, _, _) => false`. |
| **Dampak** | Rentan penyadapan *MitM* melalui CA palsu dan ekstraksi data lokal via ADB backup. |
| **Kemungkinan** | Sedang |
| **Severity** | **Tinggi (*High*)** |
| **Mitigasi** | Terapkan pinning TLS dengan backup pin dan kunci konfigurasi jaringan Android. |
| **Verifikasi** | `test/api_pinning_test.dart` (uji jabat tangan HTTPS nyata untuk pin utama/cadangan & penolakan `HandshakeException` untuk sertifikat asing — **Lulus**). |
| **Status** | **Diperbaiki** |

### `SEC-006` — Celah Regex PII Guardrail untuk Nomor `+62` dan Email di `ChatScreen`
| Field | Isi |
| :--- | :--- |
| **ID** | `SEC-006` |
| **Temuan** | `RegExp(r'\b(\+62|62|08)[0-9]{8,12}\b')` gagal memblokir nomor berawalan `+62` karena batas kata `\b` tidak cocok sebelum simbol `+`. |
| **Bukti** | **Sebelum:** `lib/features/chat_screen.dart` baris 111.<br>**Sesudah:** Diperbarui menjadi `(?<!\w)(?:\+?62|08)[\s\-]?(?:\d[\s\-]?){8,12}\b` ditambah deteksi alamat email dan `enableInteractiveSelection: false` pada dialog API Key. |
| **Dampak** | Nomor telepon pribadi `+62...` dan email mahasiswa bisa terkirim tidak sengaja ke layanan AI eksternal (pelanggaran UU PDP). |
| **Kemungkinan** | Tinggi |
| **Severity** | **Tinggi (*High*)** |
| **Mitigasi** | Perbaiki regex lookbehind non-word dan tambah pemblokiran email + pembatasan clipboard. |
| **Verifikasi** | `test/chat_screen_test.dart` (*"Memblokir nomor telepon berawalan +62 dan alamat email pribadi"* — **Lulus**). |
| **Status** | **Diperbaiki** |

### `SEC-007` — Izin Advertising ID (`AD_ID`) Terbawa Otomatis oleh Firebase Analytics
| Field | Isi |
| :--- | :--- |
| **ID** | `SEC-007` |
| **Temuan** | Merged release manifest memuat izin `AD_ID`, `ACCESS_ADSERVICES_ATTRIBUTION`, dan `ACCESS_ADSERVICES_AD_ID` meski aplikasi tidak memiliki iklan. |
| **Bukti** | **Sebelum:** Terlihat pada merged manifest release sebelum Bagian 7.<br>**Sesudah:** Dihapus via `tools:node="remove"` di `AndroidManifest.xml` baris 4–7. |
| **Dampak** | Pelanggaran prinsip *data minimization* dan ketidaksesuaian deklarasi Data Safety Google Play. |
| **Kemungkinan** | Tinggi |
| **Severity** | **Sedang (*Medium*)** |
| **Mitigasi** | Hapus izin adservices transitif menggunakan `tools:node="remove"`. |
| **Verifikasi** | Pemeriksaan ulang `processReleaseMainManifest/AndroidManifest.xml` pasca build APK — **0 kemunculan `AD_ID`/`ACCESS_ADSERVICES`**. |
| **Status** | **Diperbaiki** |

### `SEC-008` — Retensi Cache Tanpa Kedaluwarsa, Debug Log & Build Release Tanpa Obfuscation
| Field | Isi |
| :--- | :--- |
| **ID** | `SEC-008` |
| **Temuan** | `InMemoryCacheStorage.read()` tidak memeriksa `entry.isExpired`, `debugPrint` dipakai di luar `kDebugMode`, dan build release belum memakai R8/`--obfuscate`. |
| **Bukti** | **Sesudah:** `network_cache.dart` menegakkan `entry.isExpired` + `maxEntries = 100` + pembersihan saat logout; `logDebugEvent` di `secure_logger.dart` membatasi log ke `kDebugMode` + sanitasi PII; R8 `isMinifyEnabled = true` + `--obfuscate --split-debug-info=build/symbols` memangkas APK menjadi `49.1 MB`. |
| **Dampak** | Data kedaluwarsa menumpuk, log debug berpotensi muncul di release, dan simbol kelas Dart mudah dibaca di decompiler. |
| **Kemungkinan** | Sedang |
| **Severity** | **Sedang (*Medium*)** |
| **Mitigasi** | Terapkan TTL eviction, `kDebugMode` logger, dan R8 + Dart obfuscation. |
| **Verifikasi** | `test/network_cache_test.dart`, `test/privacy_minimization_test.dart`, dan build APK/AAB terobfuskasi — **Lulus**. |
| **Status** | **Diperbaiki** |

### `SEC-009` — Konfigurasi Klien Firebase (`google-services.json`) & Fallback Debug Signing Lokal
| Field | Isi |
| :--- | :--- |
| **ID** | `SEC-009` |
| **Temuan** | `google-services.json` berada di repo dan `build.gradle.kts` jatuh ke debug signing bila `android/key.properties` tidak ada. |
| **Bukti** | `android/app/google-services.json` (berisi client app ID/API key Firebase `campus-notify-9332`), `android/app/build.gradle.kts` baris 59–64. |
| **Dampak** | Penyalahgunaan API key klien jika tidak dibatasi di Google Cloud Console; APK terkompilasi lokal tanpa `key.properties` tidak sah untuk Play Store. |
| **Kemungkinan** | Rendah–Sedang |
| **Severity** | **Rendah (*Low*)** |
| **Mitigasi** | Terapkan pembatasan aplikasi Android (Package Name + SHA-1) pada Google Cloud Console untuk kunci `google-services.json`, dan wajibkan `android/key.properties` / GitHub Secrets khusus workflow rilis produksi. |
| **Status** | **Diterima** *(dengan kontrol kompensasi untuk tahap praktikum akademik; bukan kunci Admin SDK server)* |

### `SEC-010` — Eksekusi LLM Langsung dari Klien & Kuota In-Memory (`AiService`)
| Field | Isi |
| :--- | :--- |
| **ID** | `SEC-010` |
| **Temuan** | Panggilan Gemini API dilakukan langsung dari klien menggunakan kunci pengguna, dengan penghitung kuota `maxDailyRequests` di RAM widget `ChatScreen` (serta backend auth & pengumuman masih bersifat *mock*). |
| **Bukti** | `lib/ai/ai_service.dart`, `lib/features/chat_screen.dart` baris 70, `lib/features/auth/data/repositories/auth_repository_impl.dart`. |
| **Dampak** | Kuota dapat di-reset dengan membuka ulang layar chat; tanpa backend proxy produksi, otorisasi server belum berjalan nyata. |
| **Kemungkinan** | Sedang |
| **Severity** | **Sedang (*Medium*)** |
| **Mitigasi** | Saat integrasi produksi pada tahap final, pindahkan panggilan LLM ke backend proxy berotentikasi dengan *rate limiting* sisi server dan kelola `AiService` via Riverpod provider. |
| **Status** | **Terbuka** *(Tindak lanjut tahap integrasi backend produksi)* |
