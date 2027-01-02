import 'dart:io';

/// Signature matching `Process.run` for injectable desktop command execution.
typedef DesktopProcessRunner = Future<ProcessResult> Function(
  String executable,
  List<String> arguments, {
  bool runInShell,
});

/// Default [DesktopProcessRunner] delegating directly to [Process.run].
Future<ProcessResult> defaultDesktopProcessRunner(
  String executable,
  List<String> arguments, {
  bool runInShell = false,
}) => Process.run(executable, arguments, runInShell: runInShell);
