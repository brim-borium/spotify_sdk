import 'dart:async';
import 'dart:typed_data';

import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:spotify_sdk_auth/spotify_sdk_auth.dart';
import 'package:spotify_sdk_platform_interface/enums/content_type_enum.dart';
import 'package:spotify_sdk_platform_interface/enums/image_dimension_enum.dart';
import 'package:spotify_sdk_platform_interface/enums/podcast_playback_speed.dart';
import 'package:spotify_sdk_platform_interface/enums/repeat_mode_enum.dart';
import 'package:spotify_sdk_platform_interface/models/capabilities.dart';
import 'package:spotify_sdk_platform_interface/models/connection_status.dart';
import 'package:spotify_sdk_platform_interface/models/content_item.dart';
import 'package:spotify_sdk_platform_interface/models/crossfade_state.dart';
import 'package:spotify_sdk_platform_interface/models/image_uri.dart';
import 'package:spotify_sdk_platform_interface/models/library_state.dart';
import 'package:spotify_sdk_platform_interface/models/playback_queue.dart';
import 'package:spotify_sdk_platform_interface/models/player_context.dart';
import 'package:spotify_sdk_platform_interface/models/player_state.dart';
import 'package:spotify_sdk_platform_interface/models/reconnect_policy.dart';
import 'package:spotify_sdk_platform_interface/models/spotify_device.dart';
import 'package:spotify_sdk_platform_interface/models/user_status.dart';
import 'package:spotify_sdk_platform_interface/src/pigeon_spotify_sdk.dart';

export 'package:spotify_sdk_auth/spotify_sdk_auth.dart';
export 'package:spotify_sdk_platform_interface/enums/connection_state_enum.dart';
export 'package:spotify_sdk_platform_interface/enums/content_type_enum.dart';
export 'package:spotify_sdk_platform_interface/enums/image_dimension_enum.dart';
export 'package:spotify_sdk_platform_interface/enums/podcast_playback_speed.dart';
export 'package:spotify_sdk_platform_interface/enums/repeat_mode_enum.dart';
export 'package:spotify_sdk_platform_interface/exceptions/spotify_exceptions.dart';
export 'package:spotify_sdk_platform_interface/extensions/image_dimension_extension.dart';
export 'package:spotify_sdk_platform_interface/extensions/podcast_playback_speed_extension.dart';
export 'package:spotify_sdk_platform_interface/models/album.dart';
export 'package:spotify_sdk_platform_interface/models/artist.dart';
export 'package:spotify_sdk_platform_interface/models/capabilities.dart';
export 'package:spotify_sdk_platform_interface/models/connection_status.dart';
export 'package:spotify_sdk_platform_interface/models/content_item.dart';
export 'package:spotify_sdk_platform_interface/models/crossfade_state.dart';
export 'package:spotify_sdk_platform_interface/models/image_uri.dart';
export 'package:spotify_sdk_platform_interface/models/library_state.dart';
export 'package:spotify_sdk_platform_interface/models/playback_queue.dart';
export 'package:spotify_sdk_platform_interface/models/player_context.dart';
export 'package:spotify_sdk_platform_interface/models/player_options.dart';
export 'package:spotify_sdk_platform_interface/models/player_restrictions.dart';
export 'package:spotify_sdk_platform_interface/models/player_state.dart';
export 'package:spotify_sdk_platform_interface/models/reconnect_policy.dart';
export 'package:spotify_sdk_platform_interface/models/spotify_device.dart';
export 'package:spotify_sdk_platform_interface/models/track.dart';
export 'package:spotify_sdk_platform_interface/models/user_status.dart';
export 'package:spotify_sdk_platform_interface/src/pigeon_spotify_sdk.dart';
export 'package:spotify_sdk_platform_interface/src/spotify_connect_api_client.dart';

/// The interface that implementations of spotify_sdk must implement.
abstract class SpotifySdkPlatform extends PlatformInterface
    implements SpotifyAccessTokenProvider {
  /// Constructs a SpotifySdkPlatform.
  new() : super(token: _token);

  static final Object _token = Object();

  static SpotifySdkPlatform _instance = PigeonSpotifySdk();

  /// The default instance of [SpotifySdkPlatform] to use.
  ///
  /// Defaults to [PigeonSpotifySdk].
  static SpotifySdkPlatform get instance => _instance;

  /// Platform-specific implementations should set this with their own
  /// platform-specific class that extends [SpotifySdkPlatform] when
  /// they register themselves.
  static set instance(SpotifySdkPlatform instance) {
    PlatformInterface.verifyToken(instance, _token);
    _instance = instance;
  }

  /// Connects to Spotify Remote, returning a [bool] for confirmation.
  ///
  /// Pass an optional [reconnectPolicy] to opt in to automatic reconnection
  /// with exponential backoff and app-resume recovery.
  Future<bool> connectToSpotifyRemote({
    required String clientId,
    required String redirectUrl,
    String spotifyUri = '',
    bool asRadio = false,
    String? scope,
    String playerName = 'Spotify SDK',
    String? accessToken,
    ReconnectPolicy? reconnectPolicy,
  }) {
    throw UnimplementedError(
      'connectToSpotifyRemote() has not been implemented.',
    );
  }

  /// Updates the active [ReconnectPolicy] governing automatic reconnection and
  /// app-resume recovery.
  ///
  /// Pass [ReconnectPolicy.disabled] to turn off automatic reconnection and
  /// cancel any pending retry timers.
  void configureReconnectPolicy(ReconnectPolicy policy) {
    throw UnimplementedError(
      'configureReconnectPolicy() has not been implemented.',
    );
  }

  /// Configures the [SpotifyTokenStore] or [SpotifyAuthClient] used for
  /// serverless PKCE authentication and automatic token refresh.
  void configureAuth({
    SpotifyTokenStore? tokenStore,
    SpotifyAuthClient? authClient,
  }) {
    throw UnimplementedError('configureAuth() has not been implemented.');
  }

  /// Authenticates the user with Spotify using serverless OAuth 2.0 PKCE and
  /// returns a refreshable [SpotifyToken].
  ///
  /// - On **Android**, uses `AuthorizationResponse.Type.CODE` with
  ///   `PKCEInformation.sha256` (preserving native Spotify app SSO) and
  ///   exchanges the code client-side via `spotify_sdk_auth`.
  /// - On **iOS**, presents a silent `ASWebAuthenticationSession` without
  ///   triggering App Remote playback and exchanges the code client-side via
  ///   `spotify_sdk_auth`.
  /// - On **Web**, performs browser popup PKCE via `SpotifyAuthClient` and
  ///   `BrowserWindowAdapter`.
  Future<SpotifyToken> authorize({
    required String clientId,
    required String redirectUrl,
    String? scope,
    bool showDialog = false,
    bool prefersEphemeralSession = false,
  }) {
    throw UnimplementedError('authorize() has not been implemented.');
  }

  /// Returns a valid Spotify access token from the active PKCE session,
  /// transparently refreshing an expired token when a refresh token is
  /// available.
  @override
  Future<String> getValidAccessToken({bool forceRefresh = false}) {
    throw UnimplementedError('getValidAccessToken() has not been implemented.');
  }

  /// Clears any cached and persisted PKCE tokens from the active auth session
  /// without touching the native App Remote connection.
  Future<void> clearAuth() {
    throw UnimplementedError('clearAuth() has not been implemented.');
  }

  /// Returns an access token as a [String] using serverless OAuth 2.0 PKCE.
  ///
  /// Delegates to [authorize] across Android, iOS, and Web (silent on iOS;
  /// native Spotify app SSO with `Type.CODE` + PKCE on Android). [spotifyUri]
  /// and [asRadio] are deprecated and ignored under PKCE; call
  /// [connectToSpotifyRemote] when App Remote IPC playback is needed.
  Future<String> getAccessToken({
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
  }) {
    throw UnimplementedError('getAccessToken() has not been implemented.');
  }

  /// Returns a swap token for Spotify using token swap authentication.
  Future<String> getSwapToken({
    required String clientId,
    required String redirectUrl,
    String? scope,
    String? tokenSwapUrl,
  }) {
    throw UnimplementedError('getSwapToken() has not been implemented.');
  }

  /// Checks if Spotify is installed on the device.
  Future<bool> isSpotifyInstalled() {
    throw UnimplementedError('isSpotifyInstalled() has not been implemented.');
  }

  /// Logs the user out and disconnects the app from the users spotify account.
  Future<bool> disconnect() {
    throw UnimplementedError('disconnect() has not been implemented.');
  }

  /// Gets the current [CrossfadeState].
  Future<CrossfadeState?> getCrossFadeState() {
    throw UnimplementedError('getCrossFadeState() has not been implemented.');
  }

  /// Gets the current [PlayerState].
  Future<PlayerState?> getPlayerState() {
    throw UnimplementedError('getPlayerState() has not been implemented.');
  }

  /// Queues the given [spotifyUri].
  Future<void> queue({required String spotifyUri}) {
    throw UnimplementedError('queue() has not been implemented.');
  }

  /// Plays the given [spotifyUri].
  Future<void> play({required String spotifyUri, bool asRadio = false}) {
    throw UnimplementedError('play() has not been implemented.');
  }

  /// Pauses the current playing track.
  Future<void> pause() {
    throw UnimplementedError('pause() has not been implemented.');
  }

  /// Resumes the current paused track.
  Future<void> resume() {
    throw UnimplementedError('resume() has not been implemented.');
  }

  /// Sets the playbackSpeed of the Podcast.
  Future<void> setPodcastPlaybackSpeed({
    required PodcastPlaybackSpeed podcastPlaybackSpeed,
  }) {
    throw UnimplementedError(
      'setPodcastPlaybackSpeed() has not been implemented.',
    );
  }

  /// Skips to the next track.
  Future<void> skipNext() {
    throw UnimplementedError('skipNext() has not been implemented.');
  }

  /// Skips to the previous track.
  Future<void> skipPrevious() {
    throw UnimplementedError('skipPrevious() has not been implemented.');
  }

  /// Skips to track at specified index in album or playlist.
  Future<void> skipToIndex({
    required String spotifyUri,
    required int trackIndex,
  }) {
    throw UnimplementedError('skipToIndex() has not been implemented.');
  }

  /// Seeks the current track to the given [positionedMilliseconds].
  Future<void> seekTo({required int positionedMilliseconds}) {
    throw UnimplementedError('seekTo() has not been implemented.');
  }

  /// Adds the given [relativeMilliseconds] to the current playback time.
  Future<void> seekToRelativePosition({required int relativeMilliseconds}) {
    throw UnimplementedError(
      'seekToRelativePosition() has not been implemented.',
    );
  }

  /// Switch to local device for playback.
  Future<void> switchToLocalDevice() {
    throw UnimplementedError('switchToLocalDevice() has not been implemented.');
  }

  /// Toggles shuffle.
  Future<void> toggleShuffle() {
    throw UnimplementedError('toggleShuffle() has not been implemented.');
  }

  /// Toggles repeat.
  Future<void> toggleRepeat() {
    throw UnimplementedError('toggleRepeat() has not been implemented.');
  }

  /// Adds the given [spotifyUri] to the users library.
  Future<void> addToLibrary({required String spotifyUri}) {
    throw UnimplementedError('addToLibrary() has not been implemented.');
  }

  /// Removes the given [spotifyUri] from the users library.
  Future<void> removeFromLibrary({required String spotifyUri}) {
    throw UnimplementedError('removeFromLibrary() has not been implemented.');
  }

  /// Gets the [Capabilities] of the current user.
  ///
  /// The optional [spotifyUri] parameter is deprecated and ignored on all
  /// platforms (tracked for v6.0.0 removal in #328).
  Future<Capabilities?> getCapabilities({
    // Retained for v5.x compatibility; removal tracked in #328.
    // ignore: remove_deprecations_in_breaking_versions
    @Deprecated('Ignored on all platforms. Will be removed in v6.0.0.')
    String spotifyUri = '',
  }) {
    throw UnimplementedError('getCapabilities() has not been implemented.');
  }

  /// Gets the [LibraryState] of the given [spotifyUri].
  Future<LibraryState?> getLibraryState({required String spotifyUri}) {
    throw UnimplementedError('getLibraryState() has not been implemented.');
  }

  /// Gets an image from a specified [imageUri].
  Future<Uint8List?> getImage({
    required ImageUri imageUri,
    ImageDimension dimension = ImageDimension.medium,
  }) {
    throw UnimplementedError('getImage() has not been implemented.');
  }

  /// Sets the shuffle mode.
  Future<void> setShuffle({required bool shuffle}) {
    throw UnimplementedError('setShuffle() has not been implemented.');
  }

  /// Sets the repeat mode.
  Future<void> setRepeatMode({required SpotifyRepeatMode repeatMode}) {
    throw UnimplementedError('setRepeatMode() has not been implemented.');
  }

  /// Gets the user's available Spotify Connect devices via
  /// `GET /v1/me/player/devices`.
  Future<List<SpotifyDevice>> getAvailableDevices() {
    throw UnimplementedError('getAvailableDevices() has not been implemented.');
  }

  /// Transfers playback to the Spotify Connect device with [deviceId] via
  /// `PUT /v1/me/player`.
  Future<void> transferPlayback(String deviceId, {bool play = false}) {
    throw UnimplementedError('transferPlayback() has not been implemented.');
  }

  /// Gets the current playback volume (`0.0`..`1.0`), or `null` if unavailable.
  Future<double?> getVolume() {
    throw UnimplementedError('getVolume() has not been implemented.');
  }

  /// Sets the playback volume (`0.0`..`1.0`), optionally targeting [deviceId].
  Future<void> setVolume(double volume, {String? deviceId}) {
    throw UnimplementedError('setVolume() has not been implemented.');
  }

  /// Gets the user's current playback queue via `GET /v1/me/player/queue`.
  Future<PlaybackQueue> getQueue() {
    throw UnimplementedError('getQueue() has not been implemented.');
  }

  /// Gets recommended content items from the native Spotify App Remote
  /// `ContentApi` (Android & iOS).
  Future<List<ContentItem>> getRecommendedContentItems([
    SpotifyContentType contentType = SpotifyContentType.defaultType,
  ]) {
    throw UnimplementedError(
      'getRecommendedContentItems() has not been implemented.',
    );
  }

  /// Gets child content items for a container [ContentItem] from the native
  /// Spotify App Remote `ContentApi` (Android & iOS).
  Future<List<ContentItem>> getChildrenOfContentItem(
    ContentItem item, {
    int limit = 50,
    int offset = 0,
  }) {
    throw UnimplementedError(
      'getChildrenOfContentItem() has not been implemented.',
    );
  }

  /// Plays a [ContentItem] via the native Spotify App Remote `ContentApi`
  /// (Android & iOS).
  Future<void> playContentItem(ContentItem item) {
    throw UnimplementedError('playContentItem() has not been implemented.');
  }

  /// Renames the active Spotify Web Playback SDK player device.
  ///
  /// Supported on Web; throws [SpotifyUnimplementedException] on mobile.
  Future<void> setName(String name) {
    throw UnimplementedError('setName() has not been implemented.');
  }

  /// Subscribes to the [PlayerContext] and returns it.
  Stream<PlayerContext> subscribePlayerContext() {
    throw UnimplementedError(
      'subscribePlayerContext() has not been implemented.',
    );
  }

  /// Subscribes to the [PlayerState] and returns it.
  Stream<PlayerState> subscribePlayerState() {
    throw UnimplementedError(
      'subscribePlayerState() has not been implemented.',
    );
  }

  /// Subscribes to the [ConnectionStatus] and returns it.
  Stream<ConnectionStatus> subscribeConnectionStatus() {
    throw UnimplementedError(
      'subscribeConnectionStatus() has not been implemented.',
    );
  }

  /// Subscribes to the [Capabilities] of the current user.
  Stream<Capabilities> subscribeCapabilities() {
    throw UnimplementedError(
      'subscribeCapabilities() has not been implemented.',
    );
  }

  /// Subscribes to the [UserStatus] and returns it.
  Stream<UserStatus> subscribeUserStatus() {
    throw UnimplementedError('subscribeUserStatus() has not been implemented.');
  }
}
