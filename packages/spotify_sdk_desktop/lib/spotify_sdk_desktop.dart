/// The macOS, Windows, and Linux desktop platform implementation of
/// `spotify_sdk`.
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:spotify_sdk_desktop/src/connect/adaptive_poller.dart';
import 'package:spotify_sdk_desktop/src/connect/connect_desktop_driver.dart';
import 'package:spotify_sdk_desktop/src/connect/desktop_polling_config.dart';
import 'package:spotify_sdk_desktop/src/driver/spotify_desktop_driver.dart';
import 'package:spotify_sdk_desktop/src/platform/desktop_browser_launcher.dart';
import 'package:spotify_sdk_desktop/src/platform/desktop_spotify_availability.dart';
import 'package:spotify_sdk_platform_interface/logging/logger.dart';
import 'package:spotify_sdk_platform_interface/spotify_sdk_platform_interface.dart';

export 'package:spotify_sdk_auth/spotify_sdk_auth.dart';
export 'package:spotify_sdk_desktop/src/connect/adaptive_poller.dart'
    show AdaptivePollOutcome, DesktopTimerFactory;
export 'package:spotify_sdk_desktop/src/connect/connect_desktop_driver.dart';
export 'package:spotify_sdk_desktop/src/connect/desktop_polling_config.dart';
export 'package:spotify_sdk_desktop/src/driver/spotify_desktop_driver.dart';
export 'package:spotify_sdk_desktop/src/platform/desktop_browser_launcher.dart';
export 'package:spotify_sdk_desktop/src/platform/desktop_spotify_availability.dart';

/// Federated desktop (`macos`, `windows`, `linux`) implementation of
/// [SpotifySdkPlatform].
///
/// Uses a pluggable [SpotifyDesktopDriver] seam (defaulting to
/// [ConnectDesktopDriver]) so alternative desktop transports can be configured
/// directly through `spotify_sdk_desktop` without cluttering core `SpotifySdk`.
class SpotifySdkDesktop extends SpotifySdkPlatform {
  /// Creates a [SpotifySdkDesktop] backed by [driver] (defaulting to
  /// [ConnectDesktopDriver]).
  new({SpotifyDesktopDriver? driver, Logger? logger})
    : _logger = logger ?? Logger(),
      _ownsDriver = driver == null {
    _driver = driver ?? ConnectDesktopDriver(logger: _logger);
    _playerContextRelay = _BroadcastStreamRelay<PlayerContext>(
      () => _driver.playerContextStream,
    );
    _playerStateRelay = _BroadcastStreamRelay<PlayerState>(
      () => _driver.playerStateStream,
    );
    _connectionStatusRelay = _BroadcastStreamRelay<ConnectionStatus>(
      () => _driver.connectionStatusStream,
    );
    _capabilitiesRelay = _BroadcastStreamRelay<Capabilities>(
      () => _driver.capabilitiesStream,
    );
    _userStatusRelay = _BroadcastStreamRelay<UserStatus>(
      () => _driver.userStatusStream,
    );
  }

  /// Registers [SpotifySdkDesktop] as the default [SpotifySdkPlatform]
  /// instance for macOS, Windows, and Linux.
  static void registerWith() {
    SpotifySdkPlatform.instance = SpotifySdkDesktop();
  }

  /// Returns the currently registered [SpotifySdkDesktop] platform instance,
  /// or `null` when another platform implementation is active.
  static SpotifySdkDesktop? get registeredInstance {
    final current = SpotifySdkPlatform.instance;
    return current is SpotifySdkDesktop ? current : null;
  }

  /// Activates [driver] on the registered [SpotifySdkDesktop] instance (or
  /// registers a new [SpotifySdkDesktop] backed by [driver]).
  ///
  /// Existing listeners subscribed to the 5 eager broadcast streams remain
  /// attached seamlessly across driver swaps.
  // Reuses and mutates SpotifySdkPlatform.instance rather than always
  // allocating a fresh instance.
  // ignore: prefer_constructors_over_static_methods
  static SpotifySdkDesktop useDriver(
    SpotifyDesktopDriver driver, {
    Logger? logger,
    bool takeOwnership = false,
  }) {
    final current = registeredInstance;
    if (current != null && !current._disposed) {
      current.replaceDriver(driver, takeOwnership: takeOwnership);
      return current;
    }
    final instance = SpotifySdkDesktop(driver: driver, logger: logger)
      .._ownsDriver = takeOwnership;
    SpotifySdkPlatform.instance = instance;
    return instance;
  }

  /// Configures and activates a [ConnectDesktopDriver] with optional polling,
  /// browser launcher, OAuth adapter, or token store customization.
  static SpotifySdkDesktop useConnect({
    DesktopPollingConfig pollingConfig = const DesktopPollingConfig(),
    DesktopBrowserLauncher? browserLauncher,
    DesktopSpotifyAvailabilityChecker? availabilityChecker,
    SpotifyOAuthAdapter? oauthAdapter,
    SpotifyTokenStore? tokenStore,
    SpotifyAuthClient? authClient,
    http.Client? httpClient,
    DesktopTimerFactory? timerFactory,
    Logger? logger,
  }) {
    final effectiveLogger = logger ?? Logger();
    final driver = ConnectDesktopDriver(
      pollingConfig: pollingConfig,
      browserLauncher: browserLauncher,
      availabilityChecker: availabilityChecker,
      oauthAdapter: oauthAdapter,
      tokenStore: tokenStore,
      authClient: authClient,
      httpClient: httpClient,
      timerFactory: timerFactory,
      logger: effectiveLogger,
    );
    return useDriver(driver, logger: effectiveLogger, takeOwnership: true);
  }

  final Logger _logger;
  late SpotifyDesktopDriver _driver;
  bool _ownsDriver;
  bool _disposed = false;

  late final _BroadcastStreamRelay<PlayerContext> _playerContextRelay;
  late final _BroadcastStreamRelay<PlayerState> _playerStateRelay;
  late final _BroadcastStreamRelay<ConnectionStatus> _connectionStatusRelay;
  late final _BroadcastStreamRelay<Capabilities> _capabilitiesRelay;
  late final _BroadcastStreamRelay<UserStatus> _userStatusRelay;

  /// The active [SpotifyDesktopDriver] backing this platform instance.
  SpotifyDesktopDriver get driver => _driver;

  /// Replaces the active [SpotifyDesktopDriver] while preserving all existing
  /// broadcast stream subscriptions.
  ///
  /// When the previous driver was owned by this [SpotifySdkDesktop] instance,
  /// it is disposed automatically unless [disposePrevious] is `false`.
  void replaceDriver(
    SpotifyDesktopDriver driver, {
    bool takeOwnership = false,
    bool disposePrevious = true,
  }) {
    if (identical(_driver, driver)) {
      return;
    }
    final previous = _driver;
    final shouldDisposePrevious = disposePrevious && _ownsDriver;
    _driver = driver;
    _ownsDriver = takeOwnership;

    _playerContextRelay.rebind();
    _playerStateRelay.rebind();
    _connectionStatusRelay.rebind();
    _capabilitiesRelay.rebind();
    _userStatusRelay.rebind();

    if (shouldDisposePrevious) {
      unawaited(previous.dispose());
    }
  }

  /// Releases all stream relays and disposes the active driver if owned.
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    await _playerContextRelay.dispose();
    await _playerStateRelay.dispose();
    await _connectionStatusRelay.dispose();
    await _capabilitiesRelay.dispose();
    await _userStatusRelay.dispose();
    if (_ownsDriver) {
      await _driver.dispose();
    }
  }

  Future<T> _guard<T>(String method, Future<T> Function() action) async {
    try {
      return await action();
    } on SpotifyException catch (e) {
      _logger.e('$method failed with: ${e.message} (code: ${e.code})');
      rethrow;
    } on Exception catch (e) {
      final mapped = SpotifyPlatformExceptionMapper.fromException(e);
      _logger.e(
        '$method failed with: ${mapped.message} (code: ${mapped.code})',
      );
      throw mapped;
    }
  }

  @override
  Future<bool> connectToSpotifyRemote({
    required String clientId,
    required String redirectUrl,
    String spotifyUri = '',
    bool asRadio = false,
    String? scope,
    String playerName = 'Spotify SDK',
    String? accessToken,
    ReconnectPolicy? reconnectPolicy,
  }) => _guard(
    'connectToSpotifyRemote',
    () => _driver.connectToSpotifyRemote(
      clientId: clientId,
      redirectUrl: redirectUrl,
      spotifyUri: spotifyUri,
      asRadio: asRadio,
      scope: scope,
      playerName: playerName,
      accessToken: accessToken,
      reconnectPolicy: reconnectPolicy,
    ),
  );

  @override
  void configureReconnectPolicy(ReconnectPolicy policy) {
    _driver.configureReconnectPolicy(policy);
  }

  @override
  void configureAuth({
    SpotifyTokenStore? tokenStore,
    SpotifyAuthClient? authClient,
  }) {
    _driver.configureAuth(tokenStore: tokenStore, authClient: authClient);
  }

  @override
  Future<SpotifyToken> authorize({
    required String clientId,
    required String redirectUrl,
    String? scope,
    bool showDialog = false,
    bool prefersEphemeralSession = false,
  }) => _guard(
    'authorize',
    () => _driver.authorize(
      clientId: clientId,
      redirectUrl: redirectUrl,
      scope: scope,
      showDialog: showDialog,
      prefersEphemeralSession: prefersEphemeralSession,
    ),
  );

  @override
  Future<String> getValidAccessToken({bool forceRefresh = false}) => _guard(
    'getValidAccessToken',
    () => _driver.getValidAccessToken(forceRefresh: forceRefresh),
  );

  @override
  Future<void> clearAuth() => _guard('clearAuth', _driver.clearAuth);

  @override
  Future<String> getSwapToken({
    required String clientId,
    required String redirectUrl,
    String? scope,
    String? tokenSwapUrl,
  }) => _guard(
    'getSwapToken',
    () => _driver.getSwapToken(
      clientId: clientId,
      redirectUrl: redirectUrl,
      scope: scope,
      tokenSwapUrl: tokenSwapUrl,
    ),
  );

  @override
  Future<bool> isSpotifyInstalled() =>
      _guard('isSpotifyInstalled', _driver.isSpotifyInstalled);

  @override
  Future<bool> disconnect() => _guard('disconnect', _driver.disconnect);

  @override
  Future<CrossfadeState?> getCrossFadeState() =>
      _guard('getCrossFadeState', _driver.getCrossFadeState);

  @override
  Future<PlayerState?> getPlayerState() =>
      _guard('getPlayerState', _driver.getPlayerState);

  @override
  Future<void> queue({required String spotifyUri}) =>
      _guard('queue', () => _driver.queue(spotifyUri: spotifyUri));

  @override
  Future<void> play({required String spotifyUri, bool asRadio = false}) =>
      _guard(
        'play',
        () => _driver.play(spotifyUri: spotifyUri, asRadio: asRadio),
      );

  @override
  Future<void> pause() => _guard('pause', _driver.pause);

  @override
  Future<void> resume() => _guard('resume', _driver.resume);

  @override
  Future<void> setPodcastPlaybackSpeed({
    required PodcastPlaybackSpeed podcastPlaybackSpeed,
  }) => _guard(
    'setPodcastPlaybackSpeed',
    () => _driver.setPodcastPlaybackSpeed(
      podcastPlaybackSpeed: podcastPlaybackSpeed,
    ),
  );

  @override
  Future<void> skipNext() => _guard('skipNext', _driver.skipNext);

  @override
  Future<void> skipPrevious() => _guard('skipPrevious', _driver.skipPrevious);

  @override
  Future<void> skipToIndex({
    required String spotifyUri,
    required int trackIndex,
  }) => _guard(
    'skipToIndex',
    () => _driver.skipToIndex(spotifyUri: spotifyUri, trackIndex: trackIndex),
  );

  @override
  Future<void> seekTo({required int positionedMilliseconds}) => _guard(
    'seekTo',
    () => _driver.seekTo(positionedMilliseconds: positionedMilliseconds),
  );

  @override
  Future<void> seekToRelativePosition({required int relativeMilliseconds}) =>
      _guard(
        'seekToRelativePosition',
        () => _driver.seekToRelativePosition(
          relativeMilliseconds: relativeMilliseconds,
        ),
      );

  @override
  Future<void> switchToLocalDevice() =>
      _guard('switchToLocalDevice', _driver.switchToLocalDevice);

  @override
  Future<void> toggleShuffle() =>
      _guard('toggleShuffle', _driver.toggleShuffle);

  @override
  Future<void> toggleRepeat() => _guard('toggleRepeat', _driver.toggleRepeat);

  @override
  Future<void> addToLibrary({required String spotifyUri}) => _guard(
    'addToLibrary',
    () => _driver.addToLibrary(spotifyUri: spotifyUri),
  );

  @override
  Future<void> removeFromLibrary({required String spotifyUri}) => _guard(
    'removeFromLibrary',
    () => _driver.removeFromLibrary(spotifyUri: spotifyUri),
  );

  @override
  Future<Capabilities?> getCapabilities() =>
      _guard('getCapabilities', _driver.getCapabilities);

  @override
  Future<LibraryState?> getLibraryState({required String spotifyUri}) => _guard(
    'getLibraryState',
    () => _driver.getLibraryState(spotifyUri: spotifyUri),
  );

  @override
  Future<Uint8List?> getImage({
    required ImageUri imageUri,
    ImageDimension dimension = ImageDimension.medium,
  }) => _guard(
    'getImage',
    () => _driver.getImage(imageUri: imageUri, dimension: dimension),
  );

  @override
  Future<void> setShuffle({required bool shuffle}) =>
      _guard('setShuffle', () => _driver.setShuffle(shuffle: shuffle));

  @override
  Future<void> setRepeatMode({required SpotifyRepeatMode repeatMode}) => _guard(
    'setRepeatMode',
    () => _driver.setRepeatMode(repeatMode: repeatMode),
  );

  @override
  Future<List<SpotifyDevice>> getAvailableDevices() =>
      _guard('getAvailableDevices', _driver.getAvailableDevices);

  @override
  Future<void> transferPlayback(String deviceId, {bool play = false}) => _guard(
    'transferPlayback',
    () => _driver.transferPlayback(deviceId, play: play),
  );

  @override
  Future<double?> getVolume() => _guard('getVolume', _driver.getVolume);

  @override
  Future<void> setVolume(double volume, {String? deviceId}) =>
      _guard('setVolume', () => _driver.setVolume(volume, deviceId: deviceId));

  @override
  Future<PlaybackQueue> getQueue() => _guard('getQueue', _driver.getQueue);

  @override
  Future<List<ContentItem>> getRecommendedContentItems([
    SpotifyContentType contentType = SpotifyContentType.defaultType,
  ]) => _guard(
    'getRecommendedContentItems',
    () => _driver.getRecommendedContentItems(contentType),
  );

  @override
  Future<List<ContentItem>> getChildrenOfContentItem(
    ContentItem item, {
    int limit = 50,
    int offset = 0,
  }) => _guard(
    'getChildrenOfContentItem',
    () => _driver.getChildrenOfContentItem(item, limit: limit, offset: offset),
  );

  @override
  Future<void> playContentItem(ContentItem item) =>
      _guard('playContentItem', () => _driver.playContentItem(item));

  @override
  Future<void> setName(String name) =>
      _guard('setName', () => _driver.setName(name));

  @override
  Stream<PlayerContext> subscribePlayerContext() => _playerContextRelay.stream;

  @override
  Stream<PlayerState> subscribePlayerState() => _playerStateRelay.stream;

  @override
  Stream<ConnectionStatus> subscribeConnectionStatus() =>
      _connectionStatusRelay.stream;

  @override
  Stream<Capabilities> subscribeCapabilities() => _capabilitiesRelay.stream;

  @override
  Stream<UserStatus> subscribeUserStatus() => _userStatusRelay.stream;
}

class _BroadcastStreamRelay<T> {
  new(this._sourceGetter) {
    _controller = StreamController<T>.broadcast(
      onListen: _attach,
      onCancel: _detach,
    );
  }

  final Stream<T> Function() _sourceGetter;
  late final StreamController<T> _controller;
  // Cancelled in _detach, rebind, and dispose.
  // ignore: cancel_subscriptions
  StreamSubscription<T>? _subscription;
  bool _disposed = false;

  Stream<T> get stream => _controller.stream;

  void _attach() {
    if (_disposed || _subscription != null || !_controller.hasListener) {
      return;
    }
    _subscription = _sourceGetter().listen(
      (event) {
        if (!_disposed && !_controller.isClosed) {
          _controller.add(event);
        }
      },
      onError: (Object error, StackTrace stackTrace) {
        if (!_disposed && !_controller.isClosed) {
          _controller.addError(error, stackTrace);
        }
      },
    );
  }

  void _detach() {
    final sub = _subscription;
    _subscription = null;
    if (sub != null) {
      unawaited(sub.cancel());
    }
  }

  void rebind() {
    if (_disposed) {
      return;
    }
    _detach();
    if (_controller.hasListener) {
      _attach();
    }
  }

  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    final sub = _subscription;
    _subscription = null;
    await sub?.cancel();
    await _controller.close();
  }
}
