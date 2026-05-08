import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';
import 'package:velocity/core/utils/snackbar_utils.dart';
import 'package:velocity/core/services/github_auth_service.dart';
import 'package:velocity/features/auth/data/services/auth_service.dart';
import 'package:velocity/features/auth/presentation/widgets/device_flow_dialog.dart';

class LoginScreen extends ConsumerStatefulWidget {
  final VoidCallback? onLoginSuccess;

  const LoginScreen({super.key, this.onLoginSuccess});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  bool _isLoading = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.semanticColors.background,
      body: Center(
        child: Container(
          width: 400.w,
          padding: 32.padAll,
          decoration: BoxDecoration(
            color: context.semanticColors.sidebarBackground,
            borderRadius: BorderRadius.circular(16.r),
            border: Border.all(color: context.semanticColors.border),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Logo or Icon
              SvgPicture.asset(
                'assets/svg/github.svg',
                width: 48.sp,
                colorFilter: ColorFilter.mode(
                  context.semanticColors.primary,
                  BlendMode.srcIn,
                ),
              ),
              24.sH,
              Text(
                'Welcome to Velocity',
                style: GoogleFonts.lexend(
                  fontSize: 24.sp,
                  fontWeight: FontWeight.bold,
                  color: context.semanticColors.textPrimary,
                ),
              ),
              8.sH,
              Text(
                'Sign in to sync your settings and unlock pro features.',
                textAlign: TextAlign.center,
                style: GoogleFonts.lexend(
                  fontSize: 14.sp,
                  color: context.semanticColors.textSecondary,
                ),
              ),
              32.sH,
              SizedBox(
                width: double.infinity,
                height: 48.h,
                child: ElevatedButton(
                  onPressed: _isLoading
                      ? null
                      : () async {
                          setState(() {
                            _isLoading = true;
                          });
                          try {
                            await ref.read(authServiceProvider).signInWithGithub(
                              acquireToken: () => runDeviceFlow(
                                context,
                                ref.read(gitHubAuthServiceProvider),
                              ),
                            );
                            if (mounted) {
                              Navigator.pop(context);
                              widget.onLoginSuccess?.call();
                            }
                          } catch (e) {
                            if (mounted) {
                              setState(() {
                                _isLoading = false;
                              });
                              SnackbarUtils.showError(
                                context,
                                message: 'Failed to sign in: $e',
                              );
                            }
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: context.semanticColors.primary,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: context.semanticColors.primary
                        .withOpacity(0.5),
                    disabledForegroundColor: Colors.white.withOpacity(0.5),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8.r),
                    ),
                  ),
                  child: _isLoading
                      ? Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SizedBox(
                              width: 20.sp,
                              height: 20.sp,
                              child: const CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            ),
                            12.sW,
                            Text(
                              'Signing in...',
                              style: GoogleFonts.lexend(
                                fontSize: 16.sp,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        )
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SvgPicture.asset(
                              'assets/svg/github.svg',
                              width: 20.sp,
                              colorFilter: const ColorFilter.mode(
                                Colors.white,
                                BlendMode.srcIn,
                              ),
                            ),
                            8.sW,
                            Text(
                              'Sign in with GitHub',
                              style: GoogleFonts.lexend(
                                fontSize: 16.sp,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                ),
              ),
              16.sH,
              TextButton(
                onPressed: _isLoading
                    ? null
                    : () {
                        Navigator.pop(context);
                      },
                child: Text(
                  'Skip for now',
                  style: GoogleFonts.lexend(
                    fontSize: 14.sp,
                    color: context.semanticColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
