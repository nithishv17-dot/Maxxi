import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:home_widget/home_widget.dart';
import 'core/theme/app_theme.dart';
import 'core/constants/app_constants.dart';
import 'services/database_service.dart';
import 'services/notification_service.dart';
import 'services/background_worker.dart';
import 'services/streak_service.dart';
import 'services/auth_service.dart';
import 'screens/auth/auth_gate.dart';
import 'screens/main_navigation_screen.dart';
import 'screens/weekly_checkin_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Set system UI overlay style for dark mode on mobile platforms
  if (!kIsWeb) {
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarColor: AppTheme.surfaceCard,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
    );
  }

  // Initialize offline database (SQLite on Android/iOS, SharedPreferences fallback on Web)
  await DatabaseService().init();

  // Initialize local notifications on mobile
  if (!kIsWeb) {
    await NotificationService().init();
  }

  // Initialize background Workmanager for hourly escalation & 7th-day check-in reminders
  if (!kIsWeb) {
    await BackgroundWorkerManager.initialize();
  }

  // Initialize HomeWidget app group on mobile
  if (!kIsWeb) {
    await HomeWidget.setAppGroupId(AppConstants.appGroupId);
  }

  final streakService = StreakService();
  await streakService.init();

  final authService = AuthService();
  await authService.init(streakService: streakService);

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: streakService),
        ChangeNotifierProvider.value(value: authService),
      ],
      child: const RepRageApp(),
    ),
  );
}

class RepRageApp extends StatefulWidget {
  const RepRageApp({super.key});

  @override
  State<RepRageApp> createState() => _RepRageAppState();
}

class _RepRageAppState extends State<RepRageApp> {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  StreamSubscription<String>? _notificationTapSub;

  @override
  void initState() {
    super.initState();
    _setupWidgetLaunchListener();
    _setupNotificationLaunchListener();
  }

  @override
  void dispose() {
    _notificationTapSub?.cancel();
    super.dispose();
  }

  void _setupWidgetLaunchListener() {
    if (kIsWeb) return;

    // Check if the app was launched by tapping the 2x1 Home Screen Widget
    HomeWidget.initiallyLaunchedFromHomeWidget().then((uri) {
      if (uri != null) {
        _handleDeepLinkUri(uri);
      }
    });

    // Listen for widget clicks while app is in background or foreground
    HomeWidget.widgetClicked.listen((uri) {
      if (uri != null) {
        _handleDeepLinkUri(uri);
      }
    });
  }

  void _setupNotificationLaunchListener() {
    if (kIsWeb) return;

    final pending = NotificationService().consumePendingLaunchPayload();
    if (pending != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _handlePayload(pending);
      });
    }

    _notificationTapSub =
        NotificationService().tapPayloadStream.listen(_handlePayload);
  }

  void _handlePayload(String payload) {
    final uri = Uri.tryParse(payload);
    if (uri != null) {
      _handleDeepLinkUri(uri);
    }
  }

  void _handleDeepLinkUri(Uri uri) {
    final authService = context.read<AuthService>();
    if (!authService.isAuthenticated) {
      return;
    }

    if (uri.host == 'weekly_checkin' ||
        uri.toString() == AppConstants.keyCheckInDeepLinkPayload) {
      _navigatorKey.currentState?.push(
        MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) => const WeeklyCheckInScreen(),
        ),
      );
      return;
    }

    // Tapping anywhere on the widget launches the app directly to workout logging
    _navigatorKey.currentState?.pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => MainNavigationScreen(
          key: ValueKey(authService.currentUser?.id ?? 'auth'),
          initialIndex: 0,
        ),
      ),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthService>(
      builder: (context, authService, _) {
        return MaterialApp(
          title: AppConstants.appName,
          navigatorKey: _navigatorKey,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.darkTheme,
          home: authService.isAuthenticated
              ? MainNavigationScreen(
                  key: ValueKey(authService.currentUser?.id ?? 'auth'),
                  initialIndex: 0,
                )
              : const AuthGate(),
        );
      },
    );
  }
}
