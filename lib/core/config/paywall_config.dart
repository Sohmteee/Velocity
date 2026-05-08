import 'package:velocity/features/auth/domain/models/user_model.dart';
import 'package:velocity/features/settings/domain/models/settings_model.dart';

/// Build-time switch that disables the Pro paywall entirely. Useful for
/// dogfood / internal builds where you want to exercise every feature without
/// running through Flutterwave or Paystack.
///
/// Toggle by passing `--dart-define=VELOCITY_PAYWALL=false` to `flutter run`
/// or `flutter build`. Default is `true` (paywall is on).
///
/// When `false`, every consumer that reads `isProUnlocked(...)` (instead of
/// `settings.isPro` / `user.isPro` directly) treats the user as Pro.
class PaywallConfig {
  /// Pulled from `--dart-define=VELOCITY_PAYWALL=...`. Anything that isn't
  /// the literal string `'false'` (case-insensitive) leaves the paywall on,
  /// so accidental misspellings fail safe.
  static const String _raw = String.fromEnvironment(
    'VELOCITY_PAYWALL',
    defaultValue: 'true',
  );

  static bool get enabled => _raw.toLowerCase() != 'false';
}

/// Returns `true` if the current user should be treated as Pro. Combines
/// the live setting with the build-time paywall toggle so every gating site
/// flows through one chokepoint.
bool isProUnlocked(SettingsModel settings) =>
    !PaywallConfig.enabled || settings.isPro;

bool isProUnlockedForUser(User? user) =>
    !PaywallConfig.enabled || (user?.isPro ?? false);
