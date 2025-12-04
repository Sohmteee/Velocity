import 'package:bitsdojo_window/bitsdojo_window.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:velocity/core/providers/ui_providers.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';

class WindowTitleBar extends ConsumerWidget {
  const WindowTitleBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      height: 38,
      color: context.semanticColors.background,
      child: Container(
        color: context.semanticColors.sidebarBackground,
        child: Row(
          children: [
            Material(
              color: Colors.transparent,
              child: Padding(
                padding: 16.padL + 8.padR,
                child: InkWell(
                  highlightColor: Colors.transparent,
                  splashColor: Colors.transparent,
                  onTap: () {
                    ref.read(sidebarCollapsedProvider.notifier).toggle();
                  },
                  child: SvgPicture.asset(
                    'assets/svg/sidebar.svg',
                    height: 20.sp,
                    color: context.semanticColors.textSecondary,
                  ),
                ),
              ),
            ),
            Expanded(child: MoveWindow()),
            const WindowButtons(),
          ],
        ),
      ),
    );
  }
}

class WindowButtons extends StatelessWidget {
  const WindowButtons({super.key});

  @override
  Widget build(BuildContext context) {
    final buttonColors = WindowButtonColors(
      iconNormal: context.semanticColors.textSecondary,
      mouseOver: context.semanticColors.hoverBackground,
      mouseDown: context.semanticColors.primaryWithOpacity,
      iconMouseOver: context.semanticColors.textPrimary,
      iconMouseDown: context.semanticColors.textPrimary,
    );

    final closeButtonColors = WindowButtonColors(
      mouseOver: const Color(0xFFD32F2F),
      mouseDown: const Color(0xFFB71C1C),
      iconNormal: context.semanticColors.textSecondary,
      iconMouseOver: Colors.white,
    );

    return Row(
      children: [
        MinimizeWindowButton(colors: buttonColors),
        MaximizeWindowButton(colors: buttonColors),
        CloseWindowButton(colors: closeButtonColors),
      ],
    );
  }
}
