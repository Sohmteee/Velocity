import 'package:flutter/material.dart';

/// Turns a single line of test output into a list of styled [TextSpan]s.
///
/// Two passes:
///   1. ANSI escape sequences (`\x1B[..m`) are honored when present — many
///      test runners emit them when they detect a TTY (less common when
///      we capture piped stdout, but still appears for tools that always
///      colorize).
///   2. A framework-aware heuristic colorizer kicks in for plain output,
///      highlighting the moving parts that matter (pass / fail counts,
///      file paths, status keywords) so the wall of monospace text is
///      easier to scan.
class LogColorizer {
  static const _esc = 0x1B; // ESC
  static const _bracket = 0x5B; // '['
  static const _terminator = 0x6D; // 'm'

  /// Common dark-theme palette — chosen to match VS Code / IntelliJ
  /// terminal defaults so output looks familiar.
  static const _red = Color(0xFFE06C75);
  static const _green = Color(0xFF98C379);
  static const _yellow = Color(0xFFE5C07B);
  static const _blue = Color(0xFF61AFEF);
  static const _magenta = Color(0xFFC678DD);
  static const _cyan = Color(0xFF56B6C2);
  static const _grey = Color(0xFF7F848E);

  static List<TextSpan> spansFor({
    required String line,
    required String framework,
    required TextStyle base,
  }) {
    // If the line carries ANSI codes, trust them — most test tools that
    // emit codes do so consistently for the whole line.
    if (line.codeUnits.contains(_esc)) {
      return _parseAnsi(line, base);
    }
    // Otherwise apply our framework heuristics.
    switch (framework) {
      case 'flutter':
      case 'dart':
        return _flutterSpans(line, base) ?? [TextSpan(text: line, style: base)];
      case 'pytest':
        return _pytestSpans(line, base) ?? [TextSpan(text: line, style: base)];
      case 'go':
        return _goSpans(line, base) ?? [TextSpan(text: line, style: base)];
      case 'node':
        return _jestSpans(line, base) ?? [TextSpan(text: line, style: base)];
      case 'cargo':
        return _cargoSpans(line, base) ?? [TextSpan(text: line, style: base)];
      default:
        return [TextSpan(text: line, style: base)];
    }
  }

  // ─── ANSI parser ───────────────────────────────────────────────────────

  static List<TextSpan> _parseAnsi(String line, TextStyle base) {
    final spans = <TextSpan>[];
    var current = base;
    final buf = StringBuffer();
    var i = 0;
    final units = line.codeUnits;

    void flush() {
      if (buf.isEmpty) return;
      spans.add(TextSpan(text: buf.toString(), style: current));
      buf.clear();
    }

    while (i < units.length) {
      if (i + 1 < units.length && units[i] == _esc && units[i + 1] == _bracket) {
        // Find terminating 'm'.
        var end = i + 2;
        while (end < units.length && units[end] != _terminator) {
          end++;
        }
        if (end >= units.length) break; // unterminated — drop the rest
        flush();
        final codes = line.substring(i + 2, end);
        current = _applyAnsiCodes(codes, base, current);
        i = end + 1;
      } else {
        buf.writeCharCode(units[i]);
        i++;
      }
    }
    flush();
    if (spans.isEmpty) spans.add(TextSpan(text: line, style: base));
    return spans;
  }

  static TextStyle _applyAnsiCodes(
    String codes,
    TextStyle base,
    TextStyle current,
  ) {
    var s = current;
    final parts = codes.isEmpty ? const ['0'] : codes.split(';');
    for (final p in parts) {
      final n = int.tryParse(p);
      if (n == null) continue;
      switch (n) {
        case 0:
          s = base;
          break;
        case 1:
          s = s.copyWith(fontWeight: FontWeight.bold);
          break;
        case 2:
          s = s.copyWith(color: (s.color ?? base.color)?.withOpacity(0.6));
          break;
        case 3:
          s = s.copyWith(fontStyle: FontStyle.italic);
          break;
        case 4:
          s = s.copyWith(decoration: TextDecoration.underline);
          break;
        case 22:
          s = s.copyWith(fontWeight: FontWeight.normal);
          break;
        case 23:
          s = s.copyWith(fontStyle: FontStyle.normal);
          break;
        case 24:
          s = s.copyWith(decoration: TextDecoration.none);
          break;
        case 30:
        case 90:
          s = s.copyWith(color: _grey);
          break;
        case 31:
        case 91:
          s = s.copyWith(color: _red);
          break;
        case 32:
        case 92:
          s = s.copyWith(color: _green);
          break;
        case 33:
        case 93:
          s = s.copyWith(color: _yellow);
          break;
        case 34:
        case 94:
          s = s.copyWith(color: _blue);
          break;
        case 35:
        case 95:
          s = s.copyWith(color: _magenta);
          break;
        case 36:
        case 96:
          s = s.copyWith(color: _cyan);
          break;
        case 37:
        case 97:
          s = s.copyWith(color: base.color);
          break;
        case 39:
          s = s.copyWith(color: base.color);
          break;
      }
    }
    return s;
  }

  // ─── Framework heuristics ──────────────────────────────────────────────

  /// Flutter / dart test format: `MM:SS +N -M ~K: <file>: <name>`
  static final _flutterRe = RegExp(
    r'^(\d{2}:\d{2})\s+\+(\d+)(?:\s+-(\d+))?(?:\s+~(\d+))?:\s*(.*)$',
  );
  static final _filePathRe = RegExp(r'^(.+?\.dart):\s*(.+)$');
  static final _allTestsPassedRe = RegExp(r'All tests passed!');
  static final _testFailedRe = RegExp(
    r'(?:Some|\d+) tests? failed\.|Test failed\.',
  );

  static List<TextSpan>? _flutterSpans(String text, TextStyle base) {
    if (_allTestsPassedRe.hasMatch(text)) {
      return [
        TextSpan(
          text: text,
          style: base.copyWith(
            color: _green,
            fontWeight: FontWeight.bold,
          ),
        ),
      ];
    }
    if (_testFailedRe.hasMatch(text)) {
      return [
        TextSpan(
          text: text,
          style: base.copyWith(color: _red, fontWeight: FontWeight.bold),
        ),
      ];
    }

    final m = _flutterRe.firstMatch(text);
    if (m == null) return null;

    final spans = <TextSpan>[
      TextSpan(text: '${m.group(1)} ', style: base.copyWith(color: _grey)),
      TextSpan(
        text: '+${m.group(2)}',
        style: base.copyWith(color: _green, fontWeight: FontWeight.w700),
      ),
    ];
    if (m.group(3) != null) {
      spans.add(TextSpan(
        text: ' -${m.group(3)}',
        style: base.copyWith(color: _red, fontWeight: FontWeight.w700),
      ));
    }
    if (m.group(4) != null) {
      spans.add(TextSpan(
        text: ' ~${m.group(4)}',
        style: base.copyWith(color: _yellow, fontWeight: FontWeight.w700),
      ));
    }
    spans.add(TextSpan(text: ': ', style: base.copyWith(color: _grey)));

    final rest = m.group(5) ?? '';
    final fileMatch = _filePathRe.firstMatch(rest);
    if (fileMatch != null) {
      spans.add(TextSpan(
        text: fileMatch.group(1)!,
        style: base.copyWith(color: _cyan),
      ));
      spans.add(TextSpan(text: ': ', style: base.copyWith(color: _grey)));
      spans.add(TextSpan(text: fileMatch.group(2)!, style: base));
    } else {
      spans.add(TextSpan(text: rest, style: base));
    }
    return spans;
  }

  /// pytest verbose: `path/to/test.py::test_name PASSED`
  static final _pytestRe = RegExp(
    r'^(.+?::\S+)\s+(PASSED|FAILED|SKIPPED|ERROR|XFAIL|XPASS)(?:\s+\[\s*(\d+%)\])?(.*)$',
  );

  static List<TextSpan>? _pytestSpans(String text, TextStyle base) {
    final m = _pytestRe.firstMatch(text);
    if (m == null) return null;
    final color = switch (m.group(2)) {
      'PASSED' || 'XPASS' => _green,
      'FAILED' || 'ERROR' => _red,
      'SKIPPED' || 'XFAIL' => _yellow,
      _ => base.color ?? _grey,
    };
    return [
      TextSpan(text: m.group(1)!, style: base.copyWith(color: _cyan)),
      TextSpan(text: ' ', style: base),
      TextSpan(
        text: m.group(2)!,
        style: base.copyWith(color: color, fontWeight: FontWeight.w700),
      ),
      if (m.group(3) != null)
        TextSpan(text: ' [${m.group(3)}]', style: base.copyWith(color: _grey)),
      if (m.group(4) != null && m.group(4)!.isNotEmpty)
        TextSpan(text: m.group(4), style: base),
    ];
  }

  /// `--- PASS: TestFoo (0.00s)` / `--- FAIL: TestBar (0.10s)` / `=== RUN`
  static final _goPassFailRe = RegExp(
    r'^(\s*--- )(PASS|FAIL|SKIP):\s*(\S+)\s*\(([\d.]+s)\)\s*$',
  );
  static final _goRunRe = RegExp(r'^(=== RUN|=== PAUSE|=== CONT)\s+(.+)$');
  static final _goSummaryRe = RegExp(r'^(PASS|FAIL|ok|FAIL\s+\S+)\s*(.*)$');

  static List<TextSpan>? _goSpans(String text, TextStyle base) {
    final m = _goPassFailRe.firstMatch(text);
    if (m != null) {
      final status = m.group(2)!;
      final color = status == 'PASS'
          ? _green
          : status == 'FAIL'
              ? _red
              : _yellow;
      return [
        TextSpan(text: m.group(1)!, style: base.copyWith(color: _grey)),
        TextSpan(
          text: status,
          style: base.copyWith(color: color, fontWeight: FontWeight.w700),
        ),
        TextSpan(text: ': ', style: base.copyWith(color: _grey)),
        TextSpan(text: m.group(3)!, style: base.copyWith(color: _cyan)),
        TextSpan(text: ' (${m.group(4)})', style: base.copyWith(color: _grey)),
      ];
    }
    final r = _goRunRe.firstMatch(text);
    if (r != null) {
      return [
        TextSpan(
          text: r.group(1)!,
          style: base.copyWith(color: _grey, fontWeight: FontWeight.w600),
        ),
        TextSpan(text: ' ', style: base),
        TextSpan(text: r.group(2)!, style: base.copyWith(color: _cyan)),
      ];
    }
    final s = _goSummaryRe.firstMatch(text);
    if (s != null) {
      final word = s.group(1)!;
      final color = word.startsWith('FAIL') ? _red : _green;
      return [
        TextSpan(
          text: word,
          style: base.copyWith(color: color, fontWeight: FontWeight.w700),
        ),
        if (s.group(2) != null && s.group(2)!.isNotEmpty)
          TextSpan(text: ' ${s.group(2)!}', style: base),
      ];
    }
    return null;
  }

  /// jest: `PASS path/to/file.test.ts` / `FAIL …` / `RUNS …`
  static final _jestRe = RegExp(r'^\s*(PASS|FAIL|RUNS|SKIP)\s+(.+)$');

  static List<TextSpan>? _jestSpans(String text, TextStyle base) {
    final m = _jestRe.firstMatch(text);
    if (m == null) return null;
    final color = switch (m.group(1)) {
      'PASS' => _green,
      'FAIL' => _red,
      'RUNS' => _blue,
      _ => _yellow,
    };
    return [
      TextSpan(
        text: ' ${m.group(1)} ',
        style: base.copyWith(
          color: Colors.black,
          backgroundColor: color,
          fontWeight: FontWeight.w700,
        ),
      ),
      TextSpan(text: ' ', style: base),
      TextSpan(text: m.group(2)!, style: base.copyWith(color: _cyan)),
    ];
  }

  /// Cargo: `test foo ... ok` / `test bar ... FAILED`
  static final _cargoRe = RegExp(
    r'^(test\s+)(\S+)(\s+\.\.\.\s+)(ok|FAILED|ignored)(.*)$',
  );

  static List<TextSpan>? _cargoSpans(String text, TextStyle base) {
    final m = _cargoRe.firstMatch(text);
    if (m == null) return null;
    final word = m.group(4)!;
    final color = word == 'ok'
        ? _green
        : word == 'FAILED'
            ? _red
            : _yellow;
    return [
      TextSpan(text: m.group(1)!, style: base.copyWith(color: _grey)),
      TextSpan(text: m.group(2)!, style: base.copyWith(color: _cyan)),
      TextSpan(text: m.group(3)!, style: base.copyWith(color: _grey)),
      TextSpan(
        text: word,
        style: base.copyWith(color: color, fontWeight: FontWeight.w700),
      ),
      if (m.group(5) != null) TextSpan(text: m.group(5)!, style: base),
    ];
  }
}
