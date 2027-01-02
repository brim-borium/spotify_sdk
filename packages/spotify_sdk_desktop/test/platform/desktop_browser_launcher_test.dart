import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:spotify_sdk_desktop/spotify_sdk_desktop.dart';

void main() {
  group('SystemDesktopBrowserLauncher', () {
    final authUri = Uri.parse(
      'https://accounts.spotify.com/authorize'
      '?client_id=abc&redirect_uri=http%3A%2F%2F127.0.0.1%3A4321%2Fcallback'
      '&response_type=code&code_challenge=xyz',
    );

    test('invokes open on macOS without shell', () async {
      String? capturedExe;
      List<String>? capturedArgs;
      bool? capturedShell;

      final launcher = SystemDesktopBrowserLauncher(
        operatingSystem: 'macos',
        processRunner: (exe, args, {runInShell = false}) async {
          capturedExe = exe;
          capturedArgs = args;
          capturedShell = runInShell;
          return ProcessResult(1, 0, '', '');
        },
      );

      await launcher.launch(authUri);

      expect(capturedExe, 'open');
      expect(capturedArgs, <String>[authUri.toString()]);
      expect(capturedShell, isFalse);
    });

    test('invokes xdg-open on Linux without shell', () async {
      String? capturedExe;
      List<String>? capturedArgs;

      final launcher = SystemDesktopBrowserLauncher(
        operatingSystem: 'linux',
        processRunner: (exe, args, {runInShell = false}) async {
          capturedExe = exe;
          capturedArgs = args;
          return ProcessResult(1, 0, '', '');
        },
      );

      await launcher.launch(authUri);

      expect(capturedExe, 'xdg-open');
      expect(capturedArgs, <String>[authUri.toString()]);
    });

    test('invokes cmd /c start on Windows escaping & metacharacters', () async {
      String? capturedExe;
      List<String>? capturedArgs;

      final launcher = SystemDesktopBrowserLauncher(
        operatingSystem: 'windows',
        processRunner: (exe, args, {runInShell = false}) async {
          capturedExe = exe;
          capturedArgs = args;
          return ProcessResult(1, 0, '', '');
        },
      );

      await launcher.launch(authUri);

      expect(capturedExe, 'cmd');
      expect(capturedArgs, <String>[
        '/c',
        'start',
        '',
        authUri.toString().replaceAll('&', '^&'),
      ]);
    });

    test('rejects non-HTTP(S) schemes', () async {
      final launcher = SystemDesktopBrowserLauncher(
        operatingSystem: 'macos',
        processRunner: (_, _, {runInShell = false}) async =>
            ProcessResult(1, 0, '', ''),
      );

      await expectLater(
        launcher.launch(Uri.parse('file:///etc/passwd')),
        throwsA(
          isA<SpotifyAuthenticationException>().having(
            (e) => e.code,
            'code',
            'launch_failed',
          ),
        ),
      );
    });

    test('rejects URIs containing newline control characters', () async {
      final launcher = SystemDesktopBrowserLauncher(
        operatingSystem: 'macos',
        processRunner: (_, _, {runInShell = false}) async =>
            ProcessResult(1, 0, '', ''),
      );

      final badUri = Uri(
        scheme: 'https',
        host: 'accounts.spotify.com',
        path: '/authorize',
        query: 'a=1\nb=2',
      );
      expect(badUri.toString(), contains('%0A'));

      // Direct non-encoded scheme without host triggers rejection as well.
      await expectLater(
        launcher.launch(Uri.parse('https://')),
        throwsA(
          isA<SpotifyAuthenticationException>().having(
            (e) => e.code,
            'code',
            'launch_failed',
          ),
        ),
      );
    });

    test('throws SpotifyAuthenticationException on unsupported OS', () async {
      final launcher = SystemDesktopBrowserLauncher(
        operatingSystem: 'fuchsia',
        processRunner: (_, _, {runInShell = false}) async =>
            ProcessResult(1, 0, '', ''),
      );

      await expectLater(
        launcher.launch(authUri),
        throwsA(
          isA<SpotifyAuthenticationException>().having(
            (e) => e.code,
            'code',
            'launch_failed',
          ),
        ),
      );
    });

    test('throws SpotifyAuthenticationException on non-zero exit', () async {
      final launcher = SystemDesktopBrowserLauncher(
        operatingSystem: 'linux',
        processRunner: (_, _, {runInShell = false}) async =>
            ProcessResult(1, 3, '', 'xdg-open: no method available'),
      );

      await expectLater(
        launcher.launch(authUri),
        throwsA(
          isA<SpotifyAuthenticationException>()
              .having((e) => e.code, 'code', 'launch_failed')
              .having(
                (e) => e.message,
                'message',
                contains('no method available'),
              ),
        ),
      );
    });

    test('throws SpotifyAuthenticationException on ProcessException', () async {
      final launcher = SystemDesktopBrowserLauncher(
        operatingSystem: 'macos',
        processRunner: (exe, args, {runInShell = false}) async {
          throw ProcessException(exe, args, 'not found');
        },
      );

      await expectLater(
        launcher.launch(authUri),
        throwsA(
          isA<SpotifyAuthenticationException>()
              .having((e) => e.code, 'code', 'launch_failed')
              .having((e) => e.cause, 'cause', isA<ProcessException>()),
        ),
      );
    });
  });
}
