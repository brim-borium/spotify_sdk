// Example script prints Spotify desktop session updates to stdout.
// ignore_for_file: avoid_print

import 'package:spotify_sdk_desktop/spotify_sdk_desktop.dart';
import 'package:spotify_sdk_platform_interface/spotify_sdk_platform_interface.dart';

/// Demonstrates configuring `spotify_sdk_desktop` with loopback PKCE and
/// Spotify Connect REST on macOS, Windows, and Linux.
Future<void> main() async {
  // Register the default Connect REST driver (automatic when endorsed via
  // `spotify_sdk` on desktop, or opt in explicitly with custom polling).
  final desktop = SpotifySdkDesktop.useConnect(
    pollingConfig: const DesktopPollingConfig(
      playingInterval: Duration(seconds: 5),
      pausedInterval: Duration(seconds: 15),
      idleInterval: Duration(seconds: 30),
    ),
  );

  // Subscribe eagerly before connecting.
  final connectionSub = desktop.subscribeConnectionStatus().listen(
    (status) => print(
      'Connection: ${status.state.name} '
      '(connected=${status.connected}, attempt=${status.reconnectAttempt})',
    ),
    onError: (Object error) => print('Connection error: $error'),
  );
  final playerSub = desktop.subscribePlayerState().listen(
    (state) => print(
      'Now playing: ${state.track?.name ?? 'Idle'} '
      '(paused=${state.isPaused}, pos=${state.playbackPosition}ms)',
    ),
  );

  try {
    // Configure persistent token storage before calling authorize() or
    // connectToSpotifyRemote().
    desktop.configureAuth(tokenStore: InMemorySpotifyTokenStore());

    final installed = await desktop.isSpotifyInstalled();
    print('Spotify Desktop available locally: $installed');

    // Replace with your Spotify Developer Dashboard client ID and a registered
    // loopback redirect URI (never `http://localhost`).
    const clientId = String.fromEnvironment('SPOTIFY_CLIENT_ID');
    const redirectUrl = String.fromEnvironment(
      'SPOTIFY_REDIRECT_URL',
      defaultValue: 'http://127.0.0.1:8080/callback',
    );

    if (clientId.isEmpty) {
      print(
        'Pass --dart-define=SPOTIFY_CLIENT_ID=<id> to run live loopback PKCE.',
      );
      return;
    }

    await desktop.connectToSpotifyRemote(
      clientId: clientId,
      redirectUrl: redirectUrl,
      reconnectPolicy: const ReconnectPolicy(),
    );

    final devices = await desktop.getAvailableDevices();
    print('Connect devices: ${devices.map((d) => d.name).toList()}');

    // Disconnect stops polling without wiping persisted PKCE tokens.
    await desktop.disconnect();
  } finally {
    await playerSub.cancel();
    await connectionSub.cancel();
    await desktop.dispose();
  }
}
