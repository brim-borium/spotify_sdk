import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotify_sdk_desktop/spotify_sdk_desktop.dart';
import 'package:spotify_sdk_platform_interface/logging/logger.dart';
import 'package:spotify_sdk_platform_interface/spotify_sdk_platform_interface.dart';

class _RecordingLogger extends Logger {
  final List<String> errors = <String>[];

  @override
  void e(String message) => errors.add(message);

  @override
  void i(String message) {}
}

class _FakeDesktopDriver implements SpotifyDesktopDriver {
  new({this.name = 'fake'});

  final String name;
  final List<String> calls = <String>[];
  bool disposed = false;
  Exception? errorToThrow;

  final StreamController<PlayerContext> playerContextController =
      StreamController<PlayerContext>.broadcast();
  final StreamController<PlayerState> playerStateController =
      StreamController<PlayerState>.broadcast();
  final StreamController<ConnectionStatus> connectionStatusController =
      StreamController<ConnectionStatus>.broadcast();
  final StreamController<Capabilities> capabilitiesController =
      StreamController<Capabilities>.broadcast();
  final StreamController<UserStatus> userStatusController =
      StreamController<UserStatus>.broadcast();

  void _record(String method) {
    calls.add(method);
    if (errorToThrow != null) {
      throw errorToThrow!;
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
  }) async {
    _record('connectToSpotifyRemote');
    return true;
  }

  @override
  void configureReconnectPolicy(ReconnectPolicy policy) {
    calls.add('configureReconnectPolicy');
  }

  @override
  void configureAuth({
    SpotifyTokenStore? tokenStore,
    SpotifyAuthClient? authClient,
  }) {
    calls.add('configureAuth');
  }

  @override
  Future<SpotifyToken> authorize({
    required String clientId,
    required String redirectUrl,
    String? scope,
    bool showDialog = false,
    bool prefersEphemeralSession = false,
  }) async {
    _record('authorize');
    return const SpotifyToken(
      clientId: 'c1',
      accessToken: 'tok',
      refreshToken: 'ref',
      expiry: 4102444800,
    );
  }

  @override
  Future<String> getValidAccessToken({bool forceRefresh = false}) async {
    _record('getValidAccessToken');
    return 'tok';
  }

  @override
  Future<void> clearAuth() async => _record('clearAuth');

  @override
  Future<String> getSwapToken({
    required String clientId,
    required String redirectUrl,
    String? scope,
    String? tokenSwapUrl,
  }) async {
    _record('getSwapToken');
    return 'swap_tok';
  }

  @override
  Future<bool> isSpotifyInstalled() async {
    _record('isSpotifyInstalled');
    return true;
  }

  @override
  Future<bool> disconnect() async {
    _record('disconnect');
    return true;
  }

  @override
  Future<CrossfadeState?> getCrossFadeState() async {
    _record('getCrossFadeState');
    return null;
  }

  @override
  Future<PlayerState?> getPlayerState() async {
    _record('getPlayerState');
    return null;
  }

  @override
  Future<void> queue({required String spotifyUri}) async => _record('queue');

  @override
  Future<void> play({required String spotifyUri, bool asRadio = false}) async =>
      _record('play');

  @override
  Future<void> pause() async => _record('pause');

  @override
  Future<void> resume() async => _record('resume');

  @override
  Future<void> setPodcastPlaybackSpeed({
    required PodcastPlaybackSpeed podcastPlaybackSpeed,
  }) async => _record('setPodcastPlaybackSpeed');

  @override
  Future<void> skipNext() async => _record('skipNext');

  @override
  Future<void> skipPrevious() async => _record('skipPrevious');

  @override
  Future<void> skipToIndex({
    required String spotifyUri,
    required int trackIndex,
  }) async => _record('skipToIndex');

  @override
  Future<void> seekTo({required int positionedMilliseconds}) async =>
      _record('seekTo');

  @override
  Future<void> seekToRelativePosition({
    required int relativeMilliseconds,
  }) async => _record('seekToRelativePosition');

  @override
  Future<void> switchToLocalDevice() async => _record('switchToLocalDevice');

  @override
  Future<void> toggleShuffle() async => _record('toggleShuffle');

  @override
  Future<void> toggleRepeat() async => _record('toggleRepeat');

  @override
  Future<void> addToLibrary({required String spotifyUri}) async =>
      _record('addToLibrary');

  @override
  Future<void> removeFromLibrary({required String spotifyUri}) async =>
      _record('removeFromLibrary');

  @override
  Future<Capabilities?> getCapabilities() async {
    _record('getCapabilities');
    return Capabilities(canPlayOnDemand: true);
  }

  @override
  Future<LibraryState?> getLibraryState({required String spotifyUri}) async {
    _record('getLibraryState');
    return LibraryState(spotifyUri, isSaved: true, canSave: true);
  }

  @override
  Future<Uint8List?> getImage({
    required ImageUri imageUri,
    ImageDimension dimension = ImageDimension.medium,
  }) async {
    _record('getImage');
    return Uint8List.fromList(<int>[1, 2]);
  }

  @override
  Future<void> setShuffle({required bool shuffle}) async =>
      _record('setShuffle');

  @override
  Future<void> setRepeatMode({required SpotifyRepeatMode repeatMode}) async =>
      _record('setRepeatMode');

  @override
  Future<List<SpotifyDevice>> getAvailableDevices() async {
    _record('getAvailableDevices');
    return const <SpotifyDevice>[];
  }

  @override
  Future<void> transferPlayback(String deviceId, {bool play = false}) async =>
      _record('transferPlayback');

  @override
  Future<double?> getVolume() async {
    _record('getVolume');
    return 0.5;
  }

  @override
  Future<void> setVolume(double volume, {String? deviceId}) async =>
      _record('setVolume');

  @override
  Future<PlaybackQueue> getQueue() async {
    _record('getQueue');
    return const PlaybackQueue();
  }

  @override
  Future<List<ContentItem>> getRecommendedContentItems([
    SpotifyContentType contentType = SpotifyContentType.defaultType,
  ]) async {
    _record('getRecommendedContentItems');
    return const <ContentItem>[];
  }

  @override
  Future<List<ContentItem>> getChildrenOfContentItem(
    ContentItem item, {
    int limit = 50,
    int offset = 0,
  }) async {
    _record('getChildrenOfContentItem');
    return const <ContentItem>[];
  }

  @override
  Future<void> playContentItem(ContentItem item) async =>
      _record('playContentItem');

  @override
  Future<void> setName(String name) async => _record('setName');

  @override
  Stream<PlayerContext> get playerContextStream =>
      playerContextController.stream;

  @override
  Stream<PlayerState> get playerStateStream => playerStateController.stream;

  @override
  Stream<ConnectionStatus> get connectionStatusStream =>
      connectionStatusController.stream;

  @override
  Stream<Capabilities> get capabilitiesStream => capabilitiesController.stream;

  @override
  Stream<UserStatus> get userStatusStream => userStatusController.stream;

  @override
  Future<void> dispose() async {
    disposed = true;
    await playerContextController.close();
    await playerStateController.close();
    await connectionStatusController.close();
    await capabilitiesController.close();
    await userStatusController.close();
  }
}

void main() {
  late SpotifySdkPlatform originalPlatform;

  setUp(() {
    originalPlatform = SpotifySdkPlatform.instance;
  });

  tearDown(() async {
    final active = SpotifySdkDesktop.registeredInstance;
    SpotifySdkPlatform.instance = originalPlatform;
    if (active != null) {
      await active.dispose();
    }
  });

  group('SpotifySdkDesktop', () {
    test('registerWith registers ConnectDesktopDriver by default', () {
      SpotifySdkDesktop.registerWith();

      expect(SpotifySdkPlatform.instance, isA<SpotifySdkDesktop>());
      expect(
        SpotifySdkDesktop.registeredInstance?.driver,
        isA<ConnectDesktopDriver>(),
      );
    });

    test('useDriver and useConnect swap drivers while keeping eager stream '
        'subscriptions attached', () async {
      final driverA = _FakeDesktopDriver(name: 'A');
      final driverB = _FakeDesktopDriver(name: 'B');
      addTearDown(driverA.dispose);
      addTearDown(driverB.dispose);

      final desktop = SpotifySdkDesktop.useDriver(driverA);
      expect(identical(SpotifySdkPlatform.instance, desktop), isTrue);

      final connections = <ConnectionStatus>[];
      final connectionErrors = <Object>[];
      final contexts = <PlayerContext>[];
      final caps = <Capabilities>[];
      final users = <UserStatus>[];

      final sub1 = desktop.subscribeConnectionStatus().listen(
        connections.add,
        onError: connectionErrors.add,
      );
      final sub2 = desktop.subscribePlayerContext().listen(contexts.add);
      final sub3 = desktop.subscribeCapabilities().listen(caps.add);
      final sub4 = desktop.subscribeUserStatus().listen(users.add);
      addTearDown(() async {
        await sub1.cancel();
        await sub2.cancel();
        await sub3.cancel();
        await sub4.cancel();
      });

      driverA.connectionStatusController.add(
        const ConnectionStatus(
          'from A',
          null,
          null,
          connected: true,
          state: SpotifyConnectionState.connected,
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(connections.single.message, 'from A');

      // Swap driver via useDriver -> same SpotifySdkDesktop instance, relays
      // rebind to driverB automatically.
      final sameInstance = SpotifySdkDesktop.useDriver(driverB);
      expect(identical(sameInstance, desktop), isTrue);
      expect(identical(desktop.driver, driverB), isTrue);

      driverB.connectionStatusController.add(
        const ConnectionStatus(
          'from B',
          null,
          null,
          connected: false,
          state: SpotifyConnectionState.disconnected,
        ),
      );
      driverB.connectionStatusController.addError(
        const SpotifyConnectionException('err B', code: 'errB'),
      );
      driverB.playerContextController.add(
        PlayerContext('Ctx B', '', 'playlist', 'spotify:playlist:b'),
      );
      driverB.capabilitiesController.add(Capabilities(canPlayOnDemand: false));
      driverB.userStatusController.add(UserStatus(0, 'OK', 'B logged in'));
      await Future<void>.delayed(Duration.zero);

      expect(connections.map((c) => c.message).toList(), <String>[
        'from A',
        'from B',
      ]);
      expect(connectionErrors, hasLength(1));
      expect(contexts.single.uri, 'spotify:playlist:b');
      expect(caps.single.canPlayOnDemand, isFalse);
      expect(users.single.longMessage, 'B logged in');

      // useConnect replaces with a configured ConnectDesktopDriver.
      SpotifySdkDesktop.useConnect(
        pollingConfig: const DesktopPollingConfig(
          playingInterval: Duration(seconds: 7),
        ),
      );
      expect(desktop.driver, isA<ConnectDesktopDriver>());
      expect(
        (desktop.driver as ConnectDesktopDriver).pollingConfig.playingInterval,
        const Duration(seconds: 7),
      );
    });

    test('delegates all SpotifySdkPlatform methods and maps/logs exceptions', () async {
      final driver = _FakeDesktopDriver();
      final logger = _RecordingLogger();
      final desktop = SpotifySdkDesktop(driver: driver, logger: logger);
      addTearDown(() async {
        await desktop.dispose();
        await driver.dispose();
      });

      const item = ContentItem(
        id: '1',
        uri: 'spotify:playlist:1',
        imageUri: ImageUri(''),
        title: 'Title',
        subtitle: '',
        playable: true,
        hasChildren: false,
      );

      desktop
        ..configureAuth(tokenStore: InMemorySpotifyTokenStore())
        ..configureReconnectPolicy(const ReconnectPolicy());
      await desktop.connectToSpotifyRemote(
        clientId: 'c1',
        redirectUrl: 'http://127.0.0.1:8080/callback',
      );
      await desktop.authorize(
        clientId: 'c1',
        redirectUrl: 'http://127.0.0.1:8080/callback',
      );
      await desktop.getValidAccessToken();
      await desktop.clearAuth();
      await desktop.getSwapToken(
        clientId: 'c1',
        redirectUrl: 'http://127.0.0.1:8080/callback',
      );
      await desktop.isSpotifyInstalled();
      await desktop.disconnect();
      await desktop.getCrossFadeState();
      await desktop.getPlayerState();
      await desktop.queue(spotifyUri: 'spotify:track:1');
      await desktop.play(spotifyUri: 'spotify:track:1');
      await desktop.pause();
      await desktop.resume();
      await desktop.setPodcastPlaybackSpeed(
        podcastPlaybackSpeed: PodcastPlaybackSpeed.playbackSpeed_100,
      );
      await desktop.skipNext();
      await desktop.skipPrevious();
      await desktop.skipToIndex(spotifyUri: 'spotify:album:1', trackIndex: 0);
      await desktop.seekTo(positionedMilliseconds: 1000);
      await desktop.seekToRelativePosition(relativeMilliseconds: 500);
      await desktop.switchToLocalDevice();
      await desktop.toggleShuffle();
      await desktop.toggleRepeat();
      await desktop.addToLibrary(spotifyUri: 'spotify:track:1');
      await desktop.removeFromLibrary(spotifyUri: 'spotify:track:1');
      await desktop.getCapabilities();
      await desktop.getLibraryState(spotifyUri: 'spotify:track:1');
      await desktop.getImage(imageUri: const ImageUri('abc'));
      await desktop.setShuffle(shuffle: true);
      await desktop.setRepeatMode(repeatMode: SpotifyRepeatMode.context);
      await desktop.getAvailableDevices();
      await desktop.transferPlayback('dev1');
      await desktop.getVolume();
      await desktop.setVolume(0.5);
      await desktop.getQueue();
      await desktop.getRecommendedContentItems();
      await desktop.getChildrenOfContentItem(item);
      await desktop.playContentItem(item);
      await desktop.setName('Name');

      expect(driver.calls.length, 40);

      // Maps non-SpotifyException via SpotifyPlatformExceptionMapper and logs.
      driver.errorToThrow = PlatformException(
        code: 'playError',
        message: 'boom',
      );
      await expectLater(
        desktop.pause(),
        throwsA(isA<SpotifyPlaybackException>()),
      );
      expect(logger.errors, hasLength(1));

      // Preserves SpotifyException and logs.
      driver.errorToThrow = const SpotifyUnimplementedException(
        'nope',
        code: 'unimplemented',
      );
      await expectLater(
        desktop.setName('x'),
        throwsA(isA<SpotifyUnimplementedException>()),
      );
      expect(logger.errors, hasLength(2));

      // Unowned driver is not disposed when desktop is disposed.
      await desktop.dispose();
      expect(driver.disposed, isFalse);
    });
  });
}
