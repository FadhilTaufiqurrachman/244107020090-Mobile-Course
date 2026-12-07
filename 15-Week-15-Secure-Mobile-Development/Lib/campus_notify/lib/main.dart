import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';

import 'core/secure_logger.dart';
import 'routes.dart';
import 'features/auth/presentation/providers/auth_providers.dart';
import 'features/auth/presentation/pages/login_page.dart';
import 'features/announcements/presentation/pages/home_page.dart';
import 'features/announcements/presentation/pages/announcement_page.dart';
import 'features/announcements/presentation/pages/paginated_announcements_page.dart';
import 'features/chat_screen.dart';
import 'messaging/push_service.dart';

// Provider untuk menyimpan token terpotong (12 karakter) agar tampil di UI Debug
class MaskedTokenNotifier extends Notifier<String> {
  @override
  String build() => 'Memuat token...';

  void setToken(String value) {
    state = value;
  }
}

final maskedFcmTokenProvider = NotifierProvider<MaskedTokenNotifier, String>(
  MaskedTokenNotifier.new,
);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();

  // Tangkap error fatal dari Flutter framework dan error asinkron di root isolate
  FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
  PlatformDispatcher.instance.onError = (error, stack) {
    FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
    return true;
  };

  await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(true);

  // Daftarkan background handler SEBELUM request permission
  registerBackgroundHandler();

  await requestNotificationPermission();
  await initLocalNotifications();

  runApp(const ProviderScope(child: CampusNotifyApp()));
}

// Konfigurasi GoRouter menggunakan konstanta dari lib/routes.dart
final goRouterProvider = Provider<GoRouter>((ref) {
  final notifier = ValueNotifier<AsyncValue<bool>>(const AsyncLoading());
  ref.onDispose(notifier.dispose);

  ref.listen<AsyncValue<bool>>(
    authStateProvider,
    (_, next) => notifier.value = next,
    fireImmediately: true,
  );

  return GoRouter(
    initialLocation: AppRoutes.home,
    refreshListenable: notifier,
    redirect: (context, state) {
      final authState = ref.read(authStateProvider);
      // Tunggu pembacaan secure storage selesai sebelum melakukan redirect
      if (authState.isLoading) return null;

      final loggedIn = authState.value ?? false;
      final goingLogin = state.matchedLocation == AppRoutes.login;

      // Proteksi route: belum login, paksa ke /login
      if (!loggedIn && !goingLogin) return AppRoutes.login;

      // Sudah login tapi mencoba buka /login, kembalikan ke home
      if (loggedIn && goingLogin) return AppRoutes.home;

      return null;
    },
    routes: [
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => const LoginPage(),
      ),
      GoRoute(
        path: AppRoutes.home,
        builder: (context, state) => const HomePage(),
      ),
      GoRoute(
        path: AppRoutes.announcementsList,
        builder: (context, state) => const PaginatedAnnouncementsPage(),
      ),
      GoRoute(
        path: AppRoutes.announcement,
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? 'unknown';
          return AnnouncementPage(id: id);
        },
      ),
      GoRoute(
        path: AppRoutes.chat,
        builder: (context, state) => const ChatScreen(),
      ),
    ],
  );
});

class CampusNotifyApp extends ConsumerStatefulWidget {
  const CampusNotifyApp({super.key});

  @override
  ConsumerState<CampusNotifyApp> createState() => _CampusNotifyAppState();
}

class _CampusNotifyAppState extends ConsumerState<CampusNotifyApp> {
  @override
  void initState() {
    super.initState();
    _initPushAndDeepLink();
  }

  Future<void> _initPushAndDeepLink() async {
    // 1. Inisialisasi token FCM dan kirim ke backend POST /devices
    await initFcmToken(
      onToken: (token) async {
        final truncated = token.length > 12
            ? '${token.substring(0, 12)}...'
            : token;
        logDebugEvent('Token terpotong: $truncated');
        ref.read(maskedFcmTokenProvider.notifier).setToken(truncated);

        await registerDeviceToken(token);
      },
    );

    // 2. Pastikan authState selesai dimuat sebelum memproses deep link notifikasi
    await ref.read(authStateProvider.future);
    if (!mounted) return;

    final router = ref.read(goRouterProvider);

    void go(String route) {
      if (route.isNotEmpty && route != AppRoutes.home) {
        router.push(route);
      }
    }

    // 3. Aktifkan listener untuk Foreground, Background klik, dan Terminated klik
    listenForeground(go);
    await handleTerminated(go);
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(goRouterProvider);

    return MaterialApp.router(
      title: 'Campus Notify',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
        useMaterial3: true,
      ),
      routerConfig: router,
    );
  }
}
