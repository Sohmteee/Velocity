import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

// ============================================================
// INTENT CLASSES - Define the actions that can be triggered
// ============================================================

/// Intent to stage all changes
class StageAllIntent extends Intent {
  const StageAllIntent();
}

/// Intent to trigger commit
class CommitIntent extends Intent {
  const CommitIntent();
}

/// Intent to push to remote
class PushIntent extends Intent {
  const PushIntent();
}

/// Intent to undo last commit
class UndoCommitIntent extends Intent {
  const UndoCommitIntent();
}

/// Intent to stash changes
class StashIntent extends Intent {
  const StashIntent();
}

/// Intent to unstash (pop) changes
class UnstashIntent extends Intent {
  const UnstashIntent();
}

/// Intent to open settings
class OpenSettingsIntent extends Intent {
  const OpenSettingsIntent();
}

/// Intent to open a new project
class NewProjectIntent extends Intent {
  const NewProjectIntent();
}

/// Intent to close current tab
class CloseTabIntent extends Intent {
  const CloseTabIntent();
}

// ============================================================
// KEYBOARD SHORTCUTS SERVICE
// ============================================================

class KeyboardShortcutsService {
  /// Parses a shortcut string like "Ctrl+Shift+S" into a [SingleActivator].
  ///
  /// Returns null if the string is empty, contains an unknown key, or does
  /// not include a non-modifier trigger key. [SingleActivator] tracks
  /// modifiers separately from the trigger, so a binding for "Ctrl+N" cannot
  /// spuriously fire when only Ctrl is pressed (the bug that [LogicalKeySet]
  /// is prone to and that Flutter's own docs warn against).
  static SingleActivator? parseShortcut(String shortcutString) {
    if (shortcutString.isEmpty) return null;

    final parts = shortcutString.split('+');
    bool control = false;
    bool shift = false;
    bool alt = false;
    bool meta = false;
    LogicalKeyboardKey? trigger;

    for (final part in parts) {
      final normalized = part.trim().toLowerCase();
      final key = _keyMap[normalized];
      if (key == null) {
        debugPrint('Unknown key in shortcut: $part');
        return null;
      }

      if (key == LogicalKeyboardKey.control) {
        control = true;
      } else if (key == LogicalKeyboardKey.shift) {
        shift = true;
      } else if (key == LogicalKeyboardKey.alt) {
        alt = true;
      } else if (key == LogicalKeyboardKey.meta) {
        meta = true;
      } else {
        if (trigger != null) {
          // More than one non-modifier key isn't supported by SingleActivator.
          debugPrint('Shortcut has multiple non-modifier keys: $shortcutString');
          return null;
        }
        trigger = key;
      }
    }

    if (trigger == null) return null;

    return SingleActivator(
      trigger,
      control: control,
      shift: shift,
      alt: alt,
      meta: meta,
    );
  }

  /// Key mapping from string to LogicalKeyboardKey
  static const Map<String, LogicalKeyboardKey> _keyMap = {
    'ctrl': LogicalKeyboardKey.control,
    'control': LogicalKeyboardKey.control,
    'shift': LogicalKeyboardKey.shift,
    'alt': LogicalKeyboardKey.alt,
    'meta': LogicalKeyboardKey.meta,
    'cmd': LogicalKeyboardKey.meta,
    'command': LogicalKeyboardKey.meta,
    // Letters
    'a': LogicalKeyboardKey.keyA,
    'b': LogicalKeyboardKey.keyB,
    'c': LogicalKeyboardKey.keyC,
    'd': LogicalKeyboardKey.keyD,
    'e': LogicalKeyboardKey.keyE,
    'f': LogicalKeyboardKey.keyF,
    'g': LogicalKeyboardKey.keyG,
    'h': LogicalKeyboardKey.keyH,
    'i': LogicalKeyboardKey.keyI,
    'j': LogicalKeyboardKey.keyJ,
    'k': LogicalKeyboardKey.keyK,
    'l': LogicalKeyboardKey.keyL,
    'm': LogicalKeyboardKey.keyM,
    'n': LogicalKeyboardKey.keyN,
    'o': LogicalKeyboardKey.keyO,
    'p': LogicalKeyboardKey.keyP,
    'q': LogicalKeyboardKey.keyQ,
    'r': LogicalKeyboardKey.keyR,
    's': LogicalKeyboardKey.keyS,
    't': LogicalKeyboardKey.keyT,
    'u': LogicalKeyboardKey.keyU,
    'v': LogicalKeyboardKey.keyV,
    'w': LogicalKeyboardKey.keyW,
    'x': LogicalKeyboardKey.keyX,
    'y': LogicalKeyboardKey.keyY,
    'z': LogicalKeyboardKey.keyZ,
    // Numbers
    '0': LogicalKeyboardKey.digit0,
    '1': LogicalKeyboardKey.digit1,
    '2': LogicalKeyboardKey.digit2,
    '3': LogicalKeyboardKey.digit3,
    '4': LogicalKeyboardKey.digit4,
    '5': LogicalKeyboardKey.digit5,
    '6': LogicalKeyboardKey.digit6,
    '7': LogicalKeyboardKey.digit7,
    '8': LogicalKeyboardKey.digit8,
    '9': LogicalKeyboardKey.digit9,
    // Function keys
    'f1': LogicalKeyboardKey.f1,
    'f2': LogicalKeyboardKey.f2,
    'f3': LogicalKeyboardKey.f3,
    'f4': LogicalKeyboardKey.f4,
    'f5': LogicalKeyboardKey.f5,
    'f6': LogicalKeyboardKey.f6,
    'f7': LogicalKeyboardKey.f7,
    'f8': LogicalKeyboardKey.f8,
    'f9': LogicalKeyboardKey.f9,
    'f10': LogicalKeyboardKey.f10,
    'f11': LogicalKeyboardKey.f11,
    'f12': LogicalKeyboardKey.f12,
    // Special keys
    'enter': LogicalKeyboardKey.enter,
    'space': LogicalKeyboardKey.space,
    'tab': LogicalKeyboardKey.tab,
    'escape': LogicalKeyboardKey.escape,
    'esc': LogicalKeyboardKey.escape,
    'backspace': LogicalKeyboardKey.backspace,
    'delete': LogicalKeyboardKey.delete,
    ',': LogicalKeyboardKey.comma,
  };
}
