# Audit Penyimpanan Kredensial & Siklus Hidup Token — Campus Notify

**Modul Terkait:** [token_store.dart](../Lib/campus_notify/lib/features/auth/data/datasources/token_store.dart), [api_client.dart](../Lib/campus_notify/lib/data/api_client.dart), [auth_providers.dart](../Lib/campus_notify/lib/features/auth/presentation/providers/auth_providers.dart), [login_page.dart](../Lib/campus_notify/lib/features/auth/presentation/pages/login_page.dart)  
**Pengujian Terkait:** [security_token_lifecycle_test.dart](../Lib/campus_notify/test/security_token_lifecycle_test.dart)

---

## 1. Audit Antipola Penyimpanan pada `campus_notify`

| Jenis Data | Penyimpanan yang Digunakan | Status Keamanan | Penjelasan Audit |
| :--- | :--- | :---: | :--- |
| `access_token`, `refresh_token` | `FlutterSecureStorage` (`TokenStore`) | ✅ **Aman** | Tidak disimpan di `SharedPreferences` atau file JSON biasa. |
| `ai_api_key` (Gemini API Key) | `FlutterSecureStorage` (`AiService`) | ✅ **Diperbaiki** | Sebelumnya ikut terhapus oleh `TokenStore.clear()` karena memanggil `deleteAll()`. Kini `TokenStore.clear()` hanya menghapus `_accessKey` dan `_refreshKey`. |
| Kredensial demo (`LoginPage`) | Memori kontroler teks | ✅ **Diperbaiki** | Sebelumnya di-hardcode langsung di `LoginPage`. Kini diproteksi dengan `kDebugMode` agar build release tidak membawa kredensial uji. |
| Daftar & detail pengumuman | `InMemoryCacheStorage` | ⚠️ **Catatan TTL** | Berisi data publik pengumuman; TTL kedaluwarsa perlu ditegakkan pada tahap hardening berikutnya. |

---

## 2. Verifikasi Opsi `flutter_secure_storage` (`^11.2.0`)

Modul `TokenStore.defaultSecureStorage` diaudit langsung terhadap sumber pustaka **`flutter_secure_storage` v11.2.0**:
- Pada v11+, parameter `encryptedSharedPreferences: true` sudah **dihapus** karena pustaka secara bawaan menggunakan enkripsi perangkat keras Android KeyStore (`RSA/ECB/OAEPWithSHA-256AndMGF1Padding` + `AES/GCM/NoPadding`).
- Konfigurasi eksplisit yang diterapkan pada `TokenStore`:
  ```dart
  static const FlutterSecureStorage defaultSecureStorage = FlutterSecureStorage(
    aOptions: AndroidOptions(resetOnError: true, migrateWithBackup: false),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );
  ```
- `migrateWithBackup: false` mencegah token ikut terbawa ke cadangan perangkat tanpa proteksi kunci perangkat keras.

---

## 3. Siklus Hidup Token & Penanganan Skenario Negatif (`401`)

```text
Login -> Simpan access_token & refresh_token ke FlutterSecureStorage
      -> Request API dengan header Authorization: Bearer <access>
      -> Jika 401 & extra['retried'] != true:
           -> Panggil AuthRepository.refresh(refresh_token)
           -> Sukses: simpan token baru, tandai retried=true, ulangi request
           -> Gagal / 401 berulang: hapus token lokal + panggil onSessionExpired() -> GoRouter arahkan ke /login
      -> Logout -> AuthRepository.revokeSession(refresh_token) -> TokenStore.clear()
```

### Perbaikan Celah dari Audit Sebelumnya
1. **Pencegahan Loop `401` Tak Berujung (`api_client.dart`):** Menambahkan flag `e.requestOptions.extra['retried'] = true` agar permintaan yang sudah diulang setelah *refresh* tidak memicu *refresh* berulang jika server tetap menolak dengan HTTP `401`.
2. **Sinkronisasi Penuh saat Sesi Habis (`api_client.dart` & `auth_providers.dart`):** Ketika *refresh* gagal atau `refresh_token` kosong, `TokenStore.clear()` dipanggil bersama callback `onSessionExpired` yang menyetel `authStateProvider` ke `false`, memaksa `GoRouter` mengembalikan pengguna ke `/login`.
3. **Pencabutan Sesi saat Logout (`AuthRepository.revokeSession`):** Menambahkan kontrak pencabutan token di sisi repository sebelum menghapus kredensial lokal.

---

## 4. Prosedur & Batas Etika Observasi Build Debug (`run-as`)

Apabila diperlukan demonstrasi pembuktian penyimpanan pada **emulator atau perangkat uji pribadi** menggunakan build debug:
```bash
adb shell run-as com.example.campus_notify ls shared_prefs
adb shell run-as com.example.campus_notify cat shared_prefs/FlutterSharedPreferences.xml
```
- **Hasil yang Diharapkan:** Token akses, refresh token, dan `ai_api_key` tidak pernah muncul dalam bentuk teks biasa (*plaintext*) di `shared_prefs`.
- **Batas Etika:** Perintah `run-as` hanya sah dijalankan terhadap aplikasi milik sendiri di emulator/perangkat yang dikendalikan penuh, dan data uji wajib dibersihkan setelah verifikasi selesai.
