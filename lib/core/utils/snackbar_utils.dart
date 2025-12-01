import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';
import 'package:flutter/material.dart';

class SnackbarUtils {
  static void show(
    BuildContext context, {
    required String title,
    required String message,
    ContentType? contentType,
  }) {
    final snackBar = SnackBar(
      elevation: 0,
      behavior: SnackBarBehavior.floating,
      backgroundColor: Colors.transparent,
      content: AwesomeSnackbarContent(
        title: title,
        message: message,
        contentType: contentType ?? ContentType.help,
      ),
    );

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(snackBar);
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
      contentType: ContentType.success,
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
      contentType: ContentType.failure,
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
      contentType: ContentType.warning,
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
      contentType: ContentType.help,
    );
  }
}
