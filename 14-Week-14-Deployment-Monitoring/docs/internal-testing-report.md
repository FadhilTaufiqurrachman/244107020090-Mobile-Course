# Laporan Distribusi & Pengujian Internal — Campus Notify

**Kandidat Rilis:** `v1.1.0+2` (`versionName: 1.1.0`, `versionCode: 2`)  
**Saluran Distribusi:** `Firebase App Distribution` (proyek `Campus Notify` / `My Campus Notify`)  
**Status Rilis di Console:** Rilis `1.1.0 (2)` (`7 Desember 2026, 10:10:23 AM UTC+7`) — `Invited: 2`, `Accepted: 1`, `Downloaded: 1`, `Feedback: 0` (`Screenshots/firebase.jpg`)

> **Aturan Privasi & Keamanan:**
> - Jangan meminta *tester* mengirimkan kata sandi, token, atau data pribadi asli.
> - Samarkan (*blur/redact*) alamat email, token, atau pengenal pribadi pada seluruh tangkapan layar sebelum disimpan ke `Screenshots/`.

---

## 1. Catatan Rilis Siap Salin (*Release Notes* untuk Console)

```text
Campus Notify v1.1.0 (Build 2) — Internal Testing
- Pembaruan kandidat rilis dengan penyamaran log token FCM.
- Deklarasi izin jaringan eksplisit dan penyiapan konfigurasi rilis.
- Catatan batasan: Modul autentikasi dan pengumuman masih menggunakan data simulasi (mock) untuk pengujian internal.
Mohon uji alur login, daftar pengumuman berpaginasi, detail pengumuman, fitur Tanya AI, dan logout.
```

---

## 2. Daftar Tester & Tracking Build

| No | Inisial / Peran Tester | Email (Disamarkan) | Versi / Build Diuji | Perangkat & Versi OS | Status Distribusi |
| :---: | :--- | :--- | :--- | :--- | :--- |
| 1 | Tester 1 (Pengembang) | `fad***@***.com` | `1.1.0+2` | `Build diunduh (tidak diinstal ke perangkat fisik)` | `Artefak Release Diunduh (Download Verified)` |

---

## 3. Checklist Alur Utama yang Diuji Tester

- [ ] **Instalasi & Launch:** Aplikasi terpasang dari track internal / Firebase App Distribution dan terbuka tanpa *crash*.
- [ ] **Alur Autentikasi (`LoginPage`):** Login berhasil masuk ke `HomePage`; validasi input tidak valid menampilkan pesan error.
- [ ] **Alur Pengumuman (`HomePage` -> `PaginatedAnnouncementsPage` -> `AnnouncementPage`):** Daftar pengumuman tampil, *infinite scroll* memuat halaman berikutnya, halaman detail terbuka rapi.
- [ ] **Alur Asisten AI (`ChatScreen`):** Quick prompt & mode offline fallback berjalan; input NIK/nomor HP diblokir *privacy guardrail*.
- [ ] **Alur Logout:** Tombol keluar mengarahkan kembali ke `/login`.

---

## 4. Log Bukti Pengujian & Laporan Masalah

> Salin blok di bawah ini untuk setiap sesi pengujian atau temuan bug dari *tester*.

### Laporan Uji #1 — Alur Utama (Baseline)
- **Versi / Build:** `1.1.0+2`
- **Jenis Perangkat & OS:** `<Contoh: Poco X6 Pro / Android 14 (API 34)>`
- **Langkah Reproduksi:**
  1. Buka aplikasi dari tautan distribusi internal.
  2. Login menggunakan akun uji simulasi (`mahasiswa@kampus.ac.id`).
  3. Buka daftar pengumuman, gulir ke bawah, lalu buka salah satu detail pengumuman.
  4. Buka layar **Tanya AI** dan kirim satu *quick prompt*.
- **Hasil yang Diharapkan:** Seluruh layar tampil tanpa error tata letak, navigasi lancar, dan aplikasi tidak *force close*.
- **Hasil Aktual:** `<Isi hasil pengamatan pada perangkat fisik>`
- **Bukti Tangkapan Layar:** `Screenshots/firebase.jpg` (menampilkan rilis `1.1.0 (2)` di Firebase App Distribution dengan `2 Invited`, `1 Accepted`, `1 Downloaded`)

### Laporan Uji #2 — Temuan Bug / Anomali (Jika Ada)
- **Versi / Build:** `1.1.0+2`
- **Jenis Perangkat & OS:** `<Isi perangkat & OS>`
- **Langkah Reproduksi:**
  1. `<Langkah 1>`
  2. `<Langkah 2>`
- **Hasil yang Diharapkan:** `<Isi perilaku seharusnya>`
- **Hasil Aktual:** `<Isi gejala/error aktual>`
- **Bukti Tangkapan Layar (Disamarkan):** `Screenshots/<nama-file-bug.png>`
