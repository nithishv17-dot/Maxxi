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
import 'screens/main_navigation_screen.dart';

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

  // Initialize background Workmanager for hourly escalation checks on mobile
  if (!kIsWeb) {
    await BackgroundWorkerManager.initialize();
  }

  // Initialize HomeWidget app group on mobile
  if (!kIsWeb) {
    await HomeWidget.setAppGroupId(AppConstants.appGroupId);
  }

  final streakService = StreakService();
  await streakService.init();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: streakService),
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

  @override
  void initState() {
    super.initState();
    _setupWidgetLaunchListener();
  }

  void _setupWidgetLaunchListener() {
    if (kIsWeb) return;

    // Check if the app was launched by tapping the 4x2 Home Screen Widget
    HomeWidget.initiallyLaunchedFromHomeWidget().then((uri) {
      if (uri != null) {
        _handleWidgetUri(uri);
      }
    });

    // Listen for widget clicks while app is in background or foreground
    HomeWidget.widgetClicked.listen((uri) {
      if (uri != null) {
        _handleWidgetUri(uri);
      }
    });
  }

  void _handleWidgetUri(Uri uri) {
    // Tapping anywhere on the widget launches the app directly to workout logging
    // Ensure we are on the Home screen tab
    _navigatorKey.currentState?.pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => const MainNavigationScreen(initialIndex: 0),
      ),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConstants.appName,
      navigatorKey: _navigatorKey,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      home: const MainNavigationScreen(initialIndex: 0),
    );
  }
}
