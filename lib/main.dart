import 'package:bitsdojo_window/bitsdojo_window.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:local_notifier/local_notifier.dart';
import 'package:velocity/core/app_colors.dart';
import 'package:velocity/core/providers/git_providers.dart';
import 'package:velocity/core/providers/ui_providers.dart';
import 'package:velocity/core/services/tray_service.dart';
import 'package:velocity/core/theme/app_theme.dart';
import 'package:velocity/features/dashboard/domain/models/dashboard_tab.dart';
import 'package:velocity/features/dashboard/presentation/screens/dashboard_screen.dart';
import 'package:velocity/features/dashboard/presentation/widgets/window_title_bar.dart';
import 'package:velocity/features/onboarding/presentation/screens/onboarding_screen.dart';
import 'package:velocity/features/settings/data/repositories/settings_repository.dart';
import 'package:velocity/features/settings/presentation/providers/settings_provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (kReleaseMode) {
    debugPrint = (String? message, {int? wrapWidth}) {};
  }

  // Initialize Tray
  final trayService = TrayService();
  await trayService.init();

  // Initialize Local Notifier
  await localNotifier.setup(
    appName: 'Velocity',
    shortcutPolicy: ShortcutPolicy.requireCreate,
  );

  // Check Onboarding Status
  final settingsRepo = SettingsRepository();
  final hasSeenOnboarding = await settingsRepo.getHasSeenOnboarding();

  runApp(ProviderScope(child: VelocityApp(hasSeenOnboarding: hasSeenOnboarding)));

  doWhenWindowReady(() {
    const initialSize = Size(1024, 740);
    appWindow.minSize = initialSize;
    appWindow.size = initialSize;
    appWindow.alignment = Alignment.center;
    appWindow.show();
  });
}

class VelocityApp extends ConsumerStatefulWidget {
  final bool hasSeenOnboarding;
  const VelocityApp({super.key, required this.hasSeenOnboarding});

  @override
  ConsumerState<VelocityApp> createState() => _VelocityAppState();
}

class _VelocityAppState extends ConsumerState<VelocityApp> {
  @override
  void initState() {
    super.initState();

    // Initialize the provider with the passed value
    // We use addPostFrameCallback to ensure the provider is ready
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(onboardingCompletedProvider.notifier).state =
          widget.hasSeenOnboarding;
    });

    TrayService().onMenuItemSelected = (action) {
      // Schedule on next frame to avoid blocking the tray callback
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        switch (action) {
          case 'home':
            ref.read(dashboardTabProvider.notifier).setTab(DashboardTab.home);
            ref.read(activeTabPathProvider.notifier).set(null);
            break;
          case 'all_projects':
            ref.read(dashboardTabProvider.notifier).setTab(DashboardTab.allProjects);
            ref.read(activeTabPathProvider.notifier).set(null);
            break;
          case 'settings':
            ref.read(dashboardTabProvider.notifier).setTab(DashboardTab.settings);
            ref.read(activeTabPathProvider.notifier).set(null);
            break;
          case 'add_project':
            ref.read(addProjectTriggerProvider.notifier).trigger();
            break;
        }
      });
    };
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
          splitScreenMode: true,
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
                  child: child!,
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
