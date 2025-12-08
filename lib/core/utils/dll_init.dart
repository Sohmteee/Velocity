import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:path/path.dart' as p;

/// Flag to ensure we only initialize once
bool _dllInitialized = false;

/// Pre-loads the native libraries needed by git2dart.
/// This must be called before any git2dart code runs.
///
/// The strategy is to load the DLLs using absolute paths before
/// git2dart attempts to load them with just the filename.
/// Once loaded, the OS caches them, so git2dart's load will succeed.
void ensureDllSearchPath() {
  if (_dllInitialized) return;
  _dllInitialized = true;

  if (!Platform.isWindows) return;

  try {
    // Get the executable directory
    final exePath = Platform.resolvedExecutable;
    final exeDir = File(exePath).parent.path;

    // ignore: avoid_print
    print('DLL search path set to: $exeDir');

    // First, try to load OpenSSL from the system installation
    // OpenSSL 3.x uses different naming than 1.1.x
    _tryLoadOpenSSL();

    // Pre-load the libraries git2dart needs using absolute paths
    // This caches them in the process so git2dart can find them
    final libssh2Path = p.join(exeDir, 'libssh2.dll');
    final libgit2Path = p.join(exeDir, 'libgit2.dll');

    // Load libssh2 first (dependency of libgit2)
    if (File(libssh2Path).existsSync()) {
      try {
        DynamicLibrary.open(libssh2Path);
        // ignore: avoid_print
        print('Pre-loaded: $libssh2Path');
      } catch (e) {
        // ignore: avoid_print
        print('Failed to pre-load libssh2: $e');
      }
    }

    // Load libgit2
    if (File(libgit2Path).existsSync()) {
      try {
        DynamicLibrary.open(libgit2Path);
        // ignore: avoid_print
        print('Pre-loaded: $libgit2Path');
      } catch (e) {
        // ignore: avoid_print
        print('Failed to pre-load libgit2: $e');
      }
    }

    // Also set the DLL directory as a fallback
    _setDllDirectory(exeDir);
  } catch (e) {
    // ignore: avoid_print
    print('DLL init error: $e');
  }
}

/// Try to load OpenSSL from system installation
void _tryLoadOpenSSL() {
  // Common OpenSSL installation paths on Windows
  final opensslPaths = [
    r'C:\Program Files\OpenSSL-Win64\bin',
    r'C:\Program Files\OpenSSL-Win64',
    r'C:\Program Files (x86)\OpenSSL-Win32\bin',
  ];

  for (final opensslDir in opensslPaths) {
    if (Directory(opensslDir).existsSync()) {
      // Add OpenSSL directory to DLL search path
      _setDllDirectory(opensslDir);

      // Try loading OpenSSL 3.x DLLs
      final crypto3Path = p.join(opensslDir, 'libcrypto-3-x64.dll');
      final ssl3Path = p.join(opensslDir, 'libssl-3-x64.dll');

      if (File(crypto3Path).existsSync()) {
        try {
          DynamicLibrary.open(crypto3Path);
          // ignore: avoid_print
          print('Pre-loaded OpenSSL: $crypto3Path');
        } catch (e) {
          // ignore: avoid_print
          print('Failed to load OpenSSL crypto: $e');
        }
      }

      if (File(ssl3Path).existsSync()) {
        try {
          DynamicLibrary.open(ssl3Path);
          // ignore: avoid_print
          print('Pre-loaded OpenSSL: $ssl3Path');
        } catch (e) {
          // ignore: avoid_print
          print('Failed to load OpenSSL ssl: $e');
        }
      }

      // Try loading OpenSSL 1.1.x DLLs (legacy)
      final crypto11Path = p.join(opensslDir, 'libcrypto-1_1-x64.dll');
      final ssl11Path = p.join(opensslDir, 'libssl-1_1-x64.dll');

      if (File(crypto11Path).existsSync()) {
        try {
          DynamicLibrary.open(crypto11Path);
          // ignore: avoid_print
          print('Pre-loaded OpenSSL: $crypto11Path');
        } catch (e) {
          // ignore: avoid_print
          print('Failed to load OpenSSL crypto 1.1: $e');
        }
      }

      if (File(ssl11Path).existsSync()) {
        try {
          DynamicLibrary.open(ssl11Path);
          // ignore: avoid_print
          print('Pre-loaded OpenSSL: $ssl11Path');
        } catch (e) {
          // ignore: avoid_print
          print('Failed to load OpenSSL ssl 1.1: $e');
        }
      }

      break; // Found OpenSSL, stop searching
    }
  }
}

void _setDllDirectory(String path) {
  try {
    final kernel32 = DynamicLibrary.open('kernel32.dll');
    final setDllDirectory = kernel32
        .lookupFunction<
          Int32 Function(Pointer<Utf16> lpPathName),
          int Function(Pointer<Utf16> lpPathName)
        >('SetDllDirectoryW');

    final pathPtr = path.toNativeUtf16();
    try {
      setDllDirectory(pathPtr);
    } finally {
      calloc.free(pathPtr);
    }
  } catch (e) {
    // ignore: avoid_print
    print('SetDllDirectory error: $e');
  }
}

// Auto-initialize when this file is imported - top level code runs at import time
// ignore: unused_element
final _autoInit = _doAutoInit();

bool _doAutoInit() {
  ensureDllSearchPath();
  return true;
}
