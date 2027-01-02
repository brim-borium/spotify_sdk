import 'dart:async';
import 'dart:typed_data';

import 'package:spotify_sdk_platform_interface/spotify_sdk_platform_interface.dart';

/// Pluggable backend driver seam for `SpotifySdkDesktop`.
///
/// The default driver is `ConnectDesktopDriver`, which implements full
/// `SpotifySdkPlatform` semantics via Spotify Connect Web API REST endpoints
/// and `LoopbackOAuthAdapter` PKCE authentication. Additional desktop drivers
/// (such as a local Spotify Soloist WebSocket driver) can implement this
/// interface and be activated via `SpotifySdkDesktop.useDriver(...)` without
/// altering core `SpotifySdk`.
abstract interface class SpotifyDesktopDriver
    implements SpotifyAccessTokenProvider {
  /// Connects the desktop driver using the supplied credentials and optional
  /// [reconnectPolicy].
  Future<bool> connectToSpotifyRemote({
    required String clientId,
    required String redirectUrl,
    String spotifyUri = '',
    bool asRadio = false,
    String? scope,
    String playerName = 'Spotify SDK',
    String? accessToken,
    ReconnectPolicy? reconnectPolicy,
  });

  /// Updates the active [ReconnectPolicy] governing automatic reconnect
  /// retries and recovery.
  void configureReconnectPolicy(ReconnectPolicy policy);

  /// Configures the [SpotifyTokenStore] or [SpotifyAuthClient] used for
  /// serverless PKCE authentication and token refresh.
  void configureAuth({
    SpotifyTokenStore? tokenStore,
    SpotifyAuthClient? authClient,
  });

  /// Authenticates the user with Spotify using serverless OAuth 2.0 PKCE.
  Future<SpotifyToken> authorize({
    required String clientId,
    required String redirectUrl,
    String? scope,
    bool showDialog = false,
    bool prefersEphemeralSession = false,
  });

  /// Clears cached and persisted PKCE tokens from the active auth session.
  Future<void> clearAuth();

  /// Obtains a token via token-swap or PKCE authorization.
  Future<String> getSwapToken({
    required String clientId,
    required String redirectUrl,
    String? scope,
    String? tokenSwapUrl,
  });

  /// Checks whether a local Spotify desktop app or active desktop driver is
  /// available.
  Future<bool> isSpotifyInstalled();

  /// Disconnects active polling or local transport without wiping persisted
  /// PKCE tokens.
  Future<bool> disconnect();

  /// Gets the current [CrossfadeState], or `null` when unavailable.
  Future<CrossfadeState?> getCrossFadeState();

  /// Gets the current [PlayerState], or `null` when no playback is active.
  Future<PlayerState?> getPlayerState();

  /// Queues [spotifyUri] on the active playback device.
  Future<void> queue({required String spotifyUri});

  /// Starts playback of [spotifyUri].
  Future<void> play({required String spotifyUri, bool asRadio = false});

  /// Pauses playback.
  Future<void> pause();

  /// Resumes playback.
  Future<void> resume();

  /// Sets the podcast playback speed (if supported by the driver).
  Future<void> setPodcastPlaybackSpeed({
    required PodcastPlaybackSpeed podcastPlaybackSpeed,
  });

  /// Skips to the next track.
  Future<void> skipNext();

  /// Skips to the previous track.
  Future<void> skipPrevious();

  /// Skips to [trackIndex] inside [spotifyUri].
  Future<void> skipToIndex({
    required String spotifyUri,
    required int trackIndex,
  });

  /// Seeks the active playback item to [positionedMilliseconds].
  Future<void> seekTo({required int positionedMilliseconds});

  /// Seeks relative to the current playback position by [relativeMilliseconds].
  Future<void> seekToRelativePosition({required int relativeMilliseconds});

  /// Transfers playback to the local desktop device if available.
  Future<void> switchToLocalDevice();

  /// Toggles shuffle on or off.
  Future<void> toggleShuffle();

  /// Cycles repeat mode (`off` -> `context` -> `track` -> `off`).
  Future<void> toggleRepeat();

  /// Saves [spotifyUri] to the user's library.
  Future<void> addToLibrary({required String spotifyUri});

  /// Removes [spotifyUri] from the user's library.
  Future<void> removeFromLibrary({required String spotifyUri});

  /// Gets the current user's [Capabilities].
  Future<Capabilities?> getCapabilities();

  /// Gets the saved [LibraryState] for [spotifyUri].
  Future<LibraryState?> getLibraryState({required String spotifyUri});

  /// Fetches artwork image bytes for [imageUri].
  Future<Uint8List?> getImage({
    required ImageUri imageUri,
    ImageDimension dimension = ImageDimension.medium,
  });

  /// Explicitly sets shuffle mode.
  Future<void> setShuffle({required bool shuffle});

  /// Explicitly sets repeat mode.
  Future<void> setRepeatMode({required SpotifyRepeatMode repeatMode});

  /// Returns available Spotify Connect devices.
  Future<List<SpotifyDevice>> getAvailableDevices();

  /// Transfers playback to [deviceId].
  Future<void> transferPlayback(String deviceId, {bool play = false});

  /// Gets the current playback volume (`0.0`..`1.0`), or `null` if unavailable.
  Future<double?> getVolume();

  /// Sets the playback volume (`0.0`..`1.0`), optionally targeting [deviceId].
  Future<void> setVolume(double volume, {String? deviceId});

  /// Returns the current [PlaybackQueue].
  Future<PlaybackQueue> getQueue();

  /// Gets recommended content items (App Remote mobile-only by default).
  Future<List<ContentItem>> getRecommendedContentItems([
    SpotifyContentType contentType = SpotifyContentType.defaultType,
  ]);

  /// Gets child content items (App Remote mobile-only by default).
  Future<List<ContentItem>> getChildrenOfContentItem(
    ContentItem item, {
    int limit = 50,
    int offset = 0,
  });

  /// Plays a content item (App Remote mobile-only by default).
  Future<void> playContentItem(ContentItem item);

  /// Renames the active player device (if supported by the driver).
  Future<void> setName(String name);

  /// Broadcast stream of [PlayerContext] updates.
  Stream<PlayerContext> get playerContextStream;

  /// Broadcast stream of [PlayerState] updates.
  Stream<PlayerState> get playerStateStream;

  /// Broadcast stream of deterministic 4-phase [ConnectionStatus] updates.
  Stream<ConnectionStatus> get connectionStatusStream;

  /// Broadcast stream of [Capabilities] updates.
  Stream<Capabilities> get capabilitiesStream;

  /// Broadcast stream of [UserStatus] updates.
  Stream<UserStatus> get userStatusStream;

  /// Releases timers, streams, and owned HTTP/auth resources.
  Future<void> dispose();
}
