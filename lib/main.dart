import 'package:bitsdojo_window/bitsdojo_window.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:local_notifier/local_notifier.dart';
import 'package:toastification/toastification.dart';
import 'package:velocity/core/app_colors.dart';
import 'package:velocity/core/providers/ui_providers.dart';
import 'package:velocity/core/theme/app_theme.dart';
import 'package:velocity/features/dashboard/presentation/screens/dashboard_screen.dart';
import 'package:velocity/features/dashboard/presentation/widgets/window_title_bar.dart';
import 'package:velocity/features/onboarding/presentation/screens/onboarding_screen.dart';
import 'package:velocity/features/settings/data/repositories/settings_repository.dart';
import 'package:velocity/features/settings/presentation/providers/settings_provider.dart';
import 'package:velocity/firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (kReleaseMode) {
    debugPrint = (String? message, {int? wrapWidth}) {};
  }

  // Initialize Firebase
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e) {
    debugPrint('Firebase initialization failed: $e');
  }

  // Initialize Local Notifier
  await localNotifier.setup(
    appName: 'Velocity',
    shortcutPolicy: ShortcutPolicy.requireCreate,
  );

  // Check Onboarding Status
  final settingsRepo = SettingsRepository();
  final hasSeenOnboarding = await settingsRepo.getHasSeenOnboarding();

  runApp(
    ProviderScope(
      overrides: [
        onboardingCompletedProvider.overrideWith((ref) => hasSeenOnboarding),
      ],
      child: const VelocityApp(),
    ),
  );

  doWhenWindowReady(() {
    const initialSize = Size(1024, 740);
    appWindow.minSize = initialSize;
    appWindow.size = initialSize;
    appWindow.alignment = Alignment.center;
    appWindow.show();
  });
}

class VelocityApp extends ConsumerStatefulWidget {
  const VelocityApp({super.key});

  @override
  ConsumerState<VelocityApp> createState() => _VelocityAppState();
}

class _VelocityAppState extends ConsumerState<VelocityApp> {
  @override
  void initState() {
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    // Watch the onboarding state
    final hasSeenOnboarding = ref.watch(onboardingCompletedProvider);

    ThemeMode themeMode;
    switch (settings.themeMode) {
      case 'Light':
        themeMode = ThemeMode.light;
        break;
      case 'Dark':
        themeMode = ThemeMode.dark;
        break;
      case 'System':
      default:
        themeMode = ThemeMode.system;
        break;
    }

    double textScaleFactor;
    switch (settings.fontSize) {
      case 'Small':
        textScaleFactor = 0.8;
        break;
      case 'Medium':
        textScaleFactor = 1.0;
        break;
      case 'Large':
        textScaleFactor = 1.2;
        break;
      default:
        textScaleFactor = 1;
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        return ScreenUtilInit(
          designSize: const Size(1280, 800),
          minTextAdapt: true,
          splitScreenMode: false,
          builder: (context, child) {
            return MaterialApp(
              title: 'Velocity',
              debugShowCheckedModeBanner: false,
              themeMode: themeMode,
              theme: AppTheme.light,
              darkTheme: AppTheme.dark,
              builder: (context, child) {
                return MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: TextScaler.linear(textScaleFactor)),
                  child: ToastificationWrapper(child: child!),
                );
              },
              home: WindowBorder(
                color: AppColors.border,
                width: 1,
                child: Column(
                  children: [
                    const WindowTitleBar(),
                    Expanded(
                      child: hasSeenOnboarding
                          ? const DashboardScreen()
                          : const OnboardingScreen(),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
