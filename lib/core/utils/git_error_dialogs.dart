import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:velocity/core/services/git_service.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';
import 'package:velocity/core/utils/snackbar_utils.dart';

class GitErrorDialogs {
  static Future<void> showDubiousOwnershipDialog(
    BuildContext context,
    GitDubiousOwnershipException exception,
    GitService gitService,
    VoidCallback onFixed, {
    required bool autoFixEnabled,
    required Function(bool) onAutoFixChanged,
  }) async {
    final bool? result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _DubiousOwnershipDialog(
        exception: exception,
        gitService: gitService,
        autoFixEnabled: autoFixEnabled,
        onAutoFixChanged: onAutoFixChanged,
      ),
    );

    if (result == true) {
      onFixed();
    }
  }
}

class _DubiousOwnershipDialog extends StatefulWidget {
  final GitDubiousOwnershipException exception;
  final GitService gitService;
  final bool autoFixEnabled;
  final Function(bool) onAutoFixChanged;

  const _DubiousOwnershipDialog({
    required this.exception,
    required this.gitService,
    required this.autoFixEnabled,
    required this.onAutoFixChanged,
  });

  @override
  State<_DubiousOwnershipDialog> createState() =>
      _DubiousOwnershipDialogState();
}

class _DubiousOwnershipDialogState extends State<_DubiousOwnershipDialog> {
  bool _isFixing = false;
  late bool _autoFixEnabled;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _autoFixEnabled = widget.autoFixEnabled;
  }

  Future<void> _handleFix() async {
    setState(() {
      _isFixing = true;
      _errorMessage = null;
    });

    try {
      await widget.gitService.fixDubiousOwnership(widget.exception.path);
      if (mounted) {
        Navigator.of(context).pop(true);
        SnackbarUtils.showSuccess(
          context,
          message: 'Repository ownership mismatch resolved!',
          title: 'Success',
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isFixing = false;
          _errorMessage = e.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: context.semanticColors.background,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24.r),
        side: BorderSide(
          color:
              (_errorMessage != null
                      ? context.semanticColors.error
                      : context.semanticColors.error.withOpacity(0.2))
                  .withOpacity(0.2),
          width: 1,
        ),
      ),
      insetPadding: 24.padAll,
      contentPadding: EdgeInsets.zero,
      content: Container(
        width: 550.w,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24.r),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              context.semanticColors.error.withOpacity(0.03),
              context.semanticColors.background,
            ],
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Container(
              padding: 24.padAll,
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: context.semanticColors.border,
                    width: 1,
                  ),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: 12.padAll,
                    decoration: BoxDecoration(
                      color: context.semanticColors.error.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Iconsax.security_safe_copy,
                      color: context.semanticColors.error,
                      size: 24.sp,
                    ),
                  ),
                  SizedBox(width: 16.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Security Resolution Required',
                          style: GoogleFonts.lexend(
                            color: context.semanticColors.textPrimary,
                            fontSize: 20.sp,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'Git Ownership Check Failure',
                          style: GoogleFonts.lexend(
                            color: context.semanticColors.textSecondary,
                            fontSize: 13.sp,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            Padding(
              padding: 24.padAll,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Git has detected that this repository is owned by a different user or group. For security, Git restricts operations on such repositories until they are explicitly trusted.',
                    style: GoogleFonts.lexend(
                      color: context.semanticColors.textPrimary.withOpacity(
                        0.9,
                      ),
                      fontSize: 14.sp,
                      height: 1.5,
                    ),
                  ),
                  if (_errorMessage != null) ...[
                    SizedBox(height: 16.h),
                    Container(
                      padding: 12.padAll,
                      decoration: BoxDecoration(
                        color: context.semanticColors.error.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12.r),
                        border: Border.all(
                          color: context.semanticColors.error.withOpacity(0.3),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Iconsax.danger_copy,
                            color: context.semanticColors.error,
                            size: 18.sp,
                          ),
                          SizedBox(width: 12.w),
                          Expanded(
                            child: Text(
                              _errorMessage!,
                              style: GoogleFonts.lexend(
                                color: context.semanticColors.error,
                                fontSize: 13.sp,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  SizedBox(height: 24.h),

                  // Path Label
                  Text(
                    'REPOSITORY PATH',
                    style: GoogleFonts.lexend(
                      color: context.semanticColors.textSecondary,
                      fontSize: 10.sp,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.2,
                    ),
                  ),
                  SizedBox(height: 8.h),
                  Container(
                    width: double.infinity,
                    padding: 12.padAll,
                    decoration: BoxDecoration(
                      color: context.semanticColors.hoverBackground.withOpacity(
                        0.5,
                      ),
                      borderRadius: BorderRadius.circular(12.r),
                      border: Border.all(color: context.semanticColors.border),
                    ),
                    child: SelectableText(
                      widget.exception.path,
                      style: GoogleFonts.firaCode(
                        color: context.semanticColors.textPrimary,
                        fontSize: 12.sp,
                      ),
                    ),
                  ),

                  SizedBox(height: 24.h),

                  // Auto-fix Toggle
                  InkWell(
                    onTap: () {
                      setState(() {
                        _autoFixEnabled = !_autoFixEnabled;
                      });
                      widget.onAutoFixChanged(_autoFixEnabled);
                    },
                    borderRadius: BorderRadius.circular(12.r),
                    child: Container(
                      padding: EdgeInsets.symmetric(vertical: 8.h),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 24.w,
                            height: 24.w,
                            child: Checkbox(
                              value: _autoFixEnabled,
                              onChanged: (value) {
                                if (value != null) {
                                  setState(() {
                                    _autoFixEnabled = value;
                                  });
                                  widget.onAutoFixChanged(value);
                                }
                              },
                              activeColor: context.semanticColors.primary,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(4.r),
                              ),
                            ),
                          ),
                          SizedBox(width: 12.w),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Always resolve automatically',
                                  style: GoogleFonts.lexend(
                                    color: context.semanticColors.textPrimary,
                                    fontSize: 14.sp,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                Text(
                                  'Automatically trust directories with ownership mismatches',
                                  style: GoogleFonts.lexend(
                                    color: context.semanticColors.textSecondary,
                                    fontSize: 12.sp,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Footer
            Container(
              padding: 24.padAll,
              decoration: BoxDecoration(
                color: context.semanticColors.hoverBackground.withOpacity(0.3),
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(24.r),
                  bottomRight: Radius.circular(24.r),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _isFixing
                        ? null
                        : () => Navigator.of(context).pop(false),
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.symmetric(
                        horizontal: 20.w,
                        vertical: 12.h,
                      ),
                    ),
                    child: Text(
                      'Cancel',
                      style: GoogleFonts.lexend(
                        color: context.semanticColors.textSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  SizedBox(width: 12.w),
                  ElevatedButton(
                    onPressed: _isFixing ? null : _handleFix,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: context.semanticColors.primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                      padding: EdgeInsets.symmetric(
                        horizontal: 24.w,
                        vertical: 12.h,
                      ),
                      minimumSize: Size(160.w, 48.h),
                    ),
                    child: _isFixing
                        ? SizedBox(
                            width: 20.sp,
                            height: 20.sp,
                            child: const CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                Colors.white,
                              ),
                            ),
                          )
                        : Text(
                            'Resolve & Continue',
                            style: GoogleFonts.lexend(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
