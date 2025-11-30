import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:gitpilot/core/utils/responsive.dart';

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
      backgroundColor: const Color(0xFF1E1E1E),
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
                  Icons.arrow_back,
                  color: Colors.white70,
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
                    color: Colors.white,
                    fontSize: 32.sp,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                16.sH,
                Text(
                  'Select a folder to start tracking with GitPilot',
                  style: TextStyle(color: Colors.white54, fontSize: 16.sp),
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
                            ? const Color(0xFF37373D)
                            : const Color(0xFF252526),
                        borderRadius: BorderRadius.circular(16.r),
                        border: Border.all(
                          color: _isHovering
                              ? Colors.blueAccent
                              : Colors.white10,
                          width: 2,
                        ),
                        boxShadow: _isHovering
                            ? [
                                BoxShadow(
                                  color: Colors.blueAccent.withValues(
                                    alpha: 0.2,
                                  ),
                                  blurRadius: 20,
                                  offset: const Offset(0, 4),
                                ),
                              ]
                            : [],
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.create_new_folder_outlined,
                            size: 64.sp,
                            color: _isHovering
                                ? Colors.blueAccent
                                : Colors.white24,
                          ),
                          24.sH,
                          Text(
                            'Browse Folder',
                            style: TextStyle(
                              color: _isHovering
                                  ? Colors.white
                                  : Colors.white70,
                              fontSize: 18.sp,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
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
