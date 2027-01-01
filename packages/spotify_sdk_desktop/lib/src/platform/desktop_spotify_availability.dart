import 'dart:io';

import 'package:spotify_sdk_desktop/src/platform/desktop_browser_launcher.dart';

/// Seam for checking whether a local Spotify desktop application is installed
/// on the host machine.
abstract interface class DesktopSpotifyAvailabilityChecker {
  /// Returns `true` when the Spotify desktop client appears to be installed
  /// locally.
  Future<bool> isSpotifyAppInstalled();
}

/// Default [DesktopSpotifyAvailabilityChecker] inspecting standard Spotify
/// desktop installation paths on macOS, Windows, and Linux.
class DefaultDesktopSpotifyAvailabilityChecker
    implements DesktopSpotifyAvailabilityChecker {
  /// Creates a [DefaultDesktopSpotifyAvailabilityChecker].
  ///
  /// Supply `operatingSystem`, `environment`, [directoryExists], [fileExists],
  /// or [processRunner] in tests for deterministic cross-platform checks.
  const new({
    this._operatingSystem,
    this._environment,
    bool Function(String path)? directoryExists,
    bool Function(String path)? fileExists,
    DesktopProcessRunner? processRunner,
  }) : _directoryExists = directoryExists ?? _defaultDirectoryExists,
       _fileExists = fileExists ?? _defaultFileExists,
       _processRunner = processRunner ?? _defaultProcessRunner;

  final String? _operatingSystem;
  final Map<String, String>? _environment;
  final bool Function(String path) _directoryExists;
  final bool Function(String path) _fileExists;
  final DesktopProcessRunner _processRunner;

  static bool _defaultDirectoryExists(String path) =>
      Directory(path).existsSync();

  static bool _defaultFileExists(String path) => File(path).existsSync();

  static Future<ProcessResult> _defaultProcessRunner(
    String executable,
    List<String> arguments, {
    bool runInShell = false,
  }) => Process.run(executable, arguments, runInShell: runInShell);

  @override
  Future<bool> isSpotifyAppInstalled() async {
    final os = (_operatingSystem ?? Platform.operatingSystem).toLowerCase();
    final env = _environment ?? Platform.environment;

    try {
      return switch (os) {
        'macos' => _checkMacOs(env),
        'windows' => _checkWindows(env),
        'linux' => await _checkLinux(env),
        _ => false,
      };
    } on Object {
      return false;
    }
  }

  bool _checkMacOs(Map<String, String> env) {
    final home = env['HOME']?.trim();
    final candidates = <String>[
      '/Applications/Spotify.app',
      if (home != null && home.isNotEmpty) '$home/Applications/Spotify.app',
    ];
    for (final path in candidates) {
      if (_directoryExists(path)) {
        return true;
      }
    }
    return false;
  }

  bool _checkWindows(Map<String, String> env) {
    final appData = env['APPDATA']?.trim();
    final localAppData = env['LOCALAPPDATA']?.trim();
    final programFiles = env['ProgramFiles']?.trim();
    final programFilesX86 = env['ProgramFiles(x86)']?.trim();

    final candidates = <String>[
      if (appData != null && appData.isNotEmpty)
        '$appData\\Spotify\\Spotify.exe',
      if (localAppData != null && localAppData.isNotEmpty)
        '$localAppData\\Microsoft\\WindowsApps\\Spotify.exe',
      if (programFiles != null && programFiles.isNotEmpty)
        '$programFiles\\Spotify\\Spotify.exe',
      if (programFilesX86 != null && programFilesX86.isNotEmpty)
        '$programFilesX86\\Spotify\\Spotify.exe',
    ];
    for (final path in candidates) {
      if (_fileExists(path)) {
        return true;
      }
    }
    return false;
  }

  Future<bool> _checkLinux(Map<String, String> env) async {
    final home = env['HOME']?.trim();
    final candidates = <String>[
      '/usr/bin/spotify',
      '/usr/local/bin/spotify',
      '/snap/bin/spotify',
      '/var/lib/flatpak/exports/bin/com.spotify.Client',
      if (home != null && home.isNotEmpty)
        '$home/.local/share/flatpak/exports/bin/com.spotify.Client',
    ];
    for (final path in candidates) {
      if (_fileExists(path)) {
        return true;
      }
    }

    try {
      final result = await _processRunner('which', const <String>[
        'spotify',
      ], runInShell: false);
      return result.exitCode == 0 && result.stdout.toString().trim().isNotEmpty;
    } on Object {
      return false;
    }
  }
}
