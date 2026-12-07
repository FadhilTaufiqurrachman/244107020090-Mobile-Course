# Keamanan Komunikasi API, Certificate Pinning & Otorisasi — Campus Notify

**Modul Terkait:** [api_client.dart](../Lib/campus_notify/lib/data/api_client.dart), [AndroidManifest.xml](../Lib/campus_notify/android/app/src/main/AndroidManifest.xml), [network_security_config.xml](../Lib/campus_notify/android/app/src/main/res/xml/network_security_config.xml), [assets/certs/](../Lib/campus_notify/assets/certs)  
**Pengujian Terkait:** [api_pinning_test.dart](../Lib/campus_notify/test/api_pinning_test.dart)

---

## 1. Penguatan Komunikasi Jaringan Platform (Android)

Pada [`AndroidManifest.xml`](../Lib/campus_notify/android/app/src/main/AndroidManifest.xml) dan [`network_security_config.xml`](../Lib/campus_notify/android/app/src/main/res/xml/network_security_config.xml):
- `android:allowBackup="false"` — mencegah ekstraksi data lokal aplikasi melalui mekanisme *Android ADB / cloud backup*.
- `android:usesCleartextTraffic="false"` & `<base-config cleartextTrafficPermitted="false">` — memblokir total komunikasi HTTP tidak terenkripsi (*cleartext*).
- `<trust-anchors><certificates src="system" /></trust-anchors>` — hanya mempercayai CA sistem bawaan OS (tidak mempercayai sertifikat pengguna/proxy debugging pada build release).

---

## 2. Certificate Pinning dengan Dio (`buildPinnedDio`)

Implementasi pada [`api_client.dart`](../Lib/campus_notify/lib/data/api_client.dart) menggunakan:
1. `SecurityContext(withTrustedRoots: false)` untuk mengabaikan seluruh root CA umum dan hanya mempercayai sertifikat spesifik yang dimuat dari aset (`assets/certs/api_ca.pem` & cadangan `assets/certs/api_ca_backup.pem`).
2. `IOHttpClientAdapter` dengan `client.badCertificateCallback = (_, __, ___) => false;` sehingga setiap sertifikat asing/MitM langsung ditolak (`HandshakeException`), bukan dilewati dengan peringatan.
3. **Pengujian Jalur Gagal Nyata:** [`api_pinning_test.dart`](../Lib/campus_notify/test/api_pinning_test.dart) memverifikasi secara langsung lewat server TLS lokal (`HttpServer.bindSecure`) bahwa sertifikat cocok menghasilkan HTTP `200`, sedangkan sertifikat tidak dikenal ditolak keras dengan `HandshakeException`.

### Tata Kelola Rotasi Sertifikat & Batas Domain Pinning

| Aset Sertifikat | Peruntukan | Masa Berlaku | Penanggung Jawab | Prosedur Rotasi |
| :--- | :--- | :--- | :--- | :--- |
| `assets/certs/api_ca.pem` | Pin CA utama domain API internal (`staging.example.ac.id`) | 365 hari | Tim Backend & Mobile Security | Terbitkan `api_ca_backup.pem` minimal 30 hari sebelum kedaluwarsa, rilis update aplikasi yang memuat kedua pin, lalu rotasi sertifikat server. |
| `assets/certs/api_ca_backup.pem` | Pin cadangan (*backup pin*) untuk mencegah *lockout* saat rotasi | 365 hari | Tim Backend & Mobile Security | Aktif sebagai pin transisi selama jendela rotasi sertifikat utama. |

> **Larangan Pinning Domain Pihak Ketiga:** Domain pihak ketiga seperti `generativelanguage.googleapis.com` (Gemini) dan layanan Firebase **tidak di-pin** di kode klien karena rotasi sertifikatnya berada di luar kendali pengembang dan dapat menyebabkan aplikasi mogok massal sewaktu-waktu.

---

## 3. Prinsip Otorisasi & Validasi Server

1. **Validasi Klien = UX, Validasi Server = Kontrol Keamanan:** Pengecekan format email/password atau panjang ID di sisi Flutter hanya membantu umpan balik antarmuka; otorisasi dan kepemilikan objek (*anti-IDOR*) wajib diperiksa ulang oleh backend berdasarkan identitas terverifikasi pada *token*.
2. **Higienitas Pesan Error:** Blok `catch` pada [`auth_repository_impl.dart`](../Lib/campus_notify/lib/features/auth/data/repositories/auth_repository_impl.dart) tidak lagi menempelkan teks mentah `$e` internal ke pesan kesalahan UI agar detail *stack/endpoint* internal tidak bocor ke pengguna.
3. **Kontrol Lintas-Lapisan:** Tidak mengandalkan tombol tersembunyi, ID yang sulit ditebak, atau *obfuscation* sebagai pengganti kontrol otorisasi backend.
