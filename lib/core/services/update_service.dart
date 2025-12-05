import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:toastification/toastification.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';
import 'package:velocity/features/settings/presentation/providers/settings_provider.dart';

class UpdateService {
  static const String _releasesUrl =
      'https://api.github.com/repos/Sohmteee/Velocity/releases/latest';

  Future<void> checkForUpdates(BuildContext context, WidgetRef ref) async {
    try {
      // 0. Check if updates are enabled in settings
      final settings = ref.read(settingsProvider);
      if (!settings.checkForUpdates) return;

      // 1. Get current app version
      final packageInfo = await PackageInfo.fromPlatform();
      final currentVersion = packageInfo.version;

      // 2. Fetch latest release from GitHub
      final response = await http.get(Uri.parse(_releasesUrl));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final String tagName = data['tag_name']; // e.g., "v1.0.0"
        final String htmlUrl = data['html_url'];

        // 3. Compare versions
        // Remove 'v' prefix if present
        final cleanTagName = tagName.startsWith('v')
            ? tagName.substring(1)
            : tagName;

        if (_isNewerVersion(currentVersion, cleanTagName)) {
          // 4. Show notification
          if (context.mounted) {
            _showUpdateNotification(context, cleanTagName, htmlUrl);
          }
        }
      }
    } catch (e) {
      // Silently fail, as this is a background check
      debugPrint('Error checking for updates: $e');
    }
  }

  bool _isNewerVersion(String current, String latest) {
    // Remove build number if present (e.g., 1.0.0+1 -> 1.0.0)
    final currentBase = current.split('+')[0];
    final latestBase = latest.split('+')[0];

    List<int> currentParts = currentBase.split('.').map(int.parse).toList();
    List<int> latestParts = latestBase.split('.').map(int.parse).toList();

    for (int i = 0; i < latestParts.length; i++) {
      // If current version has fewer parts, treat missing parts as 0
      // But usually versions are x.y.z
      final currentPart = i < currentParts.length ? currentParts[i] : 0;
      final latestPart = latestParts[i];

      if (latestPart > currentPart) return true;
      if (latestPart < currentPart) return false;
    }
    return false;
  }

  void _showUpdateNotification(
    BuildContext context,
    String newVersion,
    String url,
  ) {
    toastification.show(
      context: context,
      type: ToastificationType.info,
      style: ToastificationStyle.flat,
      title: Text('Update Available', style: TextStyle(fontSize: 18.sp)),
      description: Text(
        'A new version ($newVersion) of Velocity is available. Click to download',
        style: TextStyle(
          fontSize: 16.sp,
          color: context.semanticColors.textPrimary.withOpacity(0.8),
        ),
      ),
      alignment: Alignment.bottomRight,
      autoCloseDuration: const Duration(seconds: 10),
      icon: SvgPicture.asset(
        'assets/svg/update.svg',
        width: 24.sp,
        height: 24.sp,
        colorFilter: ColorFilter.mode(
          context.semanticColors.primary,
          BlendMode.srcIn,
        ),
      ),
      primaryColor: context.semanticColors.primary,
      backgroundColor: context.semanticColors.background,
      foregroundColor: context.semanticColors.textPrimary,
      callbacks: ToastificationCallbacks(
        onTap: (toastItem) {
          _launchUrl(url);
        },
      ),
    );
  }

  Future<void> _launchUrl(String url) async {
    try {
      if (!await launchUrl(Uri.parse(url))) {
        debugPrint('UpdateService: Could not launch $url');
      }
    } catch (e) {
      debugPrint('UpdateService: Error launching URL: $e');
    }
  }
}
