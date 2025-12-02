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
      autoCloseDuration: const Duration(seconds: 4),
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
      backgroundColor: context.semanticColors.cardBackground,
      foregroundColor: context.semanticColors.textPrimary,
      margin: EdgeInsets.only(bottom: 20.h, right: 20.w),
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
  }) {
    show(
      context,
      title: title,
      message: message,
      type: ToastificationType.info,
    );
  }
}
