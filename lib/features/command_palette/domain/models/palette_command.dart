import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum CommandCategory {
  recent,
  navigation,
  git,
  app,
}

class PaletteCommand {
  final String id;
  final String label;
  final CommandCategory category;
  final String? shortcutLabel;
  final IconData? icon;
  final void Function(WidgetRef ref, BuildContext context) execute;

  const PaletteCommand({
    required this.id,
    required this.label,
    required this.category,
    this.shortcutLabel,
    this.icon,
    required this.execute,
  });
}
