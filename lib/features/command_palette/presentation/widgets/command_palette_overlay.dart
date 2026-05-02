import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:velocity/core/theme/semantic_theme_colors.dart';
import 'package:velocity/core/utils/responsive.dart';
import 'package:velocity/features/command_palette/domain/models/palette_command.dart';
import 'package:velocity/features/command_palette/presentation/providers/command_palette_providers.dart';
import 'package:velocity/features/command_palette/presentation/widgets/command_palette_item.dart';

class CommandPaletteOverlay extends ConsumerStatefulWidget {
  const CommandPaletteOverlay({super.key});

  @override
  ConsumerState<CommandPaletteOverlay> createState() =>
      _CommandPaletteOverlayState();
}

class _CommandPaletteOverlayState
    extends ConsumerState<CommandPaletteOverlay> {
  final _searchController = TextEditingController();
  final _searchFocusNode = FocusNode();
  final _scrollController = ScrollController();
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    // Reset query when palette opens
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(commandPaletteQueryProvider.notifier).state = '';
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    ref.read(commandPaletteQueryProvider.notifier).state = value;
    setState(() => _selectedIndex = 0);
  }

  void _executeSelected(List<FilteredCommand> commands) {
    if (commands.isEmpty) return;
    final command = commands[_selectedIndex].command;
    ref.read(recentCommandsProvider.notifier).addCommand(command.id);
    Navigator.of(context).pop();
    command.execute(ref, context);
  }

  void _ensureVisible(int index) {
    if (!_scrollController.hasClients) return;
    const itemHeight = 36.0; // approximate item height
    final offset = index * itemHeight;
    final viewportStart = _scrollController.offset;
    final viewportEnd =
        viewportStart + _scrollController.position.viewportDimension;

    if (offset < viewportStart) {
      _scrollController.animateTo(
        offset,
        duration: const Duration(milliseconds: 50),
        curve: Curves.easeOut,
      );
    } else if (offset + itemHeight > viewportEnd) {
      _scrollController.animateTo(
        offset + itemHeight - _scrollController.position.viewportDimension,
        duration: const Duration(milliseconds: 50),
        curve: Curves.easeOut,
      );
    }
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }

    final commands = ref.read(filteredCommandsProvider);

    if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
      setState(() {
        _selectedIndex = (_selectedIndex + 1).clamp(0, commands.length - 1);
      });
      _ensureVisible(_selectedIndex);
      return KeyEventResult.handled;
    }

    if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
      setState(() {
        _selectedIndex = (_selectedIndex - 1).clamp(0, commands.length - 1);
      });
      _ensureVisible(_selectedIndex);
      return KeyEventResult.handled;
    }

    if (event.logicalKey == LogicalKeyboardKey.enter) {
      _executeSelected(commands);
      return KeyEventResult.handled;
    }

    if (event.logicalKey == LogicalKeyboardKey.escape) {
      Navigator.of(context).pop();
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final commands = ref.watch(filteredCommandsProvider);
    final colors = context.semanticColors;

    // Clamp selectedIndex if list shrank
    if (_selectedIndex >= commands.length && commands.isNotEmpty) {
      _selectedIndex = commands.length - 1;
    }

    return Focus(
      onKeyEvent: _handleKeyEvent,
      child: GestureDetector(
        onTap: () => Navigator.of(context).pop(),
        behavior: HitTestBehavior.opaque,
        child: Align(
          alignment: Alignment.topCenter,
          child: Padding(
            padding: EdgeInsets.only(top: 80.h),
            child: GestureDetector(
              onTap: () {}, // absorb taps inside palette
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12.r),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                  child: Material(
                    elevation: 8,
                    borderRadius: BorderRadius.circular(12.r),
                    color: colors.cardBackground.withOpacity(0.85),
                    child: Container(
                      width: 520.w,
                      constraints: BoxConstraints(maxHeight: 420.h),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12.r),
                        border: Border.all(color: colors.border),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildSearchHeader(colors),
                          Divider(height: 1, color: colors.border),
                          _buildCommandList(commands, colors),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSearchHeader(SemanticThemeColors colors) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 4.h),
      child: Row(
        children: [
          Icon(
            Iconsax.search_normal_copy,
            size: 18.sp,
            color: colors.textSecondary,
          ),
          10.sW,
          Expanded(
            child: TextField(
              controller: _searchController,
              focusNode: _searchFocusNode,
              autofocus: true,
              style: TextStyle(
                color: colors.textPrimary,
                fontSize: 14.sp,
              ),
              decoration: InputDecoration(
                hintText: 'Type a command...',
                hintStyle: TextStyle(
                  color: colors.textSecondary,
                  fontSize: 14.sp,
                ),
                border: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(vertical: 10.h),
                isDense: true,
              ),
              onChanged: _onQueryChanged,
            ),
          ),
          8.sW,
          Container(
            padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
            decoration: BoxDecoration(
              color: colors.hoverBackground,
              borderRadius: BorderRadius.circular(4.r),
              border: Border.all(color: colors.border, width: 0.5),
            ),
            child: Text(
              'Esc',
              style: TextStyle(
                color: colors.textSecondary,
                fontSize: 11.sp,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCommandList(
    List<FilteredCommand> commands,
    SemanticThemeColors colors,
  ) {
    if (commands.isEmpty) {
      return Padding(
        padding: EdgeInsets.all(24.w),
        child: Text(
          'No matching commands',
          style: TextStyle(
            color: colors.textSecondary,
            fontSize: 13.sp,
          ),
        ),
      );
    }

    final query = ref.read(commandPaletteQueryProvider);
    final showHeaders = query.isEmpty;

    return Flexible(
      child: ListView.builder(
        controller: _scrollController,
        shrinkWrap: true,
        padding: EdgeInsets.symmetric(vertical: 4.h),
        itemCount: _itemCount(commands, showHeaders),
        itemBuilder: (context, index) {
          if (showHeaders) {
            return _buildWithHeaders(commands, index, colors);
          }
          return CommandPaletteItem(
            key: ValueKey(commands[index].command.id),
            command: commands[index].command,
            isSelected: index == _selectedIndex,
            matchResult: commands[index].match,
            onTap: () {
              setState(() => _selectedIndex = index);
              _executeSelected(commands);
            },
          );
        },
      ),
    );
  }

  // -- Grouped layout helpers ------------------------------------------------

  int _itemCount(List<FilteredCommand> commands, bool showHeaders) {
    if (!showHeaders) return commands.length;
    // Count unique categories for headers
    final categories = <CommandCategory>{};
    int headerCount = 0;
    for (final cmd in commands) {
      if (categories.add(cmd.command.category)) headerCount++;
    }
    return commands.length + headerCount;
  }

  Widget _buildWithHeaders(
    List<FilteredCommand> commands,
    int index,
    SemanticThemeColors colors,
  ) {
    // Walk through commands, inserting category headers
    int offset = 0;
    CommandCategory? lastCategory;

    for (int i = 0; i < commands.length; i++) {
      final cat = commands[i].command.category;
      if (cat != lastCategory) {
        // This is a header position
        if (offset == index) {
          return _buildCategoryHeader(cat, colors);
        }
        offset++;
        lastCategory = cat;
      }
      if (offset == index) {
        // Map index back to command index for selection
        final cmdIndex = i;
        return CommandPaletteItem(
          key: ValueKey(commands[i].command.id),
          command: commands[i].command,
          isSelected: _selectedIndexMapsTo(commands, cmdIndex),
          matchResult: commands[i].match,
          onTap: () {
            setState(() => _selectedIndex = cmdIndex);
            _executeSelected(commands);
          },
        );
      }
      offset++;
    }

    return const SizedBox.shrink();
  }

  bool _selectedIndexMapsTo(List<FilteredCommand> commands, int cmdIndex) {
    // When showing headers, _selectedIndex still refers to the command list
    return cmdIndex == _selectedIndex;
  }

  Widget _buildCategoryHeader(
    CommandCategory category,
    SemanticThemeColors colors,
  ) {
    final label = switch (category) {
      CommandCategory.recent => 'Recently Used',
      CommandCategory.navigation => 'Navigation',
      CommandCategory.git => 'Git',
      CommandCategory.app => 'App',
    };

    return Padding(
      padding: EdgeInsets.only(
        left: 14.w,
        right: 14.w,
        top: 8.h,
        bottom: 4.h,
      ),
      child: Text(
        label,
        style: TextStyle(
          color: colors.textSecondary,
          fontSize: 11.sp,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}
