import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';
import 'package:velocity/features/auth/data/services/auth_service.dart';

class LoginScreen extends ConsumerWidget {
  final VoidCallback? onLoginSuccess;

  const LoginScreen({
    super.key,
    this.onLoginSuccess,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
                'Sign in to sync your settings and unlock premium features.',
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
                child: ElevatedButton.icon(
                  onPressed: () async {
                    try {
                      await ref.read(authServiceProvider).signInWithGithub();
                      if (context.mounted) {
                        Navigator.pop(context);
                        onLoginSuccess?.call();
                      }
                    } catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Failed to sign in: $e'),
                            backgroundColor: Colors.red,
                          ),
                        );
                      }
                    }
                  },
                  icon: SvgPicture.asset(
                    'assets/svg/github.svg',
                    width: 20.sp,
                    colorFilter: const ColorFilter.mode(
                      Colors.white,
                      BlendMode.srcIn,
                    ),
                  ),
                  label: Text(
                    'Sign in with GitHub',
                    style: GoogleFonts.lexend(
                      fontSize: 16.sp,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: context.semanticColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8.r),
                    ),
                  ),
                ),
              ),
              16.sH,
              TextButton(
                onPressed: () {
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
