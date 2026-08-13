import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

typedef _FreeNative = Void Function(Pointer<Utf8>);
typedef _FreeDart = void Function(Pointer<Utf8>);
typedef _PathNative = Pointer<Utf8> Function(Pointer<Utf8>);
typedef _PathDart = Pointer<Utf8> Function(Pointer<Utf8>);
typedef _PathCountNative = Pointer<Utf8> Function(Pointer<Utf8>, Int32);
typedef _PathCountDart = Pointer<Utf8> Function(Pointer<Utf8>, int);
typedef _TwoPathNative = Pointer<Utf8> Function(Pointer<Utf8>, Pointer<Utf8>);
typedef _TwoPathDart = Pointer<Utf8> Function(Pointer<Utf8>, Pointer<Utf8>);

class RustGitService {
  static final RustGitService instance = RustGitService._load();

  final DynamicLibrary? _library;
  late final _FreeDart? _free;
  late final _PathDart? _isRepo;
  late final _PathDart? _currentBranch;
  late final _PathDart? _status;
  late final _PathDart? _diffStats;
  late final _PathCountDart? _recentCommits;
  late final _TwoPathDart? _stageFile;
  late final _TwoPathDart? _unstageFile;
  late final _TwoPathDart? _discardFile;

  RustGitService._(this._library) {
    if (_library == null) {
      _free = null;
      _isRepo = null;
      _currentBranch = null;
      _status = null;
      _diffStats = null;
      _recentCommits = null;
      _stageFile = null;
      _unstageFile = null;
      _discardFile = null;
      return;
    }

    T? lookup<T extends Function>(String symbol, T Function() load) {
      try {
        return load();
      } catch (error) {
        debugPrint('RustGitService: missing symbol $symbol: $error');
        return null;
      }
    }

    _free = lookup(
      'velocity_string_free',
      () => _library.lookupFunction<_FreeNative, _FreeDart>(
        'velocity_string_free',
      ),
    );
    _isRepo = lookup(
      'velocity_git_is_repo',
      () => _library.lookupFunction<_PathNative, _PathDart>(
        'velocity_git_is_repo',
      ),
    );
    _currentBranch = lookup(
      'velocity_git_current_branch',
      () => _library.lookupFunction<_PathNative, _PathDart>(
        'velocity_git_current_branch',
      ),
    );
    _status = lookup(
      'velocity_git_status',
      () => _library.lookupFunction<_PathNative, _PathDart>(
        'velocity_git_status',
      ),
    );
    _diffStats = lookup(
      'velocity_git_diff_stats',
      () => _library.lookupFunction<_PathNative, _PathDart>(
        'velocity_git_diff_stats',
      ),
    );
    _recentCommits = lookup(
      'velocity_git_recent_commits',
      () => _library.lookupFunction<_PathCountNative, _PathCountDart>(
        'velocity_git_recent_commits',
      ),
    );
    _stageFile = lookup(
      'velocity_git_stage_file',
      () => _library.lookupFunction<_TwoPathNative, _TwoPathDart>(
        'velocity_git_stage_file',
      ),
    );
    _unstageFile = lookup(
      'velocity_git_unstage_file',
      () => _library.lookupFunction<_TwoPathNative, _TwoPathDart>(
        'velocity_git_unstage_file',
      ),
    );
    _discardFile = lookup(
      'velocity_git_discard_file',
      () => _library.lookupFunction<_TwoPathNative, _TwoPathDart>(
        'velocity_git_discard_file',
      ),
    );
  }

  RustGitService.unavailableForTests() : this._(null);

  bool get isAvailable => _library != null;

  static RustGitService _load() {
    for (final candidate in _candidateLibraryPaths()) {
      try {
        if (File(candidate).existsSync()) {
          return RustGitService._(DynamicLibrary.open(candidate));
        }
      } catch (error) {
        debugPrint('RustGitService: failed to load $candidate: $error');
      }
    }
    return RustGitService._(null);
  }

  Future<bool?> isGitRepo(String path) async => _callPath<bool>(_isRepo, path);

  Future<String?> getCurrentBranch(String path) async =>
      _callPath<String>(_currentBranch, path);

  Future<List<String>?> getStatus(String path) async {
    final value = await _callPath<List<dynamic>>(_status, path);
    return value?.whereType<String>().toList();
  }

  Future<List<Map<String, String>>?> getRecentCommits(
    String path, {
    int count = 3,
  }) async {
    final value = await _callPathCount<List<dynamic>>(
      _recentCommits,
      path,
      count,
    );
    return value
        ?.whereType<Map>()
        .map(
          (entry) => entry.map(
            (key, value) => MapEntry(key.toString(), value?.toString() ?? ''),
          ),
        )
        .toList();
  }

  Future<Map<String, dynamic>?> getDiffStats(String path) async {
    final value = await _callPath<Map<dynamic, dynamic>>(_diffStats, path);
    return value?.map((key, value) => MapEntry(key.toString(), value));
  }

  Future<bool> stageFile(String repoPath, String filePath) async =>
      _callTwoPaths(_stageFile, repoPath, filePath);

  Future<bool> unstageFile(String repoPath, String filePath) async =>
      _callTwoPaths(_unstageFile, repoPath, filePath);

  Future<bool> discardFile(String repoPath, String filePath) async =>
      _callTwoPaths(_discardFile, repoPath, filePath);

  Future<T?> _callPath<T>(_PathDart? function, String path) async {
    if (function == null || _free == null) return null;

    final pathPtr = path.toNativeUtf8();
    try {
      final resultPtr = function(pathPtr);
      return _decode<T>(resultPtr);
    } catch (error) {
      debugPrint('RustGitService: call failed: $error');
      return null;
    } finally {
      calloc.free(pathPtr);
    }
  }

  Future<T?> _callPathCount<T>(
    _PathCountDart? function,
    String path,
    int count,
  ) async {
    if (function == null || _free == null) return null;

    final pathPtr = path.toNativeUtf8();
    try {
      final resultPtr = function(pathPtr, count);
      return _decode<T>(resultPtr);
    } catch (error) {
      debugPrint('RustGitService: call failed: $error');
      return null;
    } finally {
      calloc.free(pathPtr);
    }
  }

  Future<bool> _callTwoPaths(
    _TwoPathDart? function,
    String repoPath,
    String filePath,
  ) async {
    if (function == null || _free == null) return false;

    final repoPtr = repoPath.toNativeUtf8();
    final filePtr = filePath.toNativeUtf8();
    try {
      final resultPtr = function(repoPtr, filePtr);
      return _decodeOk(resultPtr);
    } catch (error) {
      debugPrint('RustGitService: call failed: $error');
      return false;
    } finally {
      calloc.free(repoPtr);
      calloc.free(filePtr);
    }
  }

  bool _decodeOk(Pointer<Utf8> pointer) {
    if (pointer == nullptr || _free == null) return false;

    try {
      final json = pointer.toDartString();
      final decoded = jsonDecode(json);
      if (decoded is! Map<String, dynamic>) return false;
      if (decoded['ok'] == true) return true;
      debugPrint('RustGitService: ${decoded['error'] ?? 'unknown error'}');
      return false;
    } catch (error) {
      debugPrint('RustGitService: failed to decode response: $error');
      return false;
    } finally {
      _free(pointer);
    }
  }

  T? _decode<T>(Pointer<Utf8> pointer) {
    if (pointer == nullptr || _free == null) return null;

    try {
      final json = pointer.toDartString();
      final decoded = jsonDecode(json);
      if (decoded is! Map<String, dynamic>) return null;
      if (decoded['ok'] != true) {
        debugPrint('RustGitService: ${decoded['error'] ?? 'unknown error'}');
        return null;
      }
      final value = decoded['value'];
      if (value is T) return value;
      if (value == null && null is T) return value as T;
      return null;
    } catch (error) {
      debugPrint('RustGitService: failed to decode response: $error');
      return null;
    } finally {
      _free(pointer);
    }
  }
}

Iterable<String> _candidateLibraryPaths() sync* {
  final override = Platform.environment['VELOCITY_RUST_LIB'];
  if (override != null && override.isNotEmpty) {
    yield override;
  }

  final fileName = _libraryFileName();
  final cwd = Directory.current.path;
  final exeDir = p.dirname(Platform.resolvedExecutable);

  for (final base in <String>{
    cwd,
    exeDir,
    p.dirname(cwd),
    p.dirname(exeDir),
    p.dirname(p.dirname(exeDir)),
  }) {
    yield p.join(base, fileName);
    yield p.join(base, 'rust', 'target', 'debug', fileName);
    yield p.join(base, 'rust', 'target', 'release', fileName);
  }
}

String _libraryFileName() {
  if (Platform.isWindows) return 'velocity_ffi.dll';
  if (Platform.isMacOS) return 'libvelocity_ffi.dylib';
  return 'libvelocity_ffi.so';
}
