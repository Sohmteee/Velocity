import 'dart:convert';
import 'dart:io';

import 'package:velocity/features/tests/domain/models/test_command.dart';

/// Scans the repo root for known manifests and returns the test commands
/// it can run there.
///
/// Detection order matches the manifests we recognise:
///   - `pubspec.yaml`         → `flutter test`  (or `dart test` if no Flutter dep)
///   - `package.json` w/ scripts.test → `npm test`
///   - `Cargo.toml`           → `cargo test`
///   - `pytest.ini` / `pyproject.toml` w/ `[tool.pytest]` → `pytest`
///   - `go.mod`               → `go test ./...`
///
/// A repo can have several detected commands (e.g. a monorepo with both a
/// `package.json` and `pubspec.yaml`); the UI shows them all.
class TestCommandDetector {
  Future<List<TestCommand>> detect(String repoPath) async {
    final results = <TestCommand>[];

    final dart = await _detectDart(repoPath);
    if (dart != null) results.add(dart);

    final node = await _detectNode(repoPath);
    if (node != null) results.add(node);

    final cargo = await _detectCargo(repoPath);
    if (cargo != null) results.add(cargo);

    final python = await _detectPython(repoPath);
    if (python != null) results.add(python);

    final go = await _detectGo(repoPath);
    if (go != null) results.add(go);

    return results;
  }

  Future<TestCommand?> _detectDart(String repoPath) async {
    final pubspec = File('$repoPath/pubspec.yaml');
    if (!await pubspec.exists()) return null;
    final content = await pubspec.readAsString();

    // Crude but reliable: presence of `flutter:` (with or without sdk) means
    // it's a Flutter project; otherwise treat as pure Dart.
    final isFlutter = RegExp(
      r'^\s*flutter\s*:',
      multiLine: true,
    ).hasMatch(content);

    return TestCommand(
      framework: isFlutter ? 'flutter' : 'dart',
      displayName: isFlutter ? 'Flutter test' : 'Dart test',
      executable: isFlutter ? 'flutter' : 'dart',
      args: const ['test'],
      workingDirectory: repoPath,
    );
  }

  Future<TestCommand?> _detectNode(String repoPath) async {
    final pkg = File('$repoPath/package.json');
    if (!await pkg.exists()) return null;

    Map<String, dynamic>? json;
    try {
      json = jsonDecode(await pkg.readAsString()) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }

    final scripts = json['scripts'];
    if (scripts is! Map || scripts['test'] is! String) return null;

    // Prefer `pnpm` / `yarn` / `bun` only when their lockfiles are present —
    // otherwise default to `npm test`. This avoids "command not found" when
    // a project happens to have an unrelated `pnpm-lock.yaml` etc.
    final hasPnpm = await File('$repoPath/pnpm-lock.yaml').exists();
    final hasYarn = await File('$repoPath/yarn.lock').exists();
    final hasBun = await File('$repoPath/bun.lockb').exists();

    final exec = hasBun
        ? 'bun'
        : hasPnpm
            ? 'pnpm'
            : hasYarn
                ? 'yarn'
                : 'npm';
    return TestCommand(
      framework: 'node',
      displayName: '$exec test',
      executable: exec,
      args: exec == 'yarn' ? const ['test'] : const ['run', 'test'],
      workingDirectory: repoPath,
    );
  }

  Future<TestCommand?> _detectCargo(String repoPath) async {
    if (!await File('$repoPath/Cargo.toml').exists()) return null;
    return TestCommand(
      framework: 'cargo',
      displayName: 'Cargo test',
      executable: 'cargo',
      args: const ['test'],
      workingDirectory: repoPath,
    );
  }

  Future<TestCommand?> _detectPython(String repoPath) async {
    final pytestIni = File('$repoPath/pytest.ini');
    final pyproject = File('$repoPath/pyproject.toml');
    bool hasPytestConfig = await pytestIni.exists();
    if (!hasPytestConfig && await pyproject.exists()) {
      try {
        final content = await pyproject.readAsString();
        hasPytestConfig = content.contains('[tool.pytest');
      } catch (_) {}
    }
    if (!hasPytestConfig) return null;

    return TestCommand(
      framework: 'pytest',
      displayName: 'pytest',
      executable: 'pytest',
      args: const [],
      workingDirectory: repoPath,
    );
  }

  Future<TestCommand?> _detectGo(String repoPath) async {
    if (!await File('$repoPath/go.mod').exists()) return null;
    return TestCommand(
      framework: 'go',
      displayName: 'Go test',
      executable: 'go',
      args: const ['test', './...'],
      workingDirectory: repoPath,
    );
  }
}
