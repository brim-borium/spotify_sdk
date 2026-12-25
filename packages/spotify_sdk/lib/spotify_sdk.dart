/// Flutter plugin for integrating with Spotify App Remote (Android/iOS) and
/// the Spotify Web Playback SDK.
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:spotify_sdk_platform_interface/spotify_sdk_platform_interface.dart';

export 'package:spotify_sdk_platform_interface/spotify_sdk_platform_interface.dart';

/// [SpotifySdk] holds the functionality to connect via Spotify Remote or
/// get an authToken to control the spotify playback.
class SpotifySdk {
  new _();

  /// Connects to Spotify Remote, returning a [bool] for confirmation.
  ///
  /// Pass an optional [reconnectPolicy] to opt in to automatic reconnection
  /// with exponential backoff and app-resume recovery on mobile App Remote
  /// sessions.
  static Future<bool> connectToSpotifyRemote({
    required String clientId,
    required String redirectUrl,
    String spotifyUri = '',
    bool asRadio = false,
    String? scope,
    String playerName = 'Spotify SDK',
    String? accessToken,
    ReconnectPolicy? reconnectPolicy,
  }) => SpotifySdkPlatform.instance.connectToSpotifyRemote(
    clientId: clientId,
    redirectUrl: redirectUrl,
    spotifyUri: spotifyUri,
    asRadio: asRadio,
    scope: scope,
    playerName: playerName,
    accessToken: accessToken,
    reconnectPolicy: reconnectPolicy,
  );

  /// Updates the active [ReconnectPolicy] governing automatic reconnection and
  /// app-resume recovery.
  ///
  /// Pass [ReconnectPolicy.disabled] to turn off automatic reconnection and
  /// cancel any pending retry timers.
  static void configureReconnectPolicy(ReconnectPolicy policy) =>
      SpotifySdkPlatform.instance.configureReconnectPolicy(policy);

  /// Configures the [SpotifyTokenStore] or [SpotifyAuthClient] used for
  /// serverless PKCE authentication and automatic token refresh.
  static void configureAuth({
    SpotifyTokenStore? tokenStore,
    SpotifyAuthClient? authClient,
  }) => SpotifySdkPlatform.instance.configureAuth(
    tokenStore: tokenStore,
    authClient: authClient,
  );

  /// Authenticates the user with Spotify using serverless OAuth 2.0 PKCE and
  /// returns a refreshable [SpotifyToken].
  ///
  /// - On **Android**, uses `AuthorizationResponse.Type.CODE` with
  ///   `PKCEInformation.sha256` (preserving native Spotify app SSO) and
  ///   exchanges the code client-side via `spotify_sdk_auth`.
  /// - On **iOS**, presents a silent `ASWebAuthenticationSession` without
  ///   triggering App Remote playback and exchanges the code client-side via
  ///   `spotify_sdk_auth`.
  /// - On **Web**, performs browser popup PKCE via `SpotifyAuthSession`.
  static Future<SpotifyToken> authorize({
    required String clientId,
    required String redirectUrl,
    String? scope,
    bool showDialog = false,
    bool prefersEphemeralSession = false,
  }) => SpotifySdkPlatform.instance.authorize(
    clientId: clientId,
    redirectUrl: redirectUrl,
    scope: scope,
    showDialog: showDialog,
    prefersEphemeralSession: prefersEphemeralSession,
  );

  /// Returns a valid Spotify access token from the active PKCE session,
  /// transparently refreshing an expired token when a refresh token is
  /// available.
  static Future<String> getValidAccessToken({bool forceRefresh = false}) =>
      SpotifySdkPlatform.instance.getValidAccessToken(
        forceRefresh: forceRefresh,
      );

  /// Returns an access token as a [String] using serverless OAuth 2.0 PKCE.
  ///
  /// Delegates to [authorize] across Android, iOS, and Web (silent on iOS;
  /// native Spotify app SSO with `Type.CODE` + PKCE on Android). [spotifyUri]
  /// and [asRadio] are deprecated and ignored under PKCE; call
  /// [connectToSpotifyRemote] when App Remote IPC playback is needed.
  static Future<String> getAccessToken({
    required String clientId,
    required String redirectUrl,
    // Retained for v5.x source compatibility; scheduled for removal in v6.0.0.
    // ignore: remove_deprecations_in_breaking_versions
    @Deprecated(
      'Ignored under PKCE; call connectToSpotifyRemote() for App Remote '
      'playback. Will be removed in v6.0.0.',
    )
    String spotifyUri = '',
    // Retained for v5.x source compatibility; scheduled for removal in v6.0.0.
    // ignore: remove_deprecations_in_breaking_versions
    @Deprecated(
      'Ignored under PKCE; call connectToSpotifyRemote() for App Remote '
      'playback. Will be removed in v6.0.0.',
    )
    bool asRadio = false,
    String? scope,
  }) => SpotifySdkPlatform.instance.getAccessToken(
    clientId: clientId,
    redirectUrl: redirectUrl,
    // Forward deprecated compatibility parameter to platform interface.
    // ignore: deprecated_member_use
    spotifyUri: spotifyUri,
    // Forward deprecated compatibility parameter to platform interface.
    // ignore: deprecated_member_use
    asRadio: asRadio,
    scope: scope,
  );

  /// Returns a swap token for Spotify using token swap authentication.
  static Future<String> getSwapToken({
    required String clientId,
    required String redirectUrl,
    String? scope,
    String? tokenSwapUrl,
  }) => SpotifySdkPlatform.instance.getSwapToken(
    clientId: clientId,
    redirectUrl: redirectUrl,
    scope: scope,
    tokenSwapUrl: tokenSwapUrl,
  );

  /// Checks if Spotify is installed on the device.
  static Future<bool> isSpotifyInstalled() =>
      SpotifySdkPlatform.instance.isSpotifyInstalled();

  /// Logs the user out and disconnects the app from the users spotify account.
  static Future<bool> disconnect() => SpotifySdkPlatform.instance.disconnect();

  /// Gets the current [CrossfadeState].
  static Future<CrossfadeState?> getCrossFadeState() =>
      SpotifySdkPlatform.instance.getCrossFadeState();

  /// Gets the current [PlayerState].
  static Future<PlayerState?> getPlayerState() =>
      SpotifySdkPlatform.instance.getPlayerState();

  /// Queues the given [spotifyUri].
  static Future<void> queue({required String spotifyUri}) =>
      SpotifySdkPlatform.instance.queue(spotifyUri: spotifyUri);

  /// Plays the given [spotifyUri].
  static Future<void> play({
    required String spotifyUri,
    bool asRadio = false,
  }) => SpotifySdkPlatform.instance.play(
    spotifyUri: spotifyUri,
    asRadio: asRadio,
  );

  /// Pauses the current playing track.
  static Future<void> pause() => SpotifySdkPlatform.instance.pause();

  /// Resumes the current paused track.
  static Future<void> resume() => SpotifySdkPlatform.instance.resume();

  /// Sets the playbackSpeed of the Podcast.
  static Future<void> setPodcastPlaybackSpeed({
    required PodcastPlaybackSpeed podcastPlaybackSpeed,
  }) => SpotifySdkPlatform.instance.setPodcastPlaybackSpeed(
    podcastPlaybackSpeed: podcastPlaybackSpeed,
  );

  /// Skips to the next track.
  static Future<void> skipNext() => SpotifySdkPlatform.instance.skipNext();

  /// Skips to the previous track.
  static Future<void> skipPrevious() =>
      SpotifySdkPlatform.instance.skipPrevious();

  /// Skips to track at specified index in album or playlist.
  static Future<void> skipToIndex({
    required String spotifyUri,
    required int trackIndex,
  }) => SpotifySdkPlatform.instance.skipToIndex(
    spotifyUri: spotifyUri,
    trackIndex: trackIndex,
  );

  /// Seeks the current track to the given [positionedMilliseconds].
  static Future<void> seekTo({required int positionedMilliseconds}) =>
      SpotifySdkPlatform.instance.seekTo(
        positionedMilliseconds: positionedMilliseconds,
      );

  /// Adds the given [relativeMilliseconds] to the current playback time.
  static Future<void> seekToRelativePosition({
    required int relativeMilliseconds,
  }) => SpotifySdkPlatform.instance.seekToRelativePosition(
    relativeMilliseconds: relativeMilliseconds,
  );

  /// Switch to local device for playback.
  static Future<void> switchToLocalDevice() =>
      SpotifySdkPlatform.instance.switchToLocalDevice();

  /// Toggles shuffle.
  static Future<void> toggleShuffle() =>
      SpotifySdkPlatform.instance.toggleShuffle();

  /// Toggles repeat.
  static Future<void> toggleRepeat() =>
      SpotifySdkPlatform.instance.toggleRepeat();

  /// Adds the given [spotifyUri] to the users library.
  static Future<void> addToLibrary({required String spotifyUri}) =>
      SpotifySdkPlatform.instance.addToLibrary(spotifyUri: spotifyUri);

  /// Removes the given [spotifyUri] from the users library.
  static Future<void> removeFromLibrary({required String spotifyUri}) =>
      SpotifySdkPlatform.instance.removeFromLibrary(spotifyUri: spotifyUri);

  /// Gets the [Capabilities] of the current user.
  static Future<Capabilities?> getCapabilities({required String spotifyUri}) =>
      SpotifySdkPlatform.instance.getCapabilities(spotifyUri: spotifyUri);

  /// Gets the [LibraryState] of the given [spotifyUri].
  static Future<LibraryState?> getLibraryState({required String spotifyUri}) =>
      SpotifySdkPlatform.instance.getLibraryState(spotifyUri: spotifyUri);

  /// Gets an image from a specified [imageUri].
  static Future<Uint8List?> getImage({
    required ImageUri imageUri,
    ImageDimension dimension = ImageDimension.medium,
  }) => SpotifySdkPlatform.instance.getImage(
    imageUri: imageUri,
    dimension: dimension,
  );

  /// Sets the shuffle mode.
  static Future<void> setShuffle({required bool shuffle}) =>
      SpotifySdkPlatform.instance.setShuffle(shuffle: shuffle);

  /// Sets the repeat mode.
  static Future<void> setRepeatMode({required SpotifyRepeatMode repeatMode}) =>
      SpotifySdkPlatform.instance.setRepeatMode(repeatMode: repeatMode);

  /// Gets the user's available Spotify Connect devices via
  /// `GET /v1/me/player/devices`.
  ///
  /// Requires an active PKCE session with the `user-read-playback-state` scope.
  static Future<List<SpotifyDevice>> getAvailableDevices() =>
      SpotifySdkPlatform.instance.getAvailableDevices();

  /// Transfers playback to the Spotify Connect device with [deviceId] via
  /// `PUT /v1/me/player`.
  ///
  /// When [play] is `true`, playback starts immediately on the target device.
  /// Requires an active PKCE session with the `user-modify-playback-state`
  /// scope.
  static Future<void> transferPlayback(String deviceId, {bool play = false}) =>
      SpotifySdkPlatform.instance.transferPlayback(deviceId, play: play);

  /// Gets the current playback volume (`0.0`..`1.0`), or `null` if unavailable.
  ///
  /// On Web, reads the active Web Playback SDK player volume (falling back to
  /// Spotify Connect). On mobile, reads the active Spotify Connect device
  /// volume via `GET /v1/me/player/devices`.
  static Future<double?> getVolume() => SpotifySdkPlatform.instance.getVolume();

  /// Sets the playback volume (`0.0`..`1.0`), optionally targeting [deviceId].
  ///
  /// On Web, uses `Spotify.Player.setVolume` for the local player and falls
  /// back to `PUT /v1/me/player/volume` for remote devices. On mobile, calls
  /// `PUT /v1/me/player/volume` using the active PKCE session.
  static Future<void> setVolume(double volume, {String? deviceId}) =>
      SpotifySdkPlatform.instance.setVolume(volume, deviceId: deviceId);

  /// Gets the user's current playback queue via `GET /v1/me/player/queue`.
  ///
  /// Requires an active PKCE session with the `user-read-currently-playing` or
  /// `user-read-playback-state` scope.
  static Future<PlaybackQueue> getQueue() =>
      SpotifySdkPlatform.instance.getQueue();

  /// Gets recommended content items from the native Spotify App Remote
  /// `ContentApi` (Android & iOS).
  ///
  /// Throws [SpotifyUnimplementedException] on Web.
  static Future<List<ContentItem>> getRecommendedContentItems([
    ContentType contentType = ContentType.defaultType,
  ]) => SpotifySdkPlatform.instance.getRecommendedContentItems(contentType);

  /// Gets child items of a container [ContentItem] from the native Spotify App
  /// Remote `ContentApi` (Android & iOS).
  ///
  /// [limit] and [offset] control pagination. Throws
  /// [SpotifyUnimplementedException] on Web.
  static Future<List<ContentItem>> getChildrenOfContentItem(
    ContentItem item, {
    int limit = 50,
    int offset = 0,
  }) => SpotifySdkPlatform.instance.getChildrenOfContentItem(
    item,
    limit: limit,
    offset: offset,
  );

  /// Plays a [ContentItem] via the native Spotify App Remote `ContentApi`
  /// (Android & iOS).
  ///
  /// Throws [SpotifyUnimplementedException] on Web.
  static Future<void> playContentItem(ContentItem item) =>
      SpotifySdkPlatform.instance.playContentItem(item);

  /// Renames the active Spotify Web Playback SDK player device.
  ///
  /// Visible across all Spotify Connect devices. Supported on Web; throws
  /// [SpotifyUnimplementedException] on Android and iOS.
  static Future<void> setName(String name) =>
      SpotifySdkPlatform.instance.setName(name);

  /// Subscribes to the [PlayerContext] and returns it.
  static Stream<PlayerContext> subscribePlayerContext() =>
      SpotifySdkPlatform.instance.subscribePlayerContext();

  /// Subscribes to the [PlayerState] and returns it.
  static Stream<PlayerState> subscribePlayerState() =>
      SpotifySdkPlatform.instance.subscribePlayerState();

  /// Subscribes to the [ConnectionStatus] and returns it.
  static Stream<ConnectionStatus> subscribeConnectionStatus() =>
      SpotifySdkPlatform.instance.subscribeConnectionStatus();

  /// Subscribes to the [Capabilities] of the current user.
  static Stream<Capabilities> subscribeCapabilities() =>
      SpotifySdkPlatform.instance.subscribeCapabilities();

  /// Subscribes to the [UserStatus] and returns it.
  static Stream<UserStatus> subscribeUserStatus() =>
      SpotifySdkPlatform.instance.subscribeUserStatus();
}
