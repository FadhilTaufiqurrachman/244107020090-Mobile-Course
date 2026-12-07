# Hardening Build Release, Audit Manifes Android & Rantai Pasok — Campus Notify

**Konfigurasi Terkait:** [build.gradle.kts](../Lib/campus_notify/android/app/build.gradle.kts), [proguard-rules.pro](../Lib/campus_notify/android/app/proguard-rules.pro), [AndroidManifest.xml](../Lib/campus_notify/android/app/src/main/AndroidManifest.xml), [pubspec.yaml](../Lib/campus_notify/pubspec.yaml), [pubspec.lock](../Lib/campus_notify/pubspec.lock)

---

## 1. Obfuscation Dart, R8/ProGuard & Artefak Simbol

### Implementasi pada Build Release
1. **R8 Shrinking & Obfuscation Java/Kotlin (`android/app/build.gradle.kts`):**
   - Mengaktifkan `isMinifyEnabled = true` dan `isShrinkResources = true` pada `buildTypes.release`.
   - Menambahkan [`proguard-rules.pro`](../Lib/campus_notify/android/app/proguard-rules.pro) untuk menjaga kelas embedding Flutter (`io.flutter.**`) dan refleksi `flutter_local_notifications`.
2. **Obfuscation Kode Dart & Pemisahan Simbol:**
   ```bash
   flutter build apk --release --obfuscate --split-debug-info=build/symbols
   flutter build appbundle --release --obfuscate --split-debug-info=build/symbols
   ```
   - **Hasil Build Terverifikasi:**
     - `app-release.apk`: **`49.1 MB`** *(turun dari `51.9 MB` pada Minggu 14 setelah R8 & resource shrinking)*
     - `app-release.aab`: **`49.0 MB`** *(turun dari `51.8 MB` pada Minggu 14)*
     - Berkas simbol pada `build/symbols/` *(diabaikan Git lewat `/build/`, wajib diarsipkan per rilis untuk deobfuscate stack trace Crashlytics)*:
       - `app.android-arm.symbols` (`2,465,200` bytes)
       - `app.android-arm64.symbols` (`2,879,344` bytes)
       - `app.android-x64.symbols` (`2,879,672` bytes)

> **Catatan Batas Keamanan:** *Obfuscation* hanya menyulitkan pembacaan nama kelas/fungsi, **bukan enkripsi** dan bukan pengganti otorisasi server ataupun penyimpanan aman. Untuk distribusi publik nyata, `signingConfig` wajib memakai *upload keystore* produksi (`android/key.properties`), bukan fallback *debug key*.

---

## 2. Audit Konfigurasi & Merged Release `AndroidManifest.xml`

Pemeriksaan dilakukan langsung pada artefak gabungan `build/app/intermediates/merged_manifest/release/processReleaseMainManifest/AndroidManifest.xml`:

| Atribut / Komponen Manifes | Hasil Observasi Release Build | Penilaian Keamanan |
| :--- | :--- | :---: |
| `android:debuggable` | Tidak aktif / tidak disetel di build release | ✅ Aman |
| `android:allowBackup` | `"false"` | ✅ Aman (data lokal terlindungi dari ADB/backup) |
| `android:usesCleartextTraffic` | `"false"` | ✅ Aman (HTTP tanpa TLS ditolak) |
| `android:networkSecurityConfig` | `@xml/network_security_config` | ✅ Aman (hanya mempercayai CA sistem) |
| `MainActivity` (`android:exported`) | `"true"` (diperlukan untuk launcher `MAIN`) | ✅ Wajar & dibatasi `singleTop` |
| `FirebaseInstanceIdReceiver` (`exported="true"`) | Diproteksi `android:permission="com.google.android.c2dm.permission.SEND"` | ✅ Terlindungi izin Google Play Services |
| `ProfileInstallReceiver` (`exported="true"`) | Diproteksi `android:permission="android.permission.DUMP"` | ✅ Standar Jetpack ProfileInstaller |
| Service/Provider internal (`FirebaseMessagingService`, `FirebaseInitProvider`, `AppMeasurementService`) | Seluruhnya `android:exported="false"` | ✅ Tidak dapat dipanggil aplikasi lain |
| Izin eksplisit & transitif | `INTERNET`, `ACCESS_NETWORK_STATE`, `WAKE_LOCK`, `POST_NOTIFICATIONS`, `VIBRATE`, plus transitif `AD_ID` / `ACCESS_ADSERVICES_*` dari `firebase_analytics` | ⚠️ **Temuan Privasi:** `AD_ID` terbawa otomatis oleh Play Services Measurement; perlu dihapus (`tools:node="remove"`) pada tahap *privacy minimization* karena aplikasi tidak menayangkan iklan |

---

## 3. Audit Dependensi & Rantai Pasok (`Supply Chain`)

Dieksekusi melalui `flutter pub outdated` dan `flutter pub deps --style=compact` pada Flutter `3.47.2` / Dart `3.13.2`:

| Paket Direct (`pubspec.yaml`) | Versi Terkunci (`pubspec.lock`) | Latest | Penerbit / Lisensi | Keputusan Engineering & Alasan |
| :--- | :---: | :---: | :--- | :--- |
| `flutter_riverpod` | `3.4.3` | `3.5.0` | `riverpod.dev` / MIT | **Pertahankan (`^3.4.3`)** — minor update tersedia tanpa isu keamanan kritis. |
| `go_router` | `18.0.2` | `18.1.5` | `flutter.dev` (Verified) / BSD-3 | **Pertahankan (`^18.0.2`)** — dikelola resmi tim Flutter. |
| `dio` | `5.11.1` | `5.11.1` | `cfug.dev` (Verified) / MIT | **Pertahankan (Up-to-date)** — klien HTTP utama dengan interceptor & certificate pinning. |
| `http` | `1.6.0` | `1.6.0` | `dart.dev` (Verified) / BSD-3 | **Catat untuk Konsolidasi** — dipakai khusus `AiService`; ke depan dapat dikonsolidasikan ke `dio` agar permukaan dependensi jaringan tunggal lebih kecil. |
| `flutter_secure_storage` | `11.2.0` | `11.2.0` | `juliansteenbakker.nl` (Verified) / BSD-3 | **Pertahankan (Up-to-date)** — memakai Android KeyStore & iOS Keychain modern. |
| `firebase_core` | `4.15.2` | `5.2.0` | `firebase.google.com` / BSD-3 | **Pertahankan (`^4.15.0`)** — versi mayor `5.x` memiliki *breaking changes* & masih selaras dengan `firebase_*` terpasang; tinjau saat migrasi KGP/Built-in Kotlin. |
| `firebase_messaging` | `16.7.0` | `17.1.0` | `firebase.google.com` / BSD-3 | **Pertahankan** — sinkron dengan `firebase_core 4.15.2`. |
| `firebase_crashlytics` | `5.4.1` | `6.1.0` | `firebase.google.com` / BSD-3 | **Pertahankan** — sinkron dengan `firebase_core 4.15.2`. |
| `firebase_analytics` | `12.6.1` | `13.1.0` | `firebase.google.com` / BSD-3 | **Pertahankan** — pantau izin transitif `AD_ID` di manifes. |
| `flutter_local_notifications` | `22.3.1` | `23.0.4` | `dexterous.dev` (Verified) / BSD-3 | **Pertahankan (`^22.3.1`)** — patch minor `22.3.3` tersedia; upgrade mayor `23.x` ditunda agar tidak memicu *breaking API*. |

### Kontrol Rantai Pasok Berkelanjutan
1. **`pubspec.lock` Wajib Di-Commit:** Seluruh versi transitif (total 25 paket *locked* di `pubspec.lock`) dikunci agar build lokal & CI deterministik.
2. **Audit Berkala di CI:** Menambahkan `flutter pub outdated` sebagai pemeriksaan kesadaran versi serta mengunggah `build/symbols/` secara privat (bukan publik) bila dirilis dengan `--obfuscate`.
