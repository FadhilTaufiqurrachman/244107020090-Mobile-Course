import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/telemetry_service.dart';
import '../../../../main.dart';
import '../../../../routes.dart';
import '../../../../messaging/push_service.dart';
import '../../../auth/presentation/providers/auth_providers.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Beranda Kampus'),
        actions: [
          IconButton(
            icon: const Icon(Icons.smart_toy_outlined),
            tooltip: 'Tanya AI Assistant',
            onPressed: () {
              ref
                  .read(telemetryServiceProvider)
                  .logEvent(
                    'ai_assistant_opened',
                    parameters: {'screen_name': 'home', 'source': 'appbar'},
                  );
              context.push(AppRoutes.chat);
            },
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () {
              ref.read(authStateProvider.notifier).logout();
            },
          ),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.notifications_active,
                size: 80,
                color: Colors.blue,
              ),
              const SizedBox(height: 16),
              const Text(
                'Selamat Datang!',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      const Text(
                        'Debug FCM Info',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      // Optimasi Minggu 11: Isolasi Consumer agar perubahan token tidak merebuild seluruh HomePage
                      Consumer(
                        builder: (context, ref, _) {
                          final maskedToken = ref.watch(maskedFcmTokenProvider);
                          return Text('Token (12 char): $maskedToken');
                        },
                      ),
                      const Text('Topik: pengumuman-kampus'),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                icon: const Icon(Icons.list_alt),
                label: const Text('Daftar Pengumuman (Infinite Scroll)'),
                onPressed: () {
                  ref
                      .read(telemetryServiceProvider)
                      .logEvent(
                        'announcement_list_opened',
                        parameters: {'screen_name': 'home'},
                      );
                  context.push(AppRoutes.announcementsList);
                },
              ),
              const SizedBox(height: 8),
              ElevatedButton.icon(
                icon: const Icon(Icons.message),
                label: const Text('Cek Pengumuman BEM (ID: 99)'),
                onPressed: () {
                  ref
                      .read(telemetryServiceProvider)
                      .logEvent(
                        'announcement_detail_viewed',
                        parameters: {
                          'screen_name': 'home',
                          'announcement_id': '99',
                        },
                      );
                  context.push(AppRoutes.announcementById('99'));
                },
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                icon: const Icon(Icons.feedback_outlined),
                label: const Text('Kirim Feedback Beta'),
                onPressed: () async {
                  await ref
                      .read(telemetryServiceProvider)
                      .logEvent(
                        'beta_feedback_sent',
                        parameters: {'screen_name': 'home'},
                      );
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Sinyal feedback beta (non-sensitif) dicatat ke Analytics',
                        ),
                      ),
                    );
                  }
                },
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                icon: const Icon(Icons.notifications_off_outlined),
                label: const Text('Unsubscribe Topik Kampus'),
                onPressed: () async {
                  await unsubscribeCampusTopic();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Berhenti langganan topik pengumuman-kampus',
                        ),
                      ),
                    );
                  }
                },
              ),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      const Text(
                        'Uji Telemetry (Khusus Build Uji)',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        alignment: WrapAlignment.center,
                        children: [
                          OutlinedButton.icon(
                            icon: const Icon(Icons.bug_report_outlined),
                            label: const Text('Uji Error Non-Fatal'),
                            onPressed: () async {
                              final telemetry = ref.read(
                                telemetryServiceProvider,
                              );
                              await telemetry.logEvent(
                                'telemetry_nonfatal_test_sent',
                                parameters: {'screen_name': 'home'},
                              );
                              await telemetry.recordError(
                                StateError(
                                  'Simulasi error non-fatal terkontrol (build uji)',
                                ),
                                StackTrace.current,
                                reason:
                                    'Verifikasi telemetry non-fatal Bagian 6',
                                fatal: false,
                              );
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Error non-fatal dikirim ke Crashlytics',
                                    ),
                                  ),
                                );
                              }
                            },
                          ),
                          OutlinedButton.icon(
                            icon: const Icon(
                              Icons.warning_amber_outlined,
                              color: Colors.red,
                            ),
                            label: const Text('Uji Crash Fatal'),
                            onPressed: () =>
                                _showFatalCrashConfirmDialog(context, ref),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.smart_toy_outlined),
        label: const Text('Tanya AI'),
        onPressed: () {
          ref
              .read(telemetryServiceProvider)
              .logEvent(
                'ai_assistant_opened',
                parameters: {'screen_name': 'home', 'source': 'fab'},
              );
          context.push(AppRoutes.chat);
        },
      ),
    );
  }

  Future<void> _showFatalCrashConfirmDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Konfirmasi Uji Crash Fatal'),
        content: const Text(
          'Jalankan hanya pada build/perangkat uji. Aplikasi akan ditutup paksa '
          'untuk mengirim laporan crash uji resmi ke Firebase Crashlytics.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Jalankan Crash Uji'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      ref.read(telemetryServiceProvider).triggerTestCrash();
    }
  }
}
