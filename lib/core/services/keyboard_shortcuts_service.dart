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
  /// Parses a shortcut string like "Ctrl+Shift+S" into a LogicalKeySet
  static LogicalKeySet? parseShortcut(String shortcutString) {
    if (shortcutString.isEmpty) return null;

    final parts = shortcutString.split('+');
    final keys = <LogicalKeyboardKey>[];

    for (final part in parts) {
      final normalized = part.trim().toLowerCase();
      final key = _keyMap[normalized];
      if (key != null) {
        keys.add(key);
      } else {
        debugPrint('Unknown key in shortcut: $part');
        return null;
      }
    }

    if (keys.isEmpty) return null;

    return LogicalKeySet.fromSet(keys.toSet());
  }

  /// Formats a LogicalKeySet into a human-readable string like "Ctrl+Shift+S"
  static String formatShortcut(LogicalKeySet keySet) {
    final parts = <String>[];

    for (final key in keySet.keys) {
      final name = _reverseKeyMap[key];
      if (name != null) {
        parts.add(name);
      }
    }

    // Sort to ensure consistent order: modifiers first, then letter
    parts.sort((a, b) {
      const order = ['Ctrl', 'Alt', 'Shift', 'Meta'];
      final aIndex = order.indexOf(a);
      final bIndex = order.indexOf(b);
      if (aIndex >= 0 && bIndex >= 0) return aIndex.compareTo(bIndex);
      if (aIndex >= 0) return -1;
      if (bIndex >= 0) return 1;
      return a.compareTo(b);
    });

    return parts.join('+');
  }

  /// Builds a shortcuts map from settings
  static Map<ShortcutActivator, Intent> buildShortcutsMap(
    Map<String, String> shortcuts,
  ) {
    final result = <ShortcutActivator, Intent>{};

    final intentMap = <String, Intent>{
      'stageAll': const StageAllIntent(),
      'commit': const CommitIntent(),
      'push': const PushIntent(),
      'undoCommit': const UndoCommitIntent(),
      'stash': const StashIntent(),
      'unstash': const UnstashIntent(),
      'openSettings': const OpenSettingsIntent(),
      'newProject': const NewProjectIntent(),
      'closeTab': const CloseTabIntent(),
    };

    for (final entry in shortcuts.entries) {
      final intent = intentMap[entry.key];
      if (intent == null) continue;

      final keySet = parseShortcut(entry.value);
      if (keySet != null) {
        result[keySet] = intent;
      }
    }

    return result;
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

  /// Reverse mapping for formatting
  static final Map<LogicalKeyboardKey, String> _reverseKeyMap = {
    LogicalKeyboardKey.control: 'Ctrl',
    LogicalKeyboardKey.controlLeft: 'Ctrl',
    LogicalKeyboardKey.controlRight: 'Ctrl',
    LogicalKeyboardKey.shift: 'Shift',
    LogicalKeyboardKey.shiftLeft: 'Shift',
    LogicalKeyboardKey.shiftRight: 'Shift',
    LogicalKeyboardKey.alt: 'Alt',
    LogicalKeyboardKey.altLeft: 'Alt',
    LogicalKeyboardKey.altRight: 'Alt',
    LogicalKeyboardKey.meta: 'Meta',
    LogicalKeyboardKey.metaLeft: 'Meta',
    LogicalKeyboardKey.metaRight: 'Meta',
    // Letters
    for (var i = 0; i < 26; i++)
      LogicalKeyboardKey(0x00000000041 + i): String.fromCharCode(0x41 + i),
    // Numbers
    for (var i = 0; i < 10; i++) LogicalKeyboardKey(0x00000000030 + i): '$i',
    LogicalKeyboardKey.comma: ',',
  };
}
