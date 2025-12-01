import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';

class ConnectRepoScreen extends StatefulWidget {
  final Function(String) onConnect;
  final VoidCallback onSkip;

  const ConnectRepoScreen({
    super.key,
    required this.onConnect,
    required this.onSkip,
    this.onConnectToGitHub,
  });

  final VoidCallback? onConnectToGitHub;

  @override
  State<ConnectRepoScreen> createState() => _ConnectRepoScreenState();
}

class _ConnectRepoScreenState extends State<ConnectRepoScreen> {
  final TextEditingController _urlController = TextEditingController();

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 672.w, // max-w-2xl
        padding: EdgeInsets.symmetric(horizontal: 16.w),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Icon
            Container(
              width: 64.w,
              height: 64.w,
              padding: EdgeInsets.all(16.w),
              decoration: BoxDecoration(
                color: context.semanticColors.primaryWithOpacity,
                borderRadius: BorderRadius.circular(12.r),
              ),
              child: SvgPicture.asset(
                'assets/svg/link.svg',
                colorFilter: ColorFilter.mode(
                  context.semanticColors.primary,
                  BlendMode.srcIn,
                ),
              ),
            ),
            24.sH,
            // Title
            Text(
              'Connect Your Repository',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: context.semanticColors.textPrimary,
                fontSize: 36.sp, // text-4xl
                fontWeight: FontWeight.w900,
                letterSpacing: -1.0,
              ),
            ),
            8.sH,
            // Description
            Text(
              'Your local repository is initialized. Now, enter the remote GitHub URL to connect.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: context.semanticColors.textSecondary,
                fontSize: 16.sp,
                height: 1.5,
              ),
            ),
            32.sH,
            // Input Field
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: context.semanticColors.cardBackground,
                borderRadius: BorderRadius.circular(12.r),
                border: Border.all(color: context.semanticColors.border),
              ),
              child: TextField(
                controller: _urlController,
                style: TextStyle(
                  color: context.semanticColors.textPrimary,
                  fontSize: 18.sp,
                ),
                decoration: InputDecoration(
                  hintText: 'https://github.com/user/repository.git',
                  hintStyle: TextStyle(
                    color: context.semanticColors.textSecondary,
                    fontSize: 18.sp,
                  ),
                  prefixIcon: Padding(
                    padding: EdgeInsets.all(12.w),
                    child: SvgPicture.asset(
                      'assets/svg/github.svg',
                      width: 20.sp,
                      height: 20.sp,
                      colorFilter: ColorFilter.mode(
                        context.semanticColors.textSecondary,
                        BlendMode.srcIn,
                      ),
                    ),
                  ),
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 16.w,
                    vertical: 16.h,
                  ),
                ),
              ),
            ),
            16.sH,
            // Button
            SizedBox(
              width: 480.w,
              height: 48.h,
              child: ElevatedButton.icon(
                onPressed: () {
                  if (_urlController.text.isNotEmpty) {
                    widget.onConnect(_urlController.text);
                  }
                },
                icon: SvgPicture.asset(
                  'assets/svg/link.svg',
                  width: 20.sp,
                  height: 20.sp,
                  colorFilter: const ColorFilter.mode(
                    Colors.white,
                    BlendMode.srcIn,
                  ),
                ),
                label: Text(
                  'Connect Repository',
                  style: TextStyle(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: context.semanticColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8.r),
                  ),
                  elevation: 0,
                ),
              ),
            ),
            ),
            16.sH,
            // Connect to GitHub Button
            if (widget.onConnectToGitHub != null) ...[
              SizedBox(
                width: 480.w,
                height: 48.h,
                child: OutlinedButton.icon(
                  onPressed: widget.onConnectToGitHub,
                  icon: SvgPicture.asset(
                    'assets/svg/github.svg',
                    width: 20.sp,
                    height: 20.sp,
                    colorFilter: ColorFilter.mode(
                      context.semanticColors.textPrimary,
                      BlendMode.srcIn,
                    ),
                  ),
                  label: Text(
                    'Connect to GitHub',
                    style: TextStyle(
                      fontSize: 16.sp,
                      fontWeight: FontWeight.bold,
                      color: context.semanticColors.textPrimary,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: context.semanticColors.border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8.r),
                    ),
                  ),
                ),
              ),
              16.sH,
            ],
            // Skip Link
            TextButton(
              onPressed: widget.onSkip,
              child: Text(
                'Skip for now',
                style: TextStyle(
                  color: context.semanticColors.textSecondary,
                  fontSize: 14.sp,
                ),
              ),
            ),
          ],
        ),
      ),
    )
  }
}
