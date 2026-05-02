import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';

class NewProjectScreen extends StatefulWidget {
  final Function(String) onProjectSelected;
  final VoidCallback? onCancel;

  const NewProjectScreen({
    super.key,
    required this.onProjectSelected,
    this.onCancel,
  });

  @override
  State<NewProjectScreen> createState() => _NewProjectScreenState();
}

class _NewProjectScreenState extends State<NewProjectScreen> {
  bool _isHovering = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.semanticColors.background,
      body: Stack(
        children: [
          // Back Button (if applicable)
          if (widget.onCancel != null)
            Positioned(
              top: 24.h,
              left: 24.w,
              child: IconButton(
                onPressed: widget.onCancel,
                icon: Icon(
                  Iconsax.arrow_left_copy,
                  color: context.semanticColors.textSecondary,
                  size: 24.sp,
                ),
                tooltip: 'Back to Project',
              ),
            ),

          Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'Add New Project',
                  style: TextStyle(
                    color: context.semanticColors.textPrimary,
                    fontSize: 32.sp,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                16.sH,
                Text(
                  'Select a folder to start tracking with Velocity',
                  style: TextStyle(
                    color: context.semanticColors.textSecondary,
                    fontSize: 16.sp,
                  ),
                ),
                48.sH,
                MouseRegion(
                  onEnter: (_) => setState(() => _isHovering = true),
                  onExit: (_) => setState(() => _isHovering = false),
                  child: GestureDetector(
                    onTap: _pickFolder,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: 400.w,
                      height: 250.h,
                      decoration: BoxDecoration(
                        color: _isHovering
                            ? context.semanticColors.hoverBackground
                            : context.semanticColors.cardBackground,
                        borderRadius: BorderRadius.circular(16.r),
                        border: Border.all(
                          color: _isHovering
                              ? context.semanticColors.primary
                              : context.semanticColors.border,
                          width: 2,
                        ),
                        boxShadow: _isHovering
                            ? [
                                BoxShadow(
                                  color: context.semanticColors.primary
                                      .withValues(alpha: 0.2),
                                  blurRadius: 20,
                                  offset: const Offset(0, 4),
                                ),
                              ]
                            : [],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pickFolder() async {
    final String? selectedDirectory = await FilePicker.platform
        .getDirectoryPath();
    if (selectedDirectory != null) {
      widget.onProjectSelected(selectedDirectory);
    }
  }
}
