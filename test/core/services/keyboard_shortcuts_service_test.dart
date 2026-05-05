import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:velocity/core/services/keyboard_shortcuts_service.dart';

void main() {
  group('KeyboardShortcutsService.parseShortcut', () {
    test('parses "Ctrl+S" correctly', () {
      final result = KeyboardShortcutsService.parseShortcut('Ctrl+S');
      expect(result, isNotNull);
      expect(result!.trigger, LogicalKeyboardKey.keyS);
      expect(result.control, true);
      expect(result.shift, false);
      expect(result.alt, false);
      expect(result.meta, false);
    });

    test('parses "Ctrl+Shift+C" correctly', () {
      final result = KeyboardShortcutsService.parseShortcut('Ctrl+Shift+C');
      expect(result, isNotNull);
      expect(result!.trigger, LogicalKeyboardKey.keyC);
      expect(result.control, true);
      expect(result.shift, true);
    });

    test('parses "F1" (no modifiers)', () {
      final result = KeyboardShortcutsService.parseShortcut('F1');
      expect(result, isNotNull);
      expect(result!.trigger, LogicalKeyboardKey.f1);
      expect(result.control, false);
      expect(result.shift, false);
      expect(result.alt, false);
      expect(result.meta, false);
    });

    test('parses "Ctrl+," (comma key)', () {
      final result = KeyboardShortcutsService.parseShortcut('Ctrl+,');
      expect(result, isNotNull);
      expect(result!.trigger, LogicalKeyboardKey.comma);
      expect(result.control, true);
    });

    test('parses "Alt+N"', () {
      final result = KeyboardShortcutsService.parseShortcut('Alt+N');
      expect(result, isNotNull);
      expect(result!.trigger, LogicalKeyboardKey.keyN);
      expect(result.alt, true);
      expect(result.control, false);
    });

    test('parses "Cmd+K" (meta key)', () {
      final result = KeyboardShortcutsService.parseShortcut('Cmd+K');
      expect(result, isNotNull);
      expect(result!.trigger, LogicalKeyboardKey.keyK);
      expect(result.meta, true);
    });

    test('returns null for empty string', () {
      final result = KeyboardShortcutsService.parseShortcut('');
      expect(result, isNull);
    });

    test('returns null for unknown key name', () {
      final result = KeyboardShortcutsService.parseShortcut('Ctrl+Unknown');
      expect(result, isNull);
    });

    test('returns null when no trigger key (only modifiers)', () {
      final result = KeyboardShortcutsService.parseShortcut('Ctrl+Shift');
      expect(result, isNull);
    });

    test('handles case insensitivity', () {
      final result = KeyboardShortcutsService.parseShortcut('ctrl+shift+s');
      expect(result, isNotNull);
      expect(result!.trigger, LogicalKeyboardKey.keyS);
      expect(result.control, true);
      expect(result.shift, true);
    });

    test('parses all letters a-z', () {
      for (var i = 0; i < 26; i++) {
        final letter = String.fromCharCode('a'.codeUnitAt(0) + i);
        final result = KeyboardShortcutsService.parseShortcut(letter);
        expect(result, isNotNull, reason: 'Failed for letter: $letter');
      }
    });

    test('parses all digits 0-9', () {
      for (var i = 0; i <= 9; i++) {
        final result = KeyboardShortcutsService.parseShortcut('$i');
        expect(result, isNotNull, reason: 'Failed for digit: $i');
      }
    });

    test('parses function keys F1-F12', () {
      for (var i = 1; i <= 12; i++) {
        final result = KeyboardShortcutsService.parseShortcut('F$i');
        expect(result, isNotNull, reason: 'Failed for F$i');
      }
    });

    test('parses "enter"', () {
      final result = KeyboardShortcutsService.parseShortcut('enter');
      expect(result, isNotNull);
      expect(result!.trigger, LogicalKeyboardKey.enter);
    });

    test('parses "space"', () {
      final result = KeyboardShortcutsService.parseShortcut('space');
      expect(result, isNotNull);
      expect(result!.trigger, LogicalKeyboardKey.space);
    });

    test('parses "tab"', () {
      final result = KeyboardShortcutsService.parseShortcut('tab');
      expect(result, isNotNull);
      expect(result!.trigger, LogicalKeyboardKey.tab);
    });

    test('parses "escape"', () {
      final result = KeyboardShortcutsService.parseShortcut('escape');
      expect(result, isNotNull);
      expect(result!.trigger, LogicalKeyboardKey.escape);
    });

    test('parses "esc" alias for escape', () {
      final result = KeyboardShortcutsService.parseShortcut('esc');
      expect(result, isNotNull);
      expect(result!.trigger, LogicalKeyboardKey.escape);
    });

    test('parses "backspace"', () {
      final result = KeyboardShortcutsService.parseShortcut('backspace');
      expect(result, isNotNull);
      expect(result!.trigger, LogicalKeyboardKey.backspace);
    });

    test('parses "delete"', () {
      final result = KeyboardShortcutsService.parseShortcut('delete');
      expect(result, isNotNull);
      expect(result!.trigger, LogicalKeyboardKey.delete);
    });

    test('parses "Ctrl+Shift+R"', () {
      final result = KeyboardShortcutsService.parseShortcut('Ctrl+Shift+R');
      expect(result, isNotNull);
      expect(result!.trigger, LogicalKeyboardKey.keyR);
      expect(result.control, true);
      expect(result.shift, true);
    });

    test('parses "Command+K" (alternative for Cmd)', () {
      final result = KeyboardShortcutsService.parseShortcut('Command+K');
      expect(result, isNotNull);
      expect(result!.meta, true);
      expect(result.trigger, LogicalKeyboardKey.keyK);
    });

    test('parses "Control+W" (full word for Ctrl)', () {
      final result = KeyboardShortcutsService.parseShortcut('Control+W');
      expect(result, isNotNull);
      expect(result!.control, true);
      expect(result.trigger, LogicalKeyboardKey.keyW);
    });
  });
}
