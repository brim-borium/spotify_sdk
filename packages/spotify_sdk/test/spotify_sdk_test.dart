import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:spotify_sdk/spotify_sdk.dart';

class MockSpotifySdkPlatform extends SpotifySdkPlatform
    with MockPlatformInterfaceMixin {
  final List<String> calls = <String>[];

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
    calls.add('authorize');
    return const SpotifyToken(
      clientId: 'client_123',
      accessToken: 'mock_pkce_token',
      refreshToken: 'mock_refresh_token',
      expiry: 2000000000,
    );
  }

  @override
  Future<String> getValidAccessToken({bool forceRefresh = false}) async {
    calls.add('getValidAccessToken');
    return 'mock_valid_token';
  }

  ReconnectPolicy? lastReconnectPolicy;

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
    calls.add('connectToSpotifyRemote');
    lastReconnectPolicy = reconnectPolicy;
    return true;
  }

  @override
  void configureReconnectPolicy(ReconnectPolicy policy) {
    calls.add('configureReconnectPolicy');
    lastReconnectPolicy = policy;
  }

  @override
  Future<void> clearAuth() async {
    calls.add('clearAuth');
  }

  @override
  Future<String> getAccessToken({
    required String clientId,
    required String redirectUrl,
    String spotifyUri = '',
    bool asRadio = false,
    String? scope,
  }) async {
    calls.add('getAccessToken');
    return 'mock_token';
  }

  @override
  Future<String> getSwapToken({
    required String clientId,
    required String redirectUrl,
    String? scope,
    String? tokenSwapUrl,
  }) async {
    calls.add('getSwapToken');
    return 'mock_swap';
  }

  @override
  Future<bool> isSpotifyInstalled() async {
    calls.add('isSpotifyInstalled');
    return true;
  }

  @override
  Future<bool> disconnect() async {
    calls.add('disconnect');
    return true;
  }

  @override
  Future<CrossfadeState?> getCrossFadeState() async {
    calls.add('getCrossFadeState');
    return CrossfadeState(5000, isEnabled: true);
  }

  @override
  Future<PlayerState?> getPlayerState() async {
    calls.add('getPlayerState');
    return PlayerState(
      null,
      1,
      0,
      PlayerOptions(SpotifyRepeatMode.off, isShuffling: false),
      PlayerRestrictions(
        canSkipNext: true,
        canSkipPrevious: true,
        canSeek: true,
        canToggleShuffle: true,
        canRepeatTrack: true,
        canRepeatContext: true,
      ),
      isPaused: false,
    );
  }

  @override
  Future<void> queue({required String spotifyUri}) async {
    calls.add('queue');
  }

  @override
  Future<void> play({required String spotifyUri, bool asRadio = false}) async {
    calls.add('play');
  }

  @override
  Future<void> pause() async {
    calls.add('pause');
  }

  @override
  Future<void> resume() async {
    calls.add('resume');
  }

  @override
  Future<void> setPodcastPlaybackSpeed({
    required PodcastPlaybackSpeed podcastPlaybackSpeed,
  }) async {
    calls.add('setPodcastPlaybackSpeed');
  }

  @override
  Future<void> skipNext() async {
    calls.add('skipNext');
  }

  @override
  Future<void> skipPrevious() async {
    calls.add('skipPrevious');
  }

  @override
  Future<void> skipToIndex({
    required String spotifyUri,
    required int trackIndex,
  }) async {
    calls.add('skipToIndex');
  }

  @override
  Future<void> seekTo({required int positionedMilliseconds}) async {
    calls.add('seekTo');
  }

  @override
  Future<void> seekToRelativePosition({
    required int relativeMilliseconds,
  }) async {
    calls.add('seekToRelativePosition');
  }

  @override
  Future<void> switchToLocalDevice() async {
    calls.add('switchToLocalDevice');
  }

  @override
  Future<void> toggleShuffle() async {
    calls.add('toggleShuffle');
  }

  @override
  Future<void> toggleRepeat() async {
    calls.add('toggleRepeat');
  }

  @override
  Future<void> addToLibrary({required String spotifyUri}) async {
    calls.add('addToLibrary');
  }

  @override
  Future<void> removeFromLibrary({required String spotifyUri}) async {
    calls.add('removeFromLibrary');
  }

  @override
  Future<Capabilities?> getCapabilities({String spotifyUri = ''}) async {
    calls.add('getCapabilities');
    return Capabilities(canPlayOnDemand: true);
  }

  @override
  Future<LibraryState?> getLibraryState({required String spotifyUri}) async {
    calls.add('getLibraryState');
    return LibraryState('spotify:track:123', isSaved: true, canSave: true);
  }

  @override
  Future<Uint8List?> getImage({
    required ImageUri imageUri,
    ImageDimension dimension = ImageDimension.medium,
  }) async {
    calls.add('getImage');
    return Uint8List.fromList([1, 2, 3]);
  }

  @override
  Future<void> setShuffle({required bool shuffle}) async {
    calls.add('setShuffle');
  }

  @override
  Future<void> setRepeatMode({required SpotifyRepeatMode repeatMode}) async {
    calls.add('setRepeatMode');
  }

  @override
  Future<List<SpotifyDevice>> getAvailableDevices() async {
    calls.add('getAvailableDevices');
    return [
      const SpotifyDevice(
        id: 'dev_1',
        isActive: true,
        isPrivateSession: false,
        isRestricted: false,
        name: 'Speaker',
        type: 'Speaker',
        volumePercent: 50,
        supportsVolume: true,
      ),
    ];
  }

  @override
  Future<void> transferPlayback(String deviceId, {bool play = false}) async {
    calls.add('transferPlayback');
  }

  @override
  Future<double?> getVolume() async {
    calls.add('getVolume');
    return 0.5;
  }

  @override
  Future<void> setVolume(double volume, {String? deviceId}) async {
    calls.add('setVolume');
  }

  @override
  Future<PlaybackQueue> getQueue() async {
    calls.add('getQueue');
    return const PlaybackQueue();
  }

  @override
  Future<List<ContentItem>> getRecommendedContentItems([
    SpotifyContentType contentType = SpotifyContentType.defaultType,
  ]) async {
    calls.add('getRecommendedContentItems');
    return [
      const ContentItem(
        id: 'item_1',
        uri: 'spotify:playlist:1',
        imageUri: ImageUri('spotify:image:1'),
        title: 'Recommended',
        subtitle: 'Subtitle',
        playable: true,
        hasChildren: true,
      ),
    ];
  }

  @override
  Future<List<ContentItem>> getChildrenOfContentItem(
    ContentItem item, {
    int limit = 50,
    int offset = 0,
  }) async {
    calls.add('getChildrenOfContentItem');
    return const [];
  }

  @override
  Future<void> playContentItem(ContentItem item) async {
    calls.add('playContentItem');
  }

  @override
  Future<void> setName(String name) async {
    calls.add('setName');
  }

  @override
  Stream<PlayerContext> subscribePlayerContext() {
    calls.add('subscribePlayerContext');
    return Stream.value(PlayerContext('title', 'subtitle', 'type', 'uri'));
  }

  @override
  Stream<PlayerState> subscribePlayerState() {
    calls.add('subscribePlayerState');
    return const Stream.empty();
  }

  @override
  Stream<ConnectionStatus> subscribeConnectionStatus() {
    calls.add('subscribeConnectionStatus');
    return Stream.value(
      const ConnectionStatus('OK', null, null, connected: true),
    );
  }

  @override
  Stream<Capabilities> subscribeCapabilities() {
    calls.add('subscribeCapabilities');
    return Stream.value(Capabilities(canPlayOnDemand: true));
  }

  @override
  Stream<UserStatus> subscribeUserStatus() {
    calls.add('subscribeUserStatus');
    return Stream.value(UserStatus(0, 'OK', 'User logged in'));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockSpotifySdkPlatform mockPlatform;

  setUp(() {
    mockPlatform = MockSpotifySdkPlatform();
    SpotifySdkPlatform.instance = mockPlatform;
  });

  group('SpotifySdk static methods delegation', () {
    test('connectToSpotifyRemote delegates to platform', () async {
      final result = await SpotifySdk.connectToSpotifyRemote(
        clientId: 'client_123',
        redirectUrl: 'redirect_123',
      );
      expect(result, true);
      expect(mockPlatform.calls, contains('connectToSpotifyRemote'));
    });

    test('configureAuth delegates to platform', () {
      SpotifySdk.configureAuth(tokenStore: InMemorySpotifyTokenStore());
      expect(mockPlatform.calls, contains('configureAuth'));
    });

    test('authorize delegates to platform', () async {
      final token = await SpotifySdk.authorize(
        clientId: 'client_123',
        redirectUrl: 'spotify-sdk://auth',
        scope: 'user-read-email',
      );
      expect(token.accessToken, 'mock_pkce_token');
      expect(token.refreshToken, 'mock_refresh_token');
      expect(mockPlatform.calls, contains('authorize'));
    });

    test('getValidAccessToken delegates to platform', () async {
      final token = await SpotifySdk.getValidAccessToken(forceRefresh: true);
      expect(token, 'mock_valid_token');
      expect(mockPlatform.calls, contains('getValidAccessToken'));
    });

    test('getAccessToken delegates to platform', () async {
      final token = await SpotifySdk.getAccessToken(
        clientId: 'client_123',
        redirectUrl: 'redirect_123',
      );
      expect(token, 'mock_token');
      expect(mockPlatform.calls, contains('getAccessToken'));
    });

    test('getSwapToken delegates to platform', () async {
      final swapToken = await SpotifySdk.getSwapToken(
        clientId: 'client_123',
        redirectUrl: 'redirect_123',
      );
      expect(swapToken, 'mock_swap');
      expect(mockPlatform.calls, contains('getSwapToken'));
    });

    test('isSpotifyInstalled delegates to platform', () async {
      final installed = await SpotifySdk.isSpotifyInstalled();
      expect(installed, true);
      expect(mockPlatform.calls, contains('isSpotifyInstalled'));
    });

    test('disconnect delegates to platform', () async {
      final result = await SpotifySdk.disconnect();
      expect(result, true);
      expect(mockPlatform.calls, contains('disconnect'));
    });

    test('getCrossFadeState delegates to platform', () async {
      final crossfade = await SpotifySdk.getCrossFadeState();
      expect(crossfade?.isEnabled, true);
      expect(mockPlatform.calls, contains('getCrossFadeState'));
    });

    test('getPlayerState delegates to platform', () async {
      final playerState = await SpotifySdk.getPlayerState();
      expect(playerState, isNotNull);
      expect(mockPlatform.calls, contains('getPlayerState'));
    });

    test('queue delegates to platform', () async {
      await SpotifySdk.queue(spotifyUri: 'spotify:track:123');
      expect(mockPlatform.calls, contains('queue'));
    });

    test('play delegates to platform', () async {
      await SpotifySdk.play(spotifyUri: 'spotify:track:123');
      expect(mockPlatform.calls, contains('play'));
    });

    test('pause delegates to platform', () async {
      await SpotifySdk.pause();
      expect(mockPlatform.calls, contains('pause'));
    });

    test('resume delegates to platform', () async {
      await SpotifySdk.resume();
      expect(mockPlatform.calls, contains('resume'));
    });

    test('setPodcastPlaybackSpeed delegates to platform', () async {
      await SpotifySdk.setPodcastPlaybackSpeed(
        podcastPlaybackSpeed: PodcastPlaybackSpeed.playbackSpeed_150,
      );
      expect(mockPlatform.calls, contains('setPodcastPlaybackSpeed'));
    });

    test('skipNext delegates to platform', () async {
      await SpotifySdk.skipNext();
      expect(mockPlatform.calls, contains('skipNext'));
    });

    test('skipPrevious delegates to platform', () async {
      await SpotifySdk.skipPrevious();
      expect(mockPlatform.calls, contains('skipPrevious'));
    });

    test('skipToIndex delegates to platform', () async {
      await SpotifySdk.skipToIndex(
        spotifyUri: 'spotify:album:123',
        trackIndex: 2,
      );
      expect(mockPlatform.calls, contains('skipToIndex'));
    });

    test('seekTo delegates to platform', () async {
      await SpotifySdk.seekTo(positionedMilliseconds: 30000);
      expect(mockPlatform.calls, contains('seekTo'));
    });

    test('seekToRelativePosition delegates to platform', () async {
      await SpotifySdk.seekToRelativePosition(relativeMilliseconds: 10000);
      expect(mockPlatform.calls, contains('seekToRelativePosition'));
    });

    test('switchToLocalDevice delegates to platform', () async {
      await SpotifySdk.switchToLocalDevice();
      expect(mockPlatform.calls, contains('switchToLocalDevice'));
    });

    test('toggleShuffle delegates to platform', () async {
      await SpotifySdk.toggleShuffle();
      expect(mockPlatform.calls, contains('toggleShuffle'));
    });

    test('toggleRepeat delegates to platform', () async {
      await SpotifySdk.toggleRepeat();
      expect(mockPlatform.calls, contains('toggleRepeat'));
    });

    test('addToLibrary delegates to platform', () async {
      await SpotifySdk.addToLibrary(spotifyUri: 'spotify:track:123');
      expect(mockPlatform.calls, contains('addToLibrary'));
    });

    test('removeFromLibrary delegates to platform', () async {
      await SpotifySdk.removeFromLibrary(spotifyUri: 'spotify:track:123');
      expect(mockPlatform.calls, contains('removeFromLibrary'));
    });

    test('getCapabilities delegates to platform', () async {
      final capabilities = await SpotifySdk.getCapabilities();
      expect(capabilities?.canPlayOnDemand, true);
      final legacyCapabilities = await SpotifySdk.getCapabilities(
        // Verify deprecated spotifyUri parameter stays accepted (#328).
        // ignore: deprecated_member_use_from_same_package
        spotifyUri: 'spotify:track:123',
      );
      expect(legacyCapabilities?.canPlayOnDemand, true);
      expect(mockPlatform.calls, contains('getCapabilities'));
    });

    test('clearAuth delegates to platform', () async {
      await SpotifySdk.clearAuth();
      expect(mockPlatform.calls, contains('clearAuth'));
    });

    test('getLibraryState delegates to platform', () async {
      final state = await SpotifySdk.getLibraryState(
        spotifyUri: 'spotify:track:123',
      );
      expect(state?.isSaved, true);
      expect(mockPlatform.calls, contains('getLibraryState'));
    });

    test('getImage delegates to platform', () async {
      final image = await SpotifySdk.getImage(
        imageUri: const ImageUri('spotify:image:123'),
      );
      expect(image, equals(Uint8List.fromList([1, 2, 3])));
      expect(mockPlatform.calls, contains('getImage'));
    });

    test('setShuffle delegates to platform', () async {
      await SpotifySdk.setShuffle(shuffle: true);
      expect(mockPlatform.calls, contains('setShuffle'));
    });

    test('setRepeatMode delegates to platform', () async {
      await SpotifySdk.setRepeatMode(repeatMode: SpotifyRepeatMode.track);
      expect(mockPlatform.calls, contains('setRepeatMode'));
    });

    test('getAvailableDevices delegates to platform', () async {
      final devices = await SpotifySdk.getAvailableDevices();
      expect(devices, hasLength(1));
      expect(devices.single.id, equals('dev_1'));
      expect(mockPlatform.calls, contains('getAvailableDevices'));
    });

    test('transferPlayback delegates to platform', () async {
      await SpotifySdk.transferPlayback('dev_1', play: true);
      expect(mockPlatform.calls, contains('transferPlayback'));
    });

    test('getVolume and setVolume delegate to platform', () async {
      expect(await SpotifySdk.getVolume(), equals(0.5));
      await SpotifySdk.setVolume(0.8, deviceId: 'dev_1');
      expect(mockPlatform.calls, containsAll(['getVolume', 'setVolume']));
    });

    test('getQueue delegates to platform', () async {
      final queue = await SpotifySdk.getQueue();
      expect(queue.queue, isEmpty);
      expect(mockPlatform.calls, contains('getQueue'));
    });

    test('ContentApi methods delegate to platform', () async {
      final items = await SpotifySdk.getRecommendedContentItems(
        SpotifyContentType.fitness,
      );
      expect(items, hasLength(1));
      await SpotifySdk.getChildrenOfContentItem(items.single);
      await SpotifySdk.playContentItem(items.single);
      expect(
        mockPlatform.calls,
        containsAll([
          'getRecommendedContentItems',
          'getChildrenOfContentItem',
          'playContentItem',
        ]),
      );
    });

    test('setName delegates to platform', () async {
      await SpotifySdk.setName('My Player');
      expect(mockPlatform.calls, contains('setName'));
    });

    test('subscribePlayerContext delegates to platform', () async {
      final stream = SpotifySdk.subscribePlayerContext();
      final context = await stream.first;
      expect(context.title, 'title');
      expect(mockPlatform.calls, contains('subscribePlayerContext'));
    });

    test('subscribePlayerState delegates to platform', () async {
      SpotifySdk.subscribePlayerState();
      expect(mockPlatform.calls, contains('subscribePlayerState'));
    });

    test('subscribeConnectionStatus delegates to platform', () async {
      final stream = SpotifySdk.subscribeConnectionStatus();
      final status = await stream.first;
      expect(status.connected, true);
      expect(mockPlatform.calls, contains('subscribeConnectionStatus'));
    });

    test('subscribeCapabilities delegates to platform', () async {
      final stream = SpotifySdk.subscribeCapabilities();
      final capabilities = await stream.first;
      expect(capabilities.canPlayOnDemand, true);
      expect(mockPlatform.calls, contains('subscribeCapabilities'));
    });

    test('subscribeUserStatus delegates to platform', () async {
      final stream = SpotifySdk.subscribeUserStatus();
      final userStatus = await stream.first;
      expect(userStatus.code, 0);
      expect(mockPlatform.calls, contains('subscribeUserStatus'));
    });
  });

  group('ReconnectPolicy forwarding in public API', () {
    test(
      'connectToSpotifyRemote and configureReconnectPolicy forward policy',
      () async {
        const policy = ReconnectPolicy(
          maxRetries: 3,
          initialDelay: Duration(seconds: 2),
          reconnectOnAppResume: false,
        );
        await SpotifySdk.connectToSpotifyRemote(
          clientId: 'cid',
          redirectUrl: 'app://cb',
          reconnectPolicy: policy,
        );
        expect(mockPlatform.lastReconnectPolicy, equals(policy));

        SpotifySdk.configureReconnectPolicy(ReconnectPolicy.disabled);
        expect(
          mockPlatform.lastReconnectPolicy,
          equals(ReconnectPolicy.disabled),
        );
      },
    );
  });

  group('SpotifyException domain hierarchy in public API', () {
    test('all domain exception types are exported and instantiable', () {
      expect(
        const SpotifyAuthenticationException('auth failed'),
        isA<SpotifyException>(),
      );
      expect(
        const SpotifyUserCancelledException('cancelled'),
        isA<SpotifyException>(),
      );
      expect(
        const SpotifyNotInstalledException('not installed'),
        isA<SpotifyException>(),
      );
      expect(
        const SpotifyPremiumRequiredException('premium required'),
        isA<SpotifyException>(),
      );
      expect(
        const SpotifyRateLimitException(
          'rate limited',
          retryAfter: Duration(seconds: 5),
        ),
        isA<SpotifyException>(),
      );
      expect(
        const SpotifyQuotaExceededException(
          'quota exceeded',
          retryAfter: Duration(seconds: 60),
        ),
        isA<SpotifyException>(),
      );
      expect(
        const SpotifyConnectionException('disconnected'),
        isA<SpotifyException>(),
      );
      expect(
        const SpotifyPlaybackException('playback error'),
        isA<SpotifyException>(),
      );
      expect(
        const SpotifyLibraryException('library error'),
        isA<SpotifyException>(),
      );
      expect(
        const SpotifyImageException('image error'),
        isA<SpotifyException>(),
      );
      expect(
        const SpotifyUnimplementedException('unimplemented'),
        isA<SpotifyException>(),
      );
      expect(
        const SpotifyGeneralException('general error'),
        isA<SpotifyException>(),
      );
    });
  });
}
