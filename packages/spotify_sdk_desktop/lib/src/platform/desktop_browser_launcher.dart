import 'dart:io';

import 'package:spotify_sdk_auth/spotify_sdk_auth.dart';

/// Signature matching `Process.run` for injectable desktop command execution.
typedef DesktopProcessRunner = Future<ProcessResult> Function(
  String executable,
  List<String> arguments, {
  bool runInShell,
});

/// Seam for launching an OAuth authorization [Uri] in a desktop browser.
///
/// Inject a custom implementation into `ConnectDesktopDriver` (or
/// `SpotifySdkDesktop.useConnect`) to override browser launching in unit tests
/// or custom desktop shells.
abstract interface class DesktopBrowserLauncher {
  /// Opens [uri] in the user's browser.
  Future<void> launch(Uri uri);
}

/// Zero-dependency default [DesktopBrowserLauncher] that invokes the platform's
/// native URL opener (`open` on macOS, `xdg-open` on Linux, `cmd /c start` on
/// Windows).
class SystemDesktopBrowserLauncher implements DesktopBrowserLauncher {
  /// Creates a [SystemDesktopBrowserLauncher].
  ///
  /// Supply [processRunner] or `operatingSystem` in tests to exercise all
  /// desktop platforms deterministically without spawning real processes.
  const new({DesktopProcessRunner? processRunner, this._operatingSystem})
    : _processRunner = processRunner ?? _defaultProcessRunner;

  final DesktopProcessRunner _processRunner;
  final String? _operatingSystem;

  static Future<ProcessResult> _defaultProcessRunner(
    String executable,
    List<String> arguments, {
    bool runInShell = false,
  }) => Process.run(executable, arguments, runInShell: runInShell);

  @override
  Future<void> launch(Uri uri) async {
    final normalizedScheme = uri.scheme.toLowerCase();
    if ((normalizedScheme != 'http' && normalizedScheme != 'https') ||
        uri.host.isEmpty) {
      throw SpotifyAuthenticationException(
        'Refusing to launch non-HTTP(S) authorization URI: $uri',
        code: 'launch_failed',
      );
    }

    final url = uri.toString();
    if (url.contains('\r') || url.contains('\n')) {
      throw const SpotifyAuthenticationException(
        'Refusing to launch authorization URI containing newline characters.',
        code: 'launch_failed',
      );
    }

    final os = (_operatingSystem ?? Platform.operatingSystem).toLowerCase();
    final (String executable, List<String> arguments) = switch (os) {
      'macos' => ('open', <String>[url]),
      'linux' => ('xdg-open', <String>[url]),
      'windows' => (
        'cmd',
        <String>['/c', 'start', '', _escapeWindowsCmdUrl(url)],
      ),
      _ => throw SpotifyAuthenticationException(
        'Unsupported desktop operating system for browser launch: $os',
        code: 'launch_failed',
      ),
    };

    final ProcessResult result;
    try {
      result = await _processRunner(executable, arguments, runInShell: false);
    } on Exception catch (e) {
      throw SpotifyAuthenticationException(
        'Failed to launch system browser via $executable: $e',
        code: 'launch_failed',
        cause: e,
      );
    }

    if (result.exitCode != 0) {
      final stderrText = result.stderr?.toString().trim() ?? '';
      throw SpotifyAuthenticationException(
        stderrText.isNotEmpty
            ? 'System browser launcher ($executable) exited with code '
                  '${result.exitCode}: $stderrText'
            : 'System browser launcher ($executable) exited with code '
                  '${result.exitCode}.',
        code: 'launch_failed',
        details: stderrText.isNotEmpty ? stderrText : result.exitCode,
      );
    }
  }

  /// Escapes `cmd.exe` shell metacharacters so OAuth query parameters (such as
  /// `&redirect_uri=...&code_challenge=...`) are passed intact to `start`.
  static String _escapeWindowsCmdUrl(String url) => url
      .replaceAll('^', '^^')
      .replaceAll('&', '^&')
      .replaceAll('|', '^|')
      .replaceAll('<', '^<')
      .replaceAll('>', '^>');
}
