import 'dart:io';
import 'dart:ui';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_iconly/flutter_iconly.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';
import 'package:velocity/core/utils/snackbar_utils.dart';
import 'package:velocity/features/auth/presentation/providers/auth_provider.dart';
import 'package:velocity/features/feedback/data/services/feedback_service.dart';
import 'package:velocity/features/feedback/domain/models/feedback_model.dart';

class FeedbackDialog extends ConsumerStatefulWidget {
  const FeedbackDialog({super.key});

  @override
  ConsumerState<FeedbackDialog> createState() => _FeedbackDialogState();
}

class _FeedbackDialogState extends ConsumerState<FeedbackDialog> {
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  FeedbackType _selectedType = FeedbackType.featureRequest;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  String? _screenshotPath;

  Future<void> _pickScreenshot() async {
    final result = await FilePicker.platform.pickFiles(type: FileType.image);

    if (result != null) {
      setState(() {
        _screenshotPath = result.files.single.path;
      });
    }
  }

  Future<void> _submit() async {
    if (_titleController.text.trim().isEmpty ||
        _descriptionController.text.trim().isEmpty) {
      SnackbarUtils.showWarning(context, message: 'Please fill in all fields.');
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final user = ref.read(currentUserProvider);
      final packageInfo = await PackageInfo.fromPlatform();

      final feedback = FeedbackModel(
        type: _selectedType,
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim(),
        userEmail: user?.email,
        metadata: {
          'platform': Platform.operatingSystem,
          'platformVersion': Platform.operatingSystemVersion,
          'appVersion': packageInfo.version,
          'buildNumber': packageInfo.buildNumber,
          'screenshot': _screenshotPath,
        },
      );

      await ref.read(feedbackServiceProvider).submitFeedback(feedback);

      if (mounted) {
        Navigator.of(context).pop();
        SnackbarUtils.showSuccess(
          context,
          message: 'Thank you for your feedback!',
        );
      }
    } catch (e) {
      if (mounted) {
        SnackbarUtils.showError(
          context,
          message: 'Failed to submit feedback. Please try again.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 24.h),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24.r),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Container(
            width: 600.w,
            constraints: BoxConstraints(maxHeight: 700.h),
            decoration: BoxDecoration(
              color: context.semanticColors.background.withOpacity(0.85),
              borderRadius: BorderRadius.circular(24.r),
              border: Border.all(color: context.semanticColors.border),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.2),
                  blurRadius: 32,
                  offset: const Offset(0, 16),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildHeader(),
                Flexible(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.all(24.w),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildTypeSelector(),
                        24.sH,
                        _buildInputLabel('Title'),
                        8.sH,
                        _buildTextField(
                          controller: _titleController,
                          hint: 'Brief summary of your feedback',
                        ),
                        24.sH,
                        _buildInputLabel('Description'),
                        8.sH,
                        _buildTextField(
                          controller: _descriptionController,
                          hint: 'Tell us more details...',
                          maxLines: 6,
                        ),
                        24.sH,
                        _buildInputLabel('Screenshot (Optional)'),
                        8.sH,
                        _buildScreenshotPicker(),
                      ],
                    ),
                  ),
                ),
                _buildFooter(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: EdgeInsets.all(24.w),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: context.semanticColors.border),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Send Feedback',
                style: GoogleFonts.lexend(
                  fontSize: 20.sp,
                  fontWeight: FontWeight.bold,
                  color: context.semanticColors.textPrimary,
                ),
              ),
              4.sH,
              Text(
                'Help us improve Velocity.',
                style: GoogleFonts.lexend(
                  fontSize: 14.sp,
                  color: context.semanticColors.textSecondary,
                ),
              ),
            ],
          ),
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: Icon(
              Iconsax.close_circle_copy,
              color: context.semanticColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTypeSelector() {
    return Container(
      padding: EdgeInsets.all(4.w),
      decoration: BoxDecoration(
        color: context.semanticColors.sidebarBackground,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: context.semanticColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: _buildTypeOption(
              type: FeedbackType.featureRequest,
              label: 'Feature Request',
              icon: IconlyBold.star,
            ),
          ),
          Expanded(
            child: _buildTypeOption(
              type: FeedbackType.bug,
              label: 'Bug Report',
              icon: IconlyBold.danger,
            ),
          ),
          Expanded(
            child: _buildTypeOption(
              type: FeedbackType.other,
              label: 'Other',
              icon: IconlyBold.chat,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTypeOption({
    required FeedbackType type,
    required String label,
    required IconData icon,
  }) {
    final isSelected = _selectedType == type;
    return GestureDetector(
      onTap: () => setState(() => _selectedType = type),
      child: Container(
        padding: EdgeInsets.symmetric(vertical: 10.h),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(8.r)),
        child: Column(
          children: [
            Icon(
              icon,
              size: 20.sp,
              color: isSelected
                  ? context.semanticColors.primary
                  : context.semanticColors.textSecondary,
            ),
            4.sH,
            Text(
              label,
              style: GoogleFonts.lexend(
                fontSize: 12.sp,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                color: isSelected
                    ? context.semanticColors.textPrimary
                    : context.semanticColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInputLabel(String label) {
    return Text(
      label,
      style: GoogleFonts.lexend(
        fontSize: 14.sp,
        fontWeight: FontWeight.w500,
        color: context.semanticColors.textPrimary,
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
    int maxLines = 1,
  }) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      style: GoogleFonts.lexend(
        fontSize: 14.sp,
        color: context.semanticColors.textPrimary,
      ),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: GoogleFonts.lexend(
          fontSize: 14.sp,
          color: context.semanticColors.textSecondary.withOpacity(0.5),
        ),
        filled: true,
        fillColor: context.semanticColors.sidebarBackground,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12.r),
          borderSide: BorderSide(color: context.semanticColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12.r),
          borderSide: BorderSide(color: context.semanticColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12.r),
          borderSide: BorderSide(color: context.semanticColors.primary),
        ),
        contentPadding: EdgeInsets.all(16.w),
      ),
    );
  }

  Widget _buildScreenshotPicker() {
    return GestureDetector(
      onTap: _pickScreenshot,
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.all(16.w),
        decoration: BoxDecoration(
          color: context.semanticColors.sidebarBackground,
          borderRadius: BorderRadius.circular(12.r),
          border: Border.all(
            color: context.semanticColors.border,
            style: BorderStyle.solid,
          ),
        ),
        child: _screenshotPath != null
            ? Row(
                children: [
                  Icon(
                    IconlyBold.image,
                    color: context.semanticColors.primary,
                    size: 24.sp,
                  ),
                  12.sW,
                  Expanded(
                    child: Text(
                      _screenshotPath!.split(Platform.pathSeparator).last,
                      style: GoogleFonts.lexend(
                        fontSize: 14.sp,
                        color: context.semanticColors.textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    onPressed: () => setState(() => _screenshotPath = null),
                    icon: Icon(
                      Iconsax.close_circle_copy,
                      size: 20.sp,
                      color: context.semanticColors.textSecondary,
                    ),
                  ),
                ],
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    IconlyLight.image,
                    color: context.semanticColors.textSecondary,
                    size: 24.sp,
                  ),
                  8.sW,
                  Text(
                    'Click to attach a screenshot',
                    style: GoogleFonts.lexend(
                      fontSize: 14.sp,
                      color: context.semanticColors.textSecondary,
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildFooter() {
    return Container(
      padding: EdgeInsets.all(24.w),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: context.semanticColors.border)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              'Cancel',
              style: GoogleFonts.lexend(
                fontSize: 14.sp,
                color: context.semanticColors.textSecondary,
              ),
            ),
          ),
          16.sW,
          ElevatedButton(
            onPressed: _isSubmitting ? null : _submit,
            style: ElevatedButton.styleFrom(
              backgroundColor: context.semanticColors.primary,
              foregroundColor: Colors.white,
              padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 12.h),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8.r),
              ),
            ),
            child: _isSubmitting
                ? SizedBox(
                    width: 20.w,
                    height: 20.w,
                    child: const CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  )
                : Text(
                    'Submit Feedback',
                    style: GoogleFonts.lexend(
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
