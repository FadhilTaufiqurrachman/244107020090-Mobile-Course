import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:campus_notify/ai/ai_service.dart';
import 'package:campus_notify/features/chat_screen.dart';

import 'ai_service_test.dart';

void main() {
  group('ChatScreen Widget & Privacy Tests', () {
    late FakeSecureStorage fakeStorage;
    late AiService aiService;

    setUp(() {
      fakeStorage = FakeSecureStorage();
      aiService = AiService(storage: fakeStorage);
    });

    testWidgets('Merender antarmuka ChatScreen lengkap dengan banner privasi', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(home: ChatScreen(aiService: aiService)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Campus AI Chat'), findsOneWidget);
      expect(
        find.textContaining('Privasi: Jangan kirim NIK, telepon'),
        findsOneWidget,
      );
      expect(find.byType(TextField), findsOneWidget);
      expect(find.byIcon(Icons.send_rounded), findsOneWidget);
      expect(find.text('Jadwal KRS Semester Ini'), findsOneWidget);
    });

    testWidgets(
      'Memblokir pengiriman NIK 16 digit dan menampilkan SnackBar privasi',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(home: ChatScreen(aiService: aiService)),
        );
        await tester.pumpAndSettle();

        final textFieldFinder = find.byType(TextField);
        await tester.enterText(
          textFieldFinder,
          'Halo tolong cek NIK saya 3578012345678901',
        );
        await tester.tap(find.byIcon(Icons.send_rounded));
        await tester.pump();

        // Memastikan SnackBar keamanan muncul dan pesan diblokir dari antrian chat
        expect(
          find.textContaining('Peringatan Keamanan: Terdeteksi NIK'),
          findsOneWidget,
        );
      },
    );

    testWidgets('Membuka bottom sheet multimodal AI dan menampilkan opsi OCR', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(home: ChatScreen(aiService: aiService)),
      );
      await tester.pumpAndSettle();

      final attachButton = find.byIcon(Icons.add_photo_alternate_outlined);
      expect(attachButton, findsOneWidget);

      await tester.tap(attachButton);
      await tester.pumpAndSettle();

      expect(find.text('Fitur Multimodal AI'), findsOneWidget);
      expect(find.text('OCR Dokumen / KTM'), findsOneWidget);
      expect(find.text('Speech-to-Text (STT)'), findsOneWidget);
      expect(find.text('Image Understanding'), findsOneWidget);
    });

    testWidgets(
      'Menampilkan dialog Layanan AI Sibuk dan opsi Mode Offline saat API gagal',
      (tester) async {
        // fakeStorage belum memiliki API key, sehingga akan melempar error saat kirim
        await tester.pumpWidget(
          MaterialApp(home: ChatScreen(aiService: aiService)),
        );
        await tester.pumpAndSettle();

        final textFieldFinder = find.byType(TextField);
        await tester.enterText(textFieldFinder, 'Kapan jadwal KRS?');
        await tester.tap(find.byIcon(Icons.send_rounded));
        await tester.pumpAndSettle();

        // Dialog Layanan AI Sibuk harus muncul
        expect(find.text('Layanan AI Sibuk'), findsOneWidget);
        expect(
          find.text('Coba lagi nanti atau gunakan mode offline.'),
          findsOneWidget,
        );

        // Pengguna menekan tombol "Gunakan Mode Offline"
        await tester.tap(find.text('Gunakan Mode Offline'));
        await tester.pumpAndSettle();

        // Dialog tertutup dan pesan lokal offline muncul di chat
        expect(find.text('Layanan AI Sibuk'), findsNothing);
        expect(find.textContaining('SIAKAD'), findsOneWidget);
      },
    );

    testWidgets(
      'Memblokir nomor telepon berawalan +62 dan alamat email pribadi sebelum dikirim',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(home: ChatScreen(aiService: aiService)),
        );
        await tester.pumpAndSettle();

        final textFieldFinder = find.byType(TextField);
        await tester.enterText(
          textFieldFinder,
          'Hubungi nomor +6281234567890 untuk info',
        );
        await tester.tap(find.byIcon(Icons.send_rounded));
        await tester.pump();

        expect(
          find.textContaining('Terdeteksi Nomor telepon pribadi'),
          findsOneWidget,
        );

        await tester.enterText(
          textFieldFinder,
          'Kirim jadwal ke mahasiswa@kampus.ac.id',
        );
        await tester.tap(find.byIcon(Icons.send_rounded));
        await tester.pump();

        expect(
          find.textContaining('Terdeteksi Alamat email pribadi'),
          findsOneWidget,
        );
      },
    );
  });
}
