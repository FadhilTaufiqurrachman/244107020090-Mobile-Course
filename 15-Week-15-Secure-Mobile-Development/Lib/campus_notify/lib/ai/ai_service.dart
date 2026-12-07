import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../core/app_config.dart';
import '../features/auth/data/datasources/token_store.dart';

class AiService {
  final FlutterSecureStorage _storage;
  final http.Client _client;
  final String _apiUrl;
  final Map<String, String> _cache = {};
  int _dailyRequestCount = 0;
  final int maxDailyRequests;

  AiService({
    FlutterSecureStorage? storage,
    http.Client? client,
    String? apiUrl,
    this.maxDailyRequests = 30,
  }) : _storage = storage ?? TokenStore.defaultSecureStorage,
       _client = client ?? http.Client(),
       _apiUrl = apiUrl ?? AppConfig.aiEndpointUrl {
    if (!AppConfig.isValidHttpsBaseUrl(_apiUrl)) {
      throw ArgumentError.value(
        _apiUrl,
        'apiUrl',
        'Endpoint AI wajib menggunakan skema HTTPS yang valid',
      );
    }
  }

  Future<String> _requireApiKey() async {
    final apiKey = await _storage.read(key: 'ai_api_key');
    if (apiKey == null || apiKey.isEmpty) {
      throw Exception('API key tidak tersedia. Silakan atur di pengaturan.');
    }
    return apiKey;
  }

  /// Mengirim permintaan ke endpoint Gemini dengan menempatkan API key pada HTTP header
  /// (`x-goog-api-key`) alih-alih query string URL agar tidak bocor di log jaringan/proxy.
  Future<String> _postGemini({
    required String endpoint,
    required List<Map<String, dynamic>> parts,
    required String errorPrefix,
  }) async {
    final apiKey = await _requireApiKey();
    final response = await _client.post(
      Uri.parse(endpoint),
      headers: {'Content-Type': 'application/json', 'x-goog-api-key': apiKey},
      body: jsonEncode({
        'contents': [
          {'parts': parts},
        ],
      }),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      return data['candidates'][0]['content']['parts'][0]['text'] as String;
    }
    throw Exception('$errorPrefix: ${response.statusCode}');
  }

  Future<Uint8List> _resolveBytes(dynamic input) async {
    if (input is Uint8List) return input;
    if (input is List<int>) return Uint8List.fromList(input);
    if (input is File) return await input.readAsBytes();
    if (input is String) {
      final file = File(input);
      if (await file.exists()) {
        return await file.readAsBytes();
      }
      final base64Payload = input.contains(',')
          ? input.substring(input.indexOf(',') + 1)
          : input;
      try {
        return base64Decode(base64Payload);
      } catch (_) {
        return Uint8List.fromList(utf8.encode(input));
      }
    }
    try {
      final dynamic dynamicInput = input;
      final bytes = await dynamicInput.readAsBytes();
      if (bytes is Uint8List) return bytes;
      if (bytes is List<int>) return Uint8List.fromList(bytes);
    } catch (_) {}

    throw ArgumentError('Tipe berkas tidak didukung: ${input.runtimeType}');
  }

  Future<String> ask(String question, {bool useCache = true}) async {
    final normalizedKey = question.trim().toLowerCase();
    if (useCache && _cache.containsKey(normalizedKey)) {
      return _cache[normalizedKey]!;
    }

    if (_dailyRequestCount >= maxDailyRequests) {
      throw Exception(
        'Batas kuota harian tercapai ($maxDailyRequests request/hari). Gunakan cache atau mode offline.',
      );
    }

    final answer = await _postGemini(
      endpoint: _apiUrl,
      parts: [
        {'text': question},
      ],
      errorPrefix: 'Gagal memanggil AI API',
    );
    _dailyRequestCount++;
    _cache[normalizedKey] = answer;
    return answer;
  }

  /// Fallback data lokal kampus ketika layanan AI offline/gagal
  static String getFallbackResponse(String question) {
    final q = question.toLowerCase();
    if (q.contains('krs') || q.contains('jadwal')) {
      return '[Mode Offline / Data Lokal]: Pengisian KRS dibuka pada tanggal 1-15 setiap awal semester melalui portal SIAKAD.';
    }
    if (q.contains('beasiswa')) {
      return '[Mode Offline / Data Lokal]: Pendaftaran beasiswa prestasi dan bantuan UKT diumumkan berkala oleh bagian Kemahasiswaan.';
    }
    if (q.contains('izin') || q.contains('sakit')) {
      return '[Mode Offline / Data Lokal]: Surat izin perkuliahan wajib diserahkan ke dosen pengampu dan admin jurusan maksimal 3 hari kerja.';
    }
    return '[Mode Offline / Data Lokal]: Maaf, koneksi AI sedang tidak stabil. Silakan cek menu pengumuman utama pada beranda kampus.';
  }

  int get cacheSize => _cache.length;
  int get dailyRequestCount => _dailyRequestCount;
  void clearCache() => _cache.clear();

  /// Mengalirkan respons kata-demi-kata (streaming tokens) untuk antarmuka chat interaktif
  Stream<String> askStream(String question) async* {
    final fullAnswer = await ask(question);
    final words = fullAnswer.split(' ');
    for (int i = 0; i < words.length; i++) {
      yield (i == 0 ? '' : ' ') + words[i];
      await Future<void>.delayed(const Duration(milliseconds: 25));
    }
  }

  /// OCR: Ekstraksi teks dari gambar KTM, receipt, pengumuman, atau dokumen
  Future<String> recognizeText(
    dynamic imageFile, {
    String mimeType = 'image/jpeg',
  }) async {
    final bytes = await _resolveBytes(imageFile);
    final base64Image = base64Encode(bytes);
    final visionUrl = _apiUrl.replaceAll('gemini-pro', 'gemini-1.5-flash');

    return _postGemini(
      endpoint: visionUrl,
      parts: [
        {
          'text': 'Lakukan OCR: ekstrak seluruh teks yang tertulis pada gambar ini secara akurat. Tampilkan hanya teks yang terdeteksi tanpa tambahan komentar.',
        },
        {
          'inline_data': {'mime_type': mimeType, 'data': base64Image},
        },
      ],
      errorPrefix: 'Gagal melakukan OCR',
    );
  }

  /// Speech-to-Text: Mengonversi rekaman suara menjadi teks
  Future<String> speechToText(
    dynamic audioFile, {
    String mimeType = 'audio/mp3',
  }) async {
    final bytes = await _resolveBytes(audioFile);
    final base64Audio = base64Encode(bytes);
    final audioUrl = _apiUrl.replaceAll('gemini-pro', 'gemini-1.5-flash');

    return _postGemini(
      endpoint: audioUrl,
      parts: [
        {
          'text': 'Transkripsikan rekaman audio berikut secara persis ke dalam teks bahasa Indonesia tanpa format tambahan.',
        },
        {
          'inline_data': {'mime_type': mimeType, 'data': base64Audio},
        },
      ],
      errorPrefix: 'Gagal melakukan Speech-to-Text',
    );
  }

  /// Image Understanding: Menganalisis konteks atau deskripsi visual gambar
  Future<String> describeImage(
    dynamic imageFile, {
    String? prompt,
    String mimeType = 'image/jpeg',
  }) async {
    final bytes = await _resolveBytes(imageFile);
    final base64Image = base64Encode(bytes);
    final visionUrl = _apiUrl.replaceAll('gemini-pro', 'gemini-1.5-flash');

    return _postGemini(
      endpoint: visionUrl,
      parts: [
        {
          'text': prompt ?? 'Jelaskan isi gambar ini secara detail, informatif, dan ringkas untuk mahasiswa kampus.',
        },
        {
          'inline_data': {'mime_type': mimeType, 'data': base64Image},
        },
      ],
      errorPrefix: 'Gagal menganalisis gambar',
    );
  }

  Future<void> saveApiKey(String key) async {
    await _storage.write(key: 'ai_api_key', value: key);
  }

  Future<String?> getApiKey() async {
    return await _storage.read(key: 'ai_api_key');
  }

  Future<void> clearApiKey() async {
    await _storage.delete(key: 'ai_api_key');
  }
}
