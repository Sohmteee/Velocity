import 'package:flutter/material.dart';
import 'package:toastification/toastification.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';

class SnackbarUtils {
  static void show(
    BuildContext context, {
    required String title,
    required String message,
    ToastificationType? type,
    Widget? icon,
    VoidCallback? onTap,
    Duration? duration,
  }) {
    toastification.show(
      context: context,
      type: type ?? ToastificationType.info,
      style: ToastificationStyle.fillColored,
      title: Text(
        title,
        style: TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 14.sp,
          color: context.semanticColors.textPrimary,
        ),
      ),
      description: Text(
        message,
        style: TextStyle(
          fontSize: 12.sp,
          color: context.semanticColors.textPrimary.withOpacity(0.8),
        ),
      ),
      alignment: Alignment.bottomRight,
      autoCloseDuration: duration ?? const Duration(seconds: 4),
      borderRadius: BorderRadius.circular(12.r),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.1),
          blurRadius: 16,
          offset: const Offset(0, 4),
        ),
      ],
      showProgressBar: false,
      dragToClose: true,
      icon: icon,
      backgroundColor: context.semanticColors.cardBackground,
      foregroundColor: context.semanticColors.textPrimary,
      margin: EdgeInsets.only(bottom: 20.h, right: 20.w),
      callbacks: ToastificationCallbacks(
        onTap: onTap != null ? (item) => onTap() : null,
      ),
    );
  }

  static void showSuccess(
    BuildContext context, {
    required String message,
    String title = 'Success',
  }) {
    show(
      context,
      title: title,
      message: message,
      type: ToastificationType.success,
    );
  }

  static void showError(
    BuildContext context, {
    required String message,
    String title = 'Error',
  }) {
    show(
      context,
      title: title,
      message: message,
      type: ToastificationType.error,
    );
  }

  static void showException(
    BuildContext context, {
    required dynamic exception,
    String title = 'Error',
  }) {
    String message;
    String finalTitle = title;

    final errorStr = exception.toString().toLowerCase();

    if (errorStr.contains('timeout') || errorStr.contains('timed out')) {
      finalTitle = 'Taking a while?';
      message =
          'The service is taking a bit longer than usual. We’ll try again shortly — check your connection just in case.';
    } else if (errorStr.contains('quota') ||
        errorStr.contains('rate limit') ||
        errorStr.contains('429') ||
        errorStr.contains('limit reached')) {
      finalTitle = 'API Break Time';
      message =
          "We've hit a temporary limit with the AI service. A quick break (about a minute) usually fixes this!";
    } else if (errorStr.contains('network') ||
        errorStr.contains('connection') ||
        errorStr.contains('host') ||
        errorStr.contains('enotfound') ||
        errorStr.contains('econnrefused')) {
      finalTitle = 'Network Hiccup';
      message =
          'Looks like we lost connection. Please double-check your internet and try again.';
    } else if (errorStr.contains('invalid api key') ||
        errorStr.contains('api_key_invalid') ||
        errorStr.contains('api key not valid') ||
        (errorStr.contains('401') && errorStr.contains('unauthorized'))) {
      finalTitle = 'Key Check Needed';
      message =
          'One of your AI keys seems to be invalid. Please double-check it in Settings → AI.';
    } else if (errorStr.contains('no ai api keys configured') ||
        errorStr.contains('no active provider')) {
      finalTitle = 'Setup Needed';
      message =
          'You haven’t added any AI API keys yet. Head over to Settings → AI to get started.';
    }
    // ----- Git-specific friendly mappings -----
    else if (errorStr.contains('non-fast-forward') ||
        errorStr.contains('fetch first')) {
      finalTitle = 'Push Rejected';
      message =
          'The remote has new commits. Pull first, then try pushing again.';
    } else if (errorStr.contains('authentication failed') ||
        errorStr.contains('invalid credentials')) {
      finalTitle = 'GitHub Sign-in Needed';
      message =
          'Sign in to GitHub again from the sidebar, or check that your token has push access.';
    } else if (errorStr.contains('no upstream branch')) {
      finalTitle = 'Branch Has No Upstream';
      message =
          'This branch hasn’t been published yet. Velocity will set the upstream automatically — try again.';
    } else if (errorStr.contains('nothing to commit')) {
      finalTitle = 'Nothing to Commit';
      message = 'There are no staged changes to commit.';
    } else {
      message = exception.toString().replaceAll('Exception: ', '');
    }

    showError(context, message: message, title: finalTitle);
  }

  static void showWarning(
    BuildContext context, {
    required String message,
    String title = 'Warning',
  }) {
    show(
      context,
      title: title,
      message: message,
      type: ToastificationType.warning,
    );
  }

  static void showInfo(
    BuildContext context, {
    required String message,
    String title = 'Info',
    Widget? icon,
    VoidCallback? onTap,
    Duration? duration,
  }) {
    show(
      context,
      title: title,
      message: message,
      type: ToastificationType.info,
      icon: icon,
      onTap: onTap,
      duration: duration,
    );
  }
}

