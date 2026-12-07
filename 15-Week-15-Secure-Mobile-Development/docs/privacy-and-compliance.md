# Privacy, Data Minimization & Kepatuhan (UU PDP) — Campus Notify

**Modul Terkait:** [secure_logger.dart](../Lib/campus_notify/lib/core/secure_logger.dart), [screen_security.dart](../Lib/campus_notify/lib/core/screen_security.dart), [MainActivity.kt](../Lib/campus_notify/android/app/src/main/kotlin/com/example/campus_notify/MainActivity.kt), [network_cache.dart](../Lib/campus_notify/lib/data/network_cache.dart), [chat_screen.dart](../Lib/campus_notify/lib/features/chat_screen.dart), [AndroidManifest.xml](../Lib/campus_notify/android/app/src/main/AndroidManifest.xml)  
**Pengujian Terkait:** [privacy_minimization_test.dart](../Lib/campus_notify/test/privacy_minimization_test.dart), [chat_screen_test.dart](../Lib/campus_notify/test/chat_screen_test.dart), [network_cache_test.dart](../Lib/campus_notify/test/network_cache_test.dart)

---

## 1. Klasifikasi Data & Aturan Retensi (`UU No. 27 Tahun 2022 / UU PDP`)

| Klasifikasi | Contoh Data di `campus_notify` | Penyimpanan & Perlindungan | Kebijakan Retensi & Penghapusan |
| :--- | :--- | :--- | :--- |
| **Publik** | Daftar & detail pengumuman kampus | `InMemoryCacheStorage` di RAM | Dibatasi `maxEntries = 100`, TTL `10 menit` (`read()` otomatis menghapus entri kedaluwarsa), serta dibersihkan saat `logout()`. |
| **Internal** | Metadata event Analytics non-PII (`screen_name`, `source`, `announcement_id`) | Firebase Analytics melalui `TelemetryService.sanitizeParameters()` | Hanya menyimpan aksi agregat tanpa identitas mahasiswa; key sensitif diblokir total. |
| **Konfidensial** | Riwayat percakapan **Campus AI Chat**, potensi input email/telepon/NIK | Memori sementara widget + *guardrail* klien (`_detectSensitiveData`) | Tidak disimpan persisten ke disk; pengiriman email, NIK 16 digit, serta nomor telepon (`+62`/`08`) diblokir sebelum keluar ke jaringan. |
| **Terbatas** | `access_token`, `refresh_token`, `ai_api_key`, token FCM | `FlutterSecureStorage` (Android KeyStore / iOS Keychain, `migrateWithBackup: false`) | `TokenStore.clear()` menghapus token sesi saat `logout()` atau kegagalan refresh `401`. |

---

## 2. Penguatan Saluran Kebocoran Sekunder (Log, Screenshot, Clipboard & Permission)

1. **Penghapusan Izin Advertising ID (`AndroidManifest.xml`):**  
   Berdasarkan temuan audit manifes pada Bagian 6, izin `AD_ID`, `ACCESS_ADSERVICES_ATTRIBUTION`, dan `ACCESS_ADSERVICES_AD_ID` yang terbawa otomatis oleh `firebase_analytics` dihapus dengan `tools:node="remove"` karena aplikasi tidak menayangkan iklan (*data minimization*).
2. **Proteksi Tangkapan Layar (`FLAG_SECURE`):**  
   `MainActivity.kt` menyediakan `MethodChannel('com.example.campus_notify/security')` yang dipanggil oleh `ScreenSecurity.setSecureScreen(true)` saat membuka layar sensitif (`LoginPage` dan `ChatScreen`) dan dilepas kembali saat layar ditutup (`dispose()`).
3. **Pembatasan Clipboard & Perbaikan Guardrail PII (`LoginPage` & `ChatScreen`):**  
   - Kolom kata sandi (`LoginPage`) dan kolom input Gemini API Key (`ChatScreen`) menyetel `enableInteractiveSelection: false` agar nilai sensitif tidak mudah disalin ke clipboard sistem.
   - `ChatScreen._detectSensitiveData()` diperbaiki sehingga kini memblokir nomor telepon format internasional `+62...` (yang sebelumnya lolos karena pola `\b` sebelum karakter `+`), pemisah spasi/strip (`+62 812-3456-7890`), serta alamat email pribadi.
4. **Pembatasan Log Debug (`logDebugEvent` di `secure_logger.dart`):**  
   Seluruh `debugPrint` pada `main.dart`, `push_service.dart`, dan `telemetry_service.dart` diganti dengan `logDebugEvent()` yang hanya aktif saat `kDebugMode == true` (`developer.log`) dan terlebih dahulu melewati `TelemetryService.sanitizeLogForAi()`.
