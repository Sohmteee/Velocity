import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:velocity/core/providers/ui_providers.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';
import 'package:window_manager/window_manager.dart';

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
            const Expanded(child: DragToMoveArea(child: SizedBox.expand())),
            const WindowButtons(),
          ],
        ),
      ),
    );
  }
}

class WindowButtons extends StatefulWidget {
  const WindowButtons({super.key});

  @override
  State<WindowButtons> createState() => _WindowButtonsState();
}

class _WindowButtonsState extends State<WindowButtons> with WindowListener {
  bool _isMaximized = false;

  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);
    _checkMaximizedState();
  }

  @override
  void dispose() {
    windowManager.removeListener(this);
    super.dispose();
  }

  Future<void> _checkMaximizedState() async {
    final isMax = await windowManager.isMaximized();
    if (mounted) {
      setState(() => _isMaximized = isMax);
    }
  }

  @override
  void onWindowMaximize() {
    setState(() => _isMaximized = true);
  }

  @override
  void onWindowUnmaximize() {
    setState(() => _isMaximized = false);
  }

  @override
  void onWindowRestore() {
    setState(() => _isMaximized = false);
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _WindowButton(
          icon: Iconsax.minus_copy,
          iconSize: 16,
          hoverColor: context.semanticColors.hoverBackground,
          hoverIconColor: context.semanticColors.textPrimary,
          iconColor: context.semanticColors.textSecondary,
          onPressed: () => windowManager.minimize(),
          iconOffset: const Offset(0, -4),
        ),
        _WindowButton(
          icon: _isMaximized ? Iconsax.copy_copy : Iconsax.maximize_4_copy,
          iconSize: 14,
          hoverColor: context.semanticColors.hoverBackground,
          hoverIconColor: context.semanticColors.textPrimary,
          iconColor: context.semanticColors.textSecondary,
          onPressed: () async {
            if (_isMaximized) {
              await windowManager.unmaximize();
            } else {
              await windowManager.maximize();
            }
            // State will be updated via listener
          },
        ),
        _WindowButton(
          icon: Iconsax.close_square_copy,
          iconSize: 16,
          hoverColor: const Color(0xFFD32F2F),
          pressColor: const Color(0xFFB71C1C),
          hoverIconColor: Colors.white,
          iconColor: context.semanticColors.textSecondary,
          onPressed: () => windowManager.close(),
        ),
      ],
    );
  }
}

class _WindowButton extends StatefulWidget {
  final IconData icon;
  final double iconSize;
  final Color iconColor;
  final Color hoverColor;
  final Color? pressColor;
  final Color hoverIconColor;
  final VoidCallback onPressed;

  /// Optional vertical offset to visually center icons whose glyph
  /// doesn't sit at the center of its bounding box (e.g. minimize).
  final Offset iconOffset;

  const _WindowButton({
    required this.icon,
    required this.iconSize,
    required this.iconColor,
    required this.hoverColor,
    this.pressColor,
    required this.hoverIconColor,
    required this.onPressed,
    this.iconOffset = Offset.zero,
  });

  @override
  State<_WindowButton> createState() => _WindowButtonState();
}

class _WindowButtonState extends State<_WindowButton> {
  bool _isHovered = false;
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    Color bgColor = Colors.transparent;
    Color iconColor = widget.iconColor;

    if (_isPressed) {
      bgColor = widget.pressColor ?? widget.hoverColor;
      iconColor = widget.hoverIconColor;
    } else if (_isHovered) {
      bgColor = widget.hoverColor;
      iconColor = widget.hoverIconColor;
    }

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() {
        _isHovered = false;
        _isPressed = false;
      }),
      child: GestureDetector(
        onTapDown: (_) => setState(() => _isPressed = true),
        onTapUp: (_) => setState(() => _isPressed = false),
        onTapCancel: () => setState(() => _isPressed = false),
        onTap: widget.onPressed,
        child: Container(
          width: 46,
          height: 38,
          color: bgColor,
          child: Center(
            child: Transform.translate(
              offset: widget.iconOffset,
              child: Icon(widget.icon, size: widget.iconSize, color: iconColor),
            ),
          ),
        ),
      ),
    );
  }
}
