import 'package:bitsdojo_window/bitsdojo_window.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:gitpilot/core/app_colors.dart';
import 'package:gitpilot/core/services/tray_service.dart';
import 'package:gitpilot/features/dashboard/presentation/screens/dashboard_screen.dart';
import 'package:gitpilot/features/dashboard/presentation/widgets/window_title_bar.dart';
import 'package:google_fonts/google_fonts.dart';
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

class GitPilotApp extends StatelessWidget {
  const GitPilotApp({super.key});

  @override
  Widget build(BuildContext context) {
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
              theme: ThemeData(
                brightness: Brightness.dark,
                scaffoldBackgroundColor: AppColors.background,
                colorScheme: ColorScheme.dark(
                  primary: AppColors.primary,
                  surface: AppColors.cardBackground,
                ),
                useMaterial3: true,
                textTheme: GoogleFonts.lexendTextTheme(
                  Theme.of(context).textTheme,
                ),
              ),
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
