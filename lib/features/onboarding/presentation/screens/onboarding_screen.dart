import 'package:avatar_glow/avatar_glow.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_svg/svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:velocity/core/providers/ui_providers.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';
import 'package:velocity/features/settings/presentation/providers/settings_provider.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentIndex = 0;

  final List<OnboardingSlide> _slides = [
    OnboardingSlide(
      title: 'Welcome to Velocity',
      description:
          'Velocity streamlines your workflow, automates mundane tasks, and keeps your projects perfectly organized, right from your personalized dashboard.',
      imagePath: 'assets/home.png',
    ),
    OnboardingSlide(
      title: 'Your Intelligent Auto-Pilot',
      description:
          'Velocity monitors your work, crafts smart commit messages with AI, and automatically commits and pushes your changes, keeping your repository up-to-date without interrupting your flow.',
      imagePath: 'assets/ai-commit.jpeg',
    ),
    OnboardingSlide(
      title: 'Stay in Flow, Stay in Control',
      description:
          'Review changes at a glance, manage multiple repositories with tabs, and work confidently with auto-saving. Velocity keeps you in control, ensuring your focus remains on coding.',
      imagePath: 'assets/project-overview.png',
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _onPageChanged(int index) {
    setState(() {
      _currentIndex = index;
    });
  }

  Future<void> _completeOnboarding() async {
    final repository = ref.read(settingsRepositoryProvider);
    await repository.setHasSeenOnboarding(true);

    // Update the provider to switch view in main.dart
    ref.read(onboardingCompletedProvider.notifier).state = true;
  }

  void _onContinue() {
    if (_currentIndex < _slides.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    } else {
      _completeOnboarding();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.semanticColors.background,
      body: Row(
        children: [
          // Left Column: Content
          Expanded(
            flex: 2,
            child: Padding(
              padding: EdgeInsets.all(48.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  24.sH,
                  // Logo or Header (Optional, kept minimal as per design)
                  Center(
                    child: AvatarGlow(
                      glowColor: context.semanticColors.primary,
                      glowRadiusFactor: 0.2,
                      child: Container(
                        padding: 12.padAll,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: context.semanticColors.sidebarBackground,
                        ),
                        child: SvgPicture.asset(
                          'assets/svg/icon.svg',
                          height: 128.h,
                        ),
                      ),
                    ),
                  ),
                  const Spacer(),

                  // PageView for Text
                  SizedBox(
                    height: 200.h,
                    child: PageView.builder(
                      controller: _pageController,
                      onPageChanged: _onPageChanged,
                      itemCount: _slides.length,
                      itemBuilder: (context, index) {
                        final slide = _slides[index];
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                                  slide.title,
                                  style: GoogleFonts.lexend(
                                    fontSize: 32.sp,
                                    fontWeight: FontWeight.w900,
                                    color: context.semanticColors.textPrimary,
                                    height: 1.1,
                                    letterSpacing: -1.0,
                                  ),
                                )
                                .animate()
                                .fadeIn(duration: 600.ms)
                                .slideY(begin: -0.2, end: 0),
                            16.verticalSpace,
                            Text(
                                  slide.description,
                                  style: GoogleFonts.lexend(
                                    fontSize: 16.sp,
                                    fontWeight: FontWeight.w400,
                                    color: context.semanticColors.textSecondary,
                                    height: 1.5,
                                  ),
                                )
                                .animate()
                                .fadeIn(duration: 600.ms, delay: 100.ms)
                                .slideY(begin: 0.2, end: 0),
                          ],
                        );
                      },
                    ),
                  ),

                  const Spacer(),

                  // Bottom Controls
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Page Indicator
                      Row(
                        children: List.generate(
                          _slides.length,
                          (index) => AnimatedContainer(
                            duration: const Duration(milliseconds: 300),
                            margin: EdgeInsets.only(right: 8.w),
                            height: 8.h,
                            width: _currentIndex == index ? 24.w : 8.w,
                            decoration: BoxDecoration(
                              color: _currentIndex == index
                                  ? context.semanticColors.primary
                                  : context.semanticColors.border,
                              borderRadius: BorderRadius.circular(4.r),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  32.verticalSpace,

                  // Buttons Row
                  Row(
                    children: [
                      // Skip Button (Left)
                      TextButton(
                        onPressed: _completeOnboarding,
                        style: TextButton.styleFrom(
                          foregroundColor: context.semanticColors.textSecondary,
                          padding: EdgeInsets.symmetric(
                            horizontal: 24.w,
                            vertical: 16.h,
                          ),
                        ),
                        child: Text(
                          'Skip Onboarding',
                          style: GoogleFonts.lexend(
                            fontSize: 14.sp,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const Spacer(),
                      // Continue Button (Right)
                      ElevatedButton(
                        onPressed: _onContinue,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: context.semanticColors.primary,
                          foregroundColor: Colors.white,
                          padding: EdgeInsets.symmetric(
                            horizontal: 32.w,
                            vertical: 16.h,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8.r),
                          ),
                          elevation: 0,
                        ),
                        child: Text(
                          _currentIndex == _slides.length - 1
                              ? 'Get Started'
                              : 'Continue',
                          style: GoogleFonts.lexend(
                            fontSize: 14.sp,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // Right Column: Image
          Expanded(
            flex: 3,
            child: Container(
              color: context
                  .semanticColors
                  .sidebarBackground, // Slightly different bg
              child: Center(
                child: Padding(
                  padding: EdgeInsets.all(32.w),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 500),
                    transitionBuilder:
                        (Widget child, Animation<double> animation) {
                          return FadeTransition(
                            opacity: animation,
                            child: child,
                          );
                        },
                    child: Container(
                      key: ValueKey<String>(_slides[_currentIndex].imagePath),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12.r),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.2),
                            blurRadius: 20,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12.r),
                        child: Image.asset(
                          _slides[_currentIndex].imagePath,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class OnboardingSlide {
  final String title;
  final String description;
  final String imagePath;

  OnboardingSlide({
    required this.title,
    required this.description,
    required this.imagePath,
  });
}
