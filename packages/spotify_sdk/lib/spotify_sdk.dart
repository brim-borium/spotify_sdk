/// Flutter plugin for integrating with Spotify App Remote (Android/iOS) and
/// the Spotify Web Playback SDK.
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:spotify_sdk_platform_interface/spotify_sdk_platform_interface.dart';

export 'package:spotify_sdk_platform_interface/spotify_sdk_platform_interface.dart'
    hide PigeonSpotifySdk, SpotifyConnectApiClient;

/// Main entry point for authenticating with Spotify, connecting to Spotify
/// App Remote (Android/iOS) or the Web Playback SDK, and controlling playback.
class SpotifySdk {
  new _();

  /// Connects to Spotify App Remote (Android/iOS) or the Spotify Web Playback
  /// SDK, returning `true` once connected.
  ///
  /// Platform behavior:
  /// - **Android**: connects via Spotify App Remote IPC using [clientId] and
  ///   [redirectUrl]. Pass [reconnectPolicy] to opt in to automatic backoff
  ///   retries and foreground app-resume recovery. Other optional parameters
  ///   are ignored.
  /// - **iOS**: connects via `SPTAppRemote`. When [accessToken] is omitted,
  ///   switches to the Spotify app via `authorizeAndPlayURI` using
  ///   [spotifyUri], [asRadio], and [scope] (required to wake a suspended or
  ///   terminated Spotify app). When [accessToken] is supplied, calls
  ///   `connect()` directly without switching apps (only succeeds while
  ///   Spotify is already running). Pass [reconnectPolicy] to opt in to
  ///   automatic reconnection.
  /// - **Web**: initializes the Web Playback SDK with [playerName]. If
  ///   [accessToken] is omitted, runs PKCE [authorize] with [scope] (defaulting
  ///   to Web playback and library scopes). [spotifyUri], [asRadio], and
  ///   [reconnectPolicy] are ignored on Web.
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
  /// app-resume recovery on mobile App Remote sessions.
  ///
  /// Pass [ReconnectPolicy.disabled] to turn off automatic reconnection and
  /// cancel any pending retry timers. No-op on Web, where the Web Playback SDK
  /// manages browser socket recovery internally.
  static void configureReconnectPolicy(ReconnectPolicy policy) =>
      SpotifySdkPlatform.instance.configureReconnectPolicy(policy);

  /// Configures the [SpotifyTokenStore] or [SpotifyAuthClient] used for
  /// serverless PKCE authentication and automatic token refresh.
  ///
  /// By default, mobile uses an [InMemorySpotifyTokenStore] (tokens live for
  /// the current process) and Web uses [BrowserSpotifyTokenStore]
  /// (`localStorage`). Call this once at startup with a persistent store (for
  /// example, [CallbackSpotifyTokenStore] backed by `flutter_secure_storage`)
  /// before calling [authorize] or [getValidAccessToken].
  ///
  /// Passing a custom [authClient] overrides [tokenStore]. Platform adapters
  /// (Android/iOS Pigeon bridge and Web popup `BrowserWindowAdapter`) are
  /// supplied automatically during [authorize].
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
  /// - **Android**: uses `AuthorizationResponse.Type.CODE` with
  ///   `PKCEInformation.sha256` (native Spotify app SSO with Custom Tabs
  ///   fallback; requires `RedirectUriReceiverActivity` in
  ///   `AndroidManifest.xml`) and exchanges the code client-side.
  /// - **iOS**: presents a silent `ASWebAuthenticationSession` without
  ///   launching Spotify or starting playback. Custom URL schemes work on
  ///   iOS 13.0+; `https://` Universal Link callbacks require iOS 17.4+.
  ///   [prefersEphemeralSession] opts out of sharing Safari cookies on iOS.
  /// - **Web**: opens an OAuth popup window. `http://localhost` redirect URIs
  ///   are rejected; use `http://127.0.0.1:<port>/...` for local development.
  ///
  /// When [scope] is omitted (`null`), sensible default playback and library
  /// scopes are requested on all platforms. Pass an empty string (`''`) to
  /// omit the `scope` parameter. Set [showDialog] to `true` to force the
  /// Spotify consent screen.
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
  ///
  /// Set [forceRefresh] to `true` to refresh immediately even if the cached
  /// token has not yet expired. Throws [SpotifyAuthenticationException] if no
  /// session exists or if Spotify rejects the refresh token with
  /// `invalid_grant` (for example after Spotify's 180-day PKCE refresh-token
  /// cap), in which case stale tokens are automatically cleared.
  static Future<String> getValidAccessToken({bool forceRefresh = false}) =>
      SpotifySdkPlatform.instance.getValidAccessToken(
        forceRefresh: forceRefresh,
      );

  /// Clears cached and persisted PKCE tokens from the active auth session.
  ///
  /// Use this when logging a user out of PKCE authentication on Android, iOS,
  /// or Web. Unlike [disconnect], this does not tear down an active mobile
  /// App Remote IPC connection.
  static Future<void> clearAuth() => SpotifySdkPlatform.instance.clearAuth();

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

  /// Returns an authorization code for confidential backend token-swap flows.
  ///
  /// - **Android**: requests a non-PKCE `Type.CODE` authorization code
  ///   ([tokenSwapUrl] is ignored).
  /// - **iOS**: initiates `SPTSessionManager` token swap ([tokenSwapUrl] is
  ///   optional).
  /// - **Web**: ignores [tokenSwapUrl], performs PKCE [authorize], and returns
  ///   the resulting access token.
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

  /// Checks whether Spotify is available on the current platform.
  ///
  /// - **Android**: checks whether the Spotify app is installed.
  /// - **iOS**: checks `canOpenURL("spotify:")` (requires `spotify` in
  ///   `LSApplicationQueriesSchemes` within Apple's 50-scheme limit; otherwise
  ///   returns `false`).
  /// - **Web**: returns whether the Spotify Web Playback SDK script has
  ///   finished loading.
  static Future<bool> isSpotifyInstalled() =>
      SpotifySdkPlatform.instance.isSpotifyInstalled();

  /// Disconnects from Spotify App Remote (Android/iOS) or the Web Playback SDK.
  ///
  /// On Android and iOS, this tears down the App Remote IPC connection and
  /// cancels pending reconnect timers without clearing PKCE tokens (call
  /// [clearAuth] to sign out of PKCE). On Android, throws
  /// [SpotifyConnectionException] if not currently connected. On Web, also
  /// clears the active PKCE token store.
  static Future<bool> disconnect() => SpotifySdkPlatform.instance.disconnect();

  /// Gets the current [CrossfadeState], or `null` when unavailable.
  ///
  /// Always returns `null` on Web.
  static Future<CrossfadeState?> getCrossFadeState() =>
      SpotifySdkPlatform.instance.getCrossFadeState();

  /// Gets the current [PlayerState], or `null` if unavailable.
  static Future<PlayerState?> getPlayerState() =>
      SpotifySdkPlatform.instance.getPlayerState();

  /// Queues the given [spotifyUri].
  static Future<void> queue({required String spotifyUri}) =>
      SpotifySdkPlatform.instance.queue(spotifyUri: spotifyUri);

  /// Plays the given [spotifyUri].
  ///
  /// [asRadio] starts a radio station from [spotifyUri] on iOS and is ignored
  /// on Android and Web.
  static Future<void> play({
    required String spotifyUri,
    bool asRadio = false,
  }) => SpotifySdkPlatform.instance.play(
    spotifyUri: spotifyUri,
    asRadio: asRadio,
  );

  /// Pauses the currently playing track.
  static Future<void> pause() => SpotifySdkPlatform.instance.pause();

  /// Resumes the currently paused track.
  static Future<void> resume() => SpotifySdkPlatform.instance.resume();

  /// Sets the playback speed of the active podcast episode (0.5x to 3.0x).
  ///
  /// Supported on Android and iOS; silent no-op on Web.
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

  /// Switches Spotify playback to the local device.
  ///
  /// Supported on Android and Web; throws [SpotifyUnimplementedException] on
  /// iOS (use [transferPlayback] with [getAvailableDevices] instead).
  static Future<void> switchToLocalDevice() =>
      SpotifySdkPlatform.instance.switchToLocalDevice();

  /// Toggles shuffle.
  static Future<void> toggleShuffle() =>
      SpotifySdkPlatform.instance.toggleShuffle();

  /// Toggles repeat.
  static Future<void> toggleRepeat() =>
      SpotifySdkPlatform.instance.toggleRepeat();

  /// Adds the given [spotifyUri] to the user's library.
  static Future<void> addToLibrary({required String spotifyUri}) =>
      SpotifySdkPlatform.instance.addToLibrary(spotifyUri: spotifyUri);

  /// Removes the given [spotifyUri] from the user's library.
  static Future<void> removeFromLibrary({required String spotifyUri}) =>
      SpotifySdkPlatform.instance.removeFromLibrary(spotifyUri: spotifyUri);

  /// Gets the [Capabilities] of the current user.
  ///
  /// The optional [spotifyUri] parameter is deprecated and ignored on all
  /// platforms (tracked for v6.0.0 removal in #328). On Web, optimistically
  /// reports `canPlayOnDemand: true` unless an `Account Error` has been
  /// received.
  static Future<Capabilities?> getCapabilities({
    // Retained for v5.x compatibility; removal tracked in #328.
    // ignore: remove_deprecations_in_breaking_versions
    @Deprecated('Ignored on all platforms. Will be removed in v6.0.0.')
    String spotifyUri = '',
  }) => SpotifySdkPlatform.instance.getCapabilities(
    // Forward deprecated compatibility parameter to platform interface.
    // ignore: deprecated_member_use
    spotifyUri: spotifyUri,
  );

  /// Gets the [LibraryState] of the given [spotifyUri].
  static Future<LibraryState?> getLibraryState({required String spotifyUri}) =>
      SpotifySdkPlatform.instance.getLibraryState(spotifyUri: spotifyUri);

  /// Fetches artwork image bytes for [imageUri].
  ///
  /// [dimension] selects the requested resolution on Android and iOS and is
  /// ignored on Web.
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
  /// Requires an active PKCE session from [authorize] (or [getAccessToken])
  /// with the `user-read-playback-state` scope.
  static Future<List<SpotifyDevice>> getAvailableDevices() =>
      SpotifySdkPlatform.instance.getAvailableDevices();

  /// Transfers playback to the Spotify Connect device with [deviceId] via
  /// `PUT /v1/me/player`.
  ///
  /// When [play] is `true`, playback starts immediately on the target device.
  /// Requires an active PKCE session from [authorize] with the
  /// `user-modify-playback-state` scope.
  static Future<void> transferPlayback(String deviceId, {bool play = false}) =>
      SpotifySdkPlatform.instance.transferPlayback(deviceId, play: play);

  /// Gets the current playback volume (`0.0`..`1.0`), or `null` if unavailable.
  ///
  /// On Web, reads the active Web Playback SDK player volume (falling back to
  /// Spotify Connect). On mobile, reads the active Spotify Connect device
  /// volume via `GET /v1/me/player/devices` (requires an active PKCE session
  /// from [authorize]).
  static Future<double?> getVolume() => SpotifySdkPlatform.instance.getVolume();

  /// Sets the playback volume (`0.0`..`1.0`), optionally targeting [deviceId].
  ///
  /// On Web, uses `Spotify.Player.setVolume` for the local player and falls
  /// back to `PUT /v1/me/player/volume` for remote devices. On mobile, calls
  /// `PUT /v1/me/player/volume` using the active PKCE session from [authorize].
  static Future<void> setVolume(double volume, {String? deviceId}) =>
      SpotifySdkPlatform.instance.setVolume(volume, deviceId: deviceId);

  /// Gets the user's current playback queue via `GET /v1/me/player/queue`.
  ///
  /// Requires an active PKCE session from [authorize] with the
  /// `user-read-currently-playing` or `user-read-playback-state` scope.
  static Future<PlaybackQueue> getQueue() =>
      SpotifySdkPlatform.instance.getQueue();

  /// Gets recommended content items from the native Spotify App Remote
  /// `ContentApi` (Android & iOS).
  ///
  /// Throws [SpotifyUnimplementedException] on Web.
  static Future<List<ContentItem>> getRecommendedContentItems([
    SpotifyContentType contentType = SpotifyContentType.defaultType,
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

  /// Broadcast stream of [PlayerContext] changes.
  ///
  /// Safe to subscribe before calling [connectToSpotifyRemote] on all
  /// platforms.
  static Stream<PlayerContext> subscribePlayerContext() =>
      SpotifySdkPlatform.instance.subscribePlayerContext();

  /// Broadcast stream of [PlayerState] updates.
  ///
  /// Safe to subscribe before calling [connectToSpotifyRemote] on all
  /// platforms.
  static Stream<PlayerState> subscribePlayerState() =>
      SpotifySdkPlatform.instance.subscribePlayerState();

  /// Broadcast stream of [ConnectionStatus] lifecycle transitions.
  ///
  /// Safe to subscribe before calling [connectToSpotifyRemote]. Always attach
  /// an `onError` handler: on mobile, terminal socket/app failures (such as
  /// iOS `Socket SO_ERROR` when Spotify is terminated) emit both a
  /// `disconnected` status and a [SpotifyConnectionException] error event.
  static Stream<ConnectionStatus> subscribeConnectionStatus() =>
      SpotifySdkPlatform.instance.subscribeConnectionStatus();

  /// Broadcast stream of user [Capabilities] updates.
  ///
  /// Safe to subscribe before calling [connectToSpotifyRemote]. On Web, emits
  /// `canPlayOnDemand: true` on connect and `false` on `Account Error`.
  static Stream<Capabilities> subscribeCapabilities() =>
      SpotifySdkPlatform.instance.subscribeCapabilities();

  /// Broadcast stream of [UserStatus] updates.
  ///
  /// Safe to subscribe before calling [connectToSpotifyRemote]. Backed by
  /// native `userApi` on Android and synthesized from session/connection
  /// lifecycle events on iOS and Web.
  static Stream<UserStatus> subscribeUserStatus() =>
      SpotifySdkPlatform.instance.subscribeUserStatus();
}
