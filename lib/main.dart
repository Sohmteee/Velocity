import 'package:bitsdojo_window/bitsdojo_window.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:velocity/core/app_colors.dart';
import 'package:velocity/core/services/tray_service.dart';
import 'package:velocity/core/theme/app_theme.dart';
import 'package:velocity/features/dashboard/presentation/screens/dashboard_screen.dart';
import 'package:velocity/features/dashboard/presentation/widgets/window_title_bar.dart';
import 'package:velocity/features/settings/presentation/providers/settings_provider.dart';
import 'package:local_notifier/local_notifier.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Tray
  final trayService = TrayService();
  await trayService.init();

  // Initialize Local Notifier
  await localNotifier.setup(
    appName: 'GitPilot',
    shortcutPolicy: ShortcutPolicy.requireCreate,
  );

  runApp(const ProviderScope(child: GitPilotApp()));

  doWhenWindowReady(() {
    const initialSize = Size(1024, 740);
    appWindow.minSize = initialSize;
    appWindow.size = initialSize;
    appWindow.alignment = Alignment.center;
    appWindow.show();
  });
}

class GitPilotApp extends ConsumerWidget {
  const GitPilotApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);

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

    return LayoutBuilder(
      builder: (context, constraints) {
        return ScreenUtilInit(
          designSize: constraints.biggest * 1.25,
          minTextAdapt: true,
          splitScreenMode: true,
          builder: (context, child) {
            return MaterialApp(
              title: 'GitPilot',
              debugShowCheckedModeBanner: false,
              themeMode: themeMode,
              theme: AppTheme.light,
              darkTheme: AppTheme.dark,
              home: WindowBorder(
                color: AppColors.border,
                width: 1,
                child: Column(
                  children: [
                    const WindowTitleBar(),
                    const Expanded(child: DashboardScreen()),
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
