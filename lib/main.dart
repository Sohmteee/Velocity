import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_notifier/local_notifier.dart';
import 'package:path/path.dart' as p;
import 'package:toastification/toastification.dart';
import 'package:velocity/core/app_colors.dart';
import 'package:velocity/core/providers/ui_providers.dart';
import 'package:velocity/core/services/pricing_service.dart';
import 'package:velocity/core/theme/app_theme.dart';
import 'package:velocity/core/utils/dll_init.dart';
import 'package:velocity/features/analytics/services/usage_tracker_service.dart';
import 'package:velocity/features/auth/data/services/auth_service.dart';
import 'package:velocity/features/auth/presentation/providers/location_provider.dart';
import 'package:velocity/features/dashboard/presentation/screens/dashboard_screen.dart';
import 'package:velocity/features/dashboard/presentation/widgets/window_title_bar.dart';
import 'package:velocity/features/onboarding/presentation/screens/onboarding_screen.dart';
import 'package:velocity/features/settings/data/repositories/settings_repository.dart';
import 'package:velocity/features/settings/presentation/providers/settings_provider.dart';
import 'package:window_manager/window_manager.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize DLL search path on Windows for git2dart native libraries
  ensureDllSearchPath();

  if (kReleaseMode) {
    // Only capture debug print, but let errors show on screen
    debugPrint = (String? message, {int? wrapWidth}) {};
  }

  // Suppress known Flutter SDK keyboard-state assertion errors (debug only).
  //
  // Flutter's HardwareKeyboard.syncKeyboardState() only ADDS keys from the
  // platform but never CLEARS stale ones. After a native dialog (e.g. file
  // picker) steals focus, modifier keys stay "stuck" in _pressedKeys. The
  // next real KeyDown for that key triggers an assertion like "A KeyDownEvent
  // is dispatched, but the state shows that the physical key is already
  // pressed." This is purely cosmetic – in release mode the asserts are
  // compiled out and shortcuts work fine. We filter these so they don't
  // pollute the debug console.
  final originalOnError = FlutterError.onError;
  FlutterError.onError = (FlutterErrorDetails details) {
    final exception = details.exception;
    if (exception is AssertionError) {
      final msg = exception.message?.toString() ?? '';
      if (msg.contains('physical key') ||
          msg.contains('key down event when no keys are in keysPressed') ||
          msg.contains('key up event when no keys are in keysPressed')) {
        // Silently swallow known keyboard-state desync assertions.
        return;
      }
    }
    originalOnError?.call(details);
  };

  // Override the gray screen of death to show the actual error
  ErrorWidget.builder = (FlutterErrorDetails details) {
    return Material(
      color: Colors.red.withAlpha(200),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Text(
          'UI CRASH:\n${details.exceptionAsString()}\n\nSTACKTRACE:\n${details.stack?.toString()}',
          style: const TextStyle(color: Colors.white, fontSize: 14),
          textDirection: TextDirection.ltr,
        ),
      ),
    );
  };

  await windowManager.ensureInitialized();

  // Configure window options (replaces bitsdojo_window setup)
  const windowOptions = WindowOptions(
    size: Size(1024, 740),
    minimumSize: Size(1024, 740),
    center: true,
    titleBarStyle: TitleBarStyle.hidden,
    title: 'Velocity',
  );

  // Explicitly set the taskbar icon (fixes blank icon issue with custom frames)
  if (defaultTargetPlatform == TargetPlatform.windows) {
    if (kReleaseMode) {
      final exeDir = p.dirname(Platform.resolvedExecutable);
      final iconPath = p.join(
        exeDir,
        'data',
        'flutter_assets',
        'assets',
        'app_icon.ico',
      );
      await windowManager.setIcon(iconPath);
    } else {
      await windowManager.setIcon('assets/app_icon.ico');
    }
  }

  // Initialize Local Notifier
  await localNotifier.setup(
    appName: 'Velocity',
    shortcutPolicy: ShortcutPolicy.requireCreate,
  );

  // Check Onboarding Status
  final settingsRepo = SettingsRepository(const FlutterSecureStorage());
  final hasSeenOnboarding = await settingsRepo.getHasSeenOnboarding();

  runApp(
    ProviderScope(
      overrides: [
        onboardingCompletedProvider.overrideWith((ref) => hasSeenOnboarding),
      ],
      child: const VelocityApp(),
    ),
  );

  windowManager.waitUntilReadyToShow(windowOptions, () async {
    await windowManager.show();
    await windowManager.focus();
  });
}

class VelocityApp extends ConsumerStatefulWidget {
  const VelocityApp({super.key});

  @override
  ConsumerState<VelocityApp> createState() => _VelocityAppState();
}

class _VelocityAppState extends ConsumerState<VelocityApp> with WindowListener {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  Timer? _resizeDebouncer;

  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);
    windowManager.setPreventClose(
      true,
    ); // Prevent default close to handle it asynchronously
    // Initialize Usage Tracker
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(usageTrackerServiceProvider).init();
      // Prefetch user country for pricing
      ref.read(userCountryProvider);
      // Prefetch pricing data
      ref.read(pricingProvider);
    });
  }

  @override
  void dispose() {
    _resizeDebouncer?.cancel();
    // Dispose services to prevent memory leaks
    ref.read(usageTrackerServiceProvider).dispose();
    ref.read(authServiceProvider).dispose();
    windowManager.removeListener(this);
    super.dispose();
  }

  @override
  void onWindowResize() {
    if (_resizeDebouncer?.isActive ?? false) _resizeDebouncer!.cancel();
    _resizeDebouncer = Timer(const Duration(milliseconds: 150), () {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void onWindowFocus() {
    // Re-sync keyboard state from the platform. This doesn't fully fix stale
    // modifier keys (Flutter SDK bug – syncKeyboardState only adds, never
    // removes), but combined with our FlutterError.onError filter in main()
    // and the SingleActivator-based shortcuts, everything works correctly.
    unawaited(HardwareKeyboard.instance.syncKeyboardState());
  }

  @override
  void onWindowClose() async {
    // Check if user is logged in
    final authService = ref.read(authServiceProvider);
    final isLoggedIn = authService.currentUser != null;

    // Only show dialog and save if user is logged in
    if (isLoggedIn) {
      // Show a closing dialog to prevent user from thinking app is lagging
      if (mounted) {
        final context = _navigatorKey.currentContext;
        if (context != null && context.mounted) {
          showDialog(
            context: context,
            barrierDismissible: false,
            builder: (context) => PopScope(
              canPop: false,
              child: AlertDialog(
                backgroundColor: Theme.of(context).scaffoldBackgroundColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                content: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(width: 16),
                    Text(
                      'Saving changes...',
                      style: TextStyle(
                        color: Theme.of(context).textTheme.bodyMedium?.color,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }
      }

      // Stop the usage tracking session (saves data to cloud) with a 3-second limit
      try {
        await ref
            .read(usageTrackerServiceProvider)
            .stopSession()
            .timeout(const Duration(seconds: 3));
      } catch (e) {
        debugPrint('App closing: stopSession timed out or failed: $e');
      }
    }

    // Destroy the window
    await windowManager.destroy();
  }

  @override
  Widget build(BuildContext context) {
    final themeModeStr = ref.watch(settingsProvider.select((s) => s.themeMode));
    final fontSizeStr = ref.watch(settingsProvider.select((s) => s.fontSize));
    // Watch the onboarding state
    final hasSeenOnboarding = ref.watch(onboardingCompletedProvider);

    ThemeMode themeMode;
    switch (themeModeStr) {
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
    switch (fontSizeStr) {
      case 'Small':
        textScaleFactor = 0.75;
        break;
      case 'Large':
        textScaleFactor = .85;
        break;
      default:
        textScaleFactor = .8;
    }

    return ScreenUtilInit(
      designSize: const Size(1280, 800),
      minTextAdapt: false,
      splitScreenMode: false,
      builder: (context, child) {
        return MaterialApp(
          navigatorKey: _navigatorKey,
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
          home: Container(
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.border, width: 1),
            ),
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
  }
}
