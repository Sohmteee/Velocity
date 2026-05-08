import 'dart:io';

/// Open [path] in the OS file manager.
///
/// Windows  → `explorer.exe`
/// macOS    → `open`
/// Linux    → `xdg-open`
///
/// Returns true on a clean spawn (the command's exit code is not awaited
/// because most file managers detach immediately). Throws on platforms we
/// don't recognise.
Future<bool> showInFolder(String path) async {
  if (path.isEmpty) return false;

  final String executable;
  final List<String> args;
  if (Platform.isWindows) {
    executable = 'explorer';
    args = [path];
  } else if (Platform.isMacOS) {
    executable = 'open';
    args = [path];
  } else if (Platform.isLinux) {
    executable = 'xdg-open';
    args = [path];
  } else {
    throw UnsupportedError(
      'showInFolder is not implemented for ${Platform.operatingSystem}',
    );
  }

  try {
    await Process.start(
      executable,
      args,
      mode: ProcessStartMode.detached,
      runInShell: false,
    );
    return true;
  } catch (_) {
    return false;
  }
}
