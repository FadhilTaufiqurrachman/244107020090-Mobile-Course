# AI Challenge: Security Review dengan Verifikasi — Campus Notify

**Basis Kode yang Ditinjau:** [network_cache.dart](../Lib/campus_notify/lib/data/network_cache.dart), [chat_screen.dart](../Lib/campus_notify/lib/features/chat_screen.dart), [auth_providers.dart](../Lib/campus_notify/lib/features/auth/presentation/providers/auth_providers.dart)  
**Pengujian Verifikasi:** [network_cache_test.dart](../Lib/campus_notify/test/network_cache_test.dart)

---

## 1. AI Prompt Challenge (Dengan Konteks Tersanitasi)

Sebelum dikirim ke AI, seluruh token, URL privat, email, dan kredensial disamarkan (`[REDACTED_*]`):

```text
Peran: reviewer keamanan aplikasi mobile.
Konteks: aplikasi Flutter, autentikasi JWT, Dio, penyimpanan lokal (InMemoryCacheStorage & SecureStorage).
Tugas: petakan potongan kode berikut ke OWASP Mobile Top 10 (2024).
Untuk setiap temuan, berikan: kategori, alasan, dampak, bukti yang perlu diperiksa,
dan langkah verifikasi. Tandai ketidakpastian. Jangan mengarang API atau perilaku paket.

Kode (sudah disamarkan):
// Potongan 1: lib/data/network_cache.dart (CacheInterceptor & RetryInterceptor sebelum refactoring)
class CacheInterceptor extends Interceptor {
  Future<void> onRequest(RequestOptions options, RequestInterceptorHandler handler) async {
    if (options.method.toUpperCase() != 'GET') return handler.next(options);
    final cacheKey = options.uri.toString();
    final cachedData = storage.read<dynamic>(cacheKey);
    ...
  }
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    if (response.requestOptions.method.toUpperCase() == 'GET' && response.statusCode == 200) {
      storage.write(response.requestOptions.uri.toString(), response.data);
    }
    handler.next(response);
  }
}
// Potongan 2: RetryInterceptor.onError memanggil:
// logPrint?.call('[RetryInterceptor] Request gagal: ${err.message}...');
```

---

## 2. Hasil Review AI & Koreksi Verifikasi Manusia

| No | Temuan yang Dihasilkan AI | Kategori OWASP 2024 | Hasil Verifikasi Manusia | Keputusan Akhir & Alasan |
| :---: | :--- | :---: | :--- | :--- |
| 1 | `CacheInterceptor` menyimpan semua respons `GET 200` tanpa memeriksa header `Authorization` maupun `Cache-Control: no-store`. | **M9, M6** | ✅ **Terbukti Benar (*True Positive*)** — pada `network_cache.dart`, permintaan ber-header `Authorization: Bearer ...` maupun respons `no-store` tetap ditulis ke `InMemoryCacheStorage`. | **DIPILIH UNTUK REFACTORING** — tambahkan `_isCacheableRequest` & `_hasNoStoreDirective` agar endpoint terautentikasi dan `no-store`/`private` tidak di-cache. |
| 2 | `RetryInterceptor.onError` mencetak `${err.message}` mentah ke `logPrint` tanpa sanitasi (juga ditemukan pola serupa pada `ChatScreen._handleAiError` & `AuthNotifier.login`). | **M6, M8** | ✅ **Terbukti Benar (*True Positive*)** — pesan `DioException` atau `http.ClientException` berpotensi membawa URL/query/token mentah. | **DIPERBAIKI** — lewatkan pesan ke `TelemetryService.sanitizeLogForAi()` sebelum diteruskan ke `logPrint` / UI bubble, dan gunakan pesan statis di `AuthNotifier`. |
| 3 | AI mengklaim `InMemoryCacheStorage` belum menegakkan TTL `isExpired` dan `Dio` menerima `http://` cleartext. | **M9, M5** | ❌ **False Positive** — setelah diverifikasi pada versi kode saat ini, `InMemoryCacheStorage.read()` sudah memeriksa `entry.isExpired` (Bagian 7) dan `buildApiClient()` menolak `http://` (Bagian 4). | **DITOLAK** — konteks potongan snippet yang diberikan ke AI hanya sebagian file, sehingga AI melewatkan kontrol yang sudah ada. |
| 4 | *(Tidak disebutkan AI — **False Negative** yang ditemukan saat audit manusia)*: `RetryInterceptor` mencoba ulang `POST`/`PUT` non-idempoten saat timeout jaringan. | **M4, M8** | ⚠️ **Terbukti Benar (*False Negative AI*)** — `isTransient` sebelumnya mengulang semua method HTTP saat `receiveTimeout`, berisiko memicu transaksi/login ganda. | **DITAMBAHKAN KE REFACTORING** — batasi retry hanya untuk method idempoten (`GET`, `HEAD`, `OPTIONS`, atau `extra['idempotent'] == true`). |

---

## 3. AI Verification Checklist (6 Pertanyaan Wajib)

1. **Apakah temuan merujuk kode yang benar-benar ada pada versi saat ini?**  
   Ya untuk Temuan #1 dan #2 (`CacheInterceptor.onResponse` & `RetryInterceptor.onError`); tidak untuk Temuan #3 karena fitur TTL dan HTTPS guard sudah ada di bagian file lain.
2. **Apakah ada *false positive* akibat konteks yang tidak lengkap?**  
   Ya — Temuan #3 muncul akibat pemotongan konteks (*partial snippet*).
3. **Apakah ada *false negative* yang tidak disebutkan AI?**  
   Ya — AI melewatkan risiko pengulangan method non-idempoten `POST` pada `RetryInterceptor`.
4. **Apakah rekomendasi masih berlaku untuk versi paket yang digunakan (`dio ^5.11.1`)?**  
   Ya — `RequestOptions.headers`, `Headers['cache-control']`, dan `ErrorInterceptorHandler` merupakan API resmi `dio 5.11.1`.
5. **Apakah perbaikan berpotensi menimbulkan risiko baru?**  
   Endpoint publik yang memang menggunakan `Authorization` sekaligus ingin di-cache secara sadar bisa terdampak; dimitigasi dengan opsi eksplisit `options.extra['allow_auth_cache'] == true`.
6. **Apakah tersedia test, bukti reproduksi, atau dokumentasi resmi yang mendukung?**  
   Ya — diverifikasi langsung oleh 2 unit test baru di [`test/network_cache_test.dart`](../Lib/campus_notify/test/network_cache_test.dart).

---

## 4. Ringkasan Refactoring & Bukti Verifikasi

1. **`lib/data/network_cache.dart`:**
   - `CacheInterceptor` kini mengecualikan request yang membawa header `Authorization` (kecuali opt-in eksplisit `allow_auth_cache == true`) serta header `Cache-Control: no-store` / `private`.
   - `RetryInterceptor` membatasi retry otomatis hanya pada method idempoten (`GET`, `HEAD`, `OPTIONS`) dan menyamarkan URL/token pada `err.message` melalui `TelemetryService.sanitizeLogForAi`.
2. **`lib/features/chat_screen.dart` & `lib/features/auth/presentation/providers/auth_providers.dart`:**
   - Menyamarkan `error.toString()` di `_handleAiError` dan menghilangkan interpolasi `$e` internal pada error penyimpanan sesi di `AuthNotifier.login`.
3. **Verifikasi Otomatis:**  
   `dart format`, `flutter analyze --fatal-infos`, serta `flutter test` (`85/85 passed` termasuk 2 skenario uji baru pada `network_cache_test.dart`).
