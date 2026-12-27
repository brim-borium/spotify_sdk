import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:spotify_sdk_platform_interface/logging/logger.dart';
import 'package:spotify_sdk_platform_interface/spotify_sdk_platform_interface.dart';
import 'package:spotify_sdk_platform_interface/src/generated/spotify_sdk_api.g.dart';

class _FakeSpotifyAuthClient extends SpotifyAuthClient {
  new({super.tokenStore, super.random});

  String? lastExchangeClientId;
  String? lastExchangeRedirectUrl;
  String? lastExchangeCode;
  String? lastExchangeVerifier;
  String? lastRefreshClientId;
  String? lastRefreshToken;

  SpotifyToken tokenToReturn = const SpotifyToken(
    clientId: 'cid',
    accessToken: 'mock_pkce_access_token',
    refreshToken: 'mock_pkce_refresh_token',
    expiry: 4102444800,
    scope: 'user-read-email',
  );
  SpotifyToken? refreshedTokenToReturn;

  @override
  Future<SpotifyToken> exchangeAuthCode({
    required String clientId,
    required String redirectUrl,
    required String authCode,
    required String codeVerifier,
  }) async {
    lastExchangeClientId = clientId;
    lastExchangeRedirectUrl = redirectUrl;
    lastExchangeCode = authCode;
    lastExchangeVerifier = codeVerifier;
    return tokenToReturn.copyWith(clientId: clientId);
  }

  @override
  Future<SpotifyToken> refreshAccessToken({
    required String clientId,
    required String refreshToken,
  }) async {
    lastRefreshClientId = clientId;
    lastRefreshToken = refreshToken;
    return refreshedTokenToReturn ??
        SpotifyToken(
          clientId: clientId,
          accessToken: 'refreshed_access_token',
          refreshToken: 'rotated_refresh_token',
          expiry: 4102444800,
        );
  }
}

class _RecordingLogger extends Logger {
  final List<String> errors = [];

  @override
  void e(String message) {
    errors.add(message);
  }
}

class _FakeSpotifyHostApi extends SpotifyHostApi {
  ConnectRequestDto? lastConnectRequest;
  PkceAuthRequestDto? lastPkceAuthRequest;
  SwapTokenRequestDto? lastSwapTokenRequest;
  String? lastUri;
  bool? lastAsRadio;
  int? lastTrackIndex;
  int? lastPositionMs;
  int? lastRelativeMs;
  bool? lastShuffle;
  RepeatModeDto? lastRepeatMode;
  PodcastPlaybackSpeedDto? lastPodcastSpeed;
  ImageDimensionDto? lastImageDimension;
  ContentTypeDto? lastContentType;
  ContentItemDto? lastContentItem;
  int? lastContentLimit;
  int? lastContentOffset;
  final List<String> calledMethods = [];

  bool connectResult = true;
  PkceAuthResultDto Function(PkceAuthRequestDto request)? pkceResultBuilder;
  String swapTokenResult = 'mock_swap_code';
  bool installedResult = true;
  bool disconnectResult = true;
  CrossfadeStateDto? crossfadeStateResult;
  PlayerStateDto? playerStateResult;
  CapabilitiesDto? capabilitiesResult;
  LibraryStateDto? libraryStateResult;
  Uint8List? imageResult;
  List<ContentItemDto> contentItemsResult = <ContentItemDto>[];
  Exception? errorToThrow;

  int playerStateListenCount = 0;
  int playerStateCancelCount = 0;
  StreamController<PlayerContextDto>? playerContextController;
  StreamController<PlayerStateDto>? playerStateController;
  StreamController<ConnectionStatusDto>? connectionStatusController;
  StreamController<CapabilitiesDto>? capabilitiesController;
  StreamController<UserStatusDto>? userStatusController;

  void _checkError() {
    if (errorToThrow != null) {
      throw errorToThrow!;
    }
  }

  @override
  Future<bool> connectToSpotifyRemote(ConnectRequestDto request) async {
    calledMethods.add('connectToSpotifyRemote');
    lastConnectRequest = request;
    _checkError();
    return connectResult;
  }

  @override
  Future<PkceAuthResultDto> authorizePkce(PkceAuthRequestDto request) async {
    calledMethods.add('authorizePkce');
    lastPkceAuthRequest = request;
    _checkError();
    if (pkceResultBuilder != null) {
      return pkceResultBuilder!(request);
    }
    return PkceAuthResultDto(code: 'mock_pkce_code', state: request.state);
  }

  @override
  Future<String> getSwapToken(SwapTokenRequestDto request) async {
    calledMethods.add('getSwapToken');
    lastSwapTokenRequest = request;
    _checkError();
    return swapTokenResult;
  }

  @override
  Future<bool> isSpotifyInstalled() async {
    calledMethods.add('isSpotifyInstalled');
    _checkError();
    return installedResult;
  }

  @override
  Future<bool> disconnect() async {
    calledMethods.add('disconnect');
    _checkError();
    return disconnectResult;
  }

  @override
  Future<CrossfadeStateDto?> getCrossFadeState() async {
    calledMethods.add('getCrossFadeState');
    _checkError();
    return crossfadeStateResult;
  }

  @override
  Future<PlayerStateDto?> getPlayerState() async {
    calledMethods.add('getPlayerState');
    _checkError();
    return playerStateResult;
  }

  @override
  Future<void> queue(String spotifyUri) async {
    calledMethods.add('queue');
    lastUri = spotifyUri;
    _checkError();
  }

  @override
  Future<void> play(String spotifyUri, bool asRadio) async {
    calledMethods.add('play');
    lastUri = spotifyUri;
    lastAsRadio = asRadio;
    _checkError();
  }

  @override
  Future<void> pause() async {
    calledMethods.add('pause');
    _checkError();
  }

  @override
  Future<void> resume() async {
    calledMethods.add('resume');
    _checkError();
  }

  @override
  Future<void> setPodcastPlaybackSpeed(PodcastPlaybackSpeedDto speed) async {
    calledMethods.add('setPodcastPlaybackSpeed');
    lastPodcastSpeed = speed;
    _checkError();
  }

  @override
  Future<void> skipNext() async {
    calledMethods.add('skipNext');
    _checkError();
  }

  @override
  Future<void> skipPrevious() async {
    calledMethods.add('skipPrevious');
    _checkError();
  }

  @override
  Future<void> skipToIndex(String spotifyUri, int trackIndex) async {
    calledMethods.add('skipToIndex');
    lastUri = spotifyUri;
    lastTrackIndex = trackIndex;
    _checkError();
  }

  @override
  Future<void> seekTo(int positionedMilliseconds) async {
    calledMethods.add('seekTo');
    lastPositionMs = positionedMilliseconds;
    _checkError();
  }

  @override
  Future<void> seekToRelativePosition(int relativeMilliseconds) async {
    calledMethods.add('seekToRelativePosition');
    lastRelativeMs = relativeMilliseconds;
    _checkError();
  }

  @override
  Future<void> switchToLocalDevice() async {
    calledMethods.add('switchToLocalDevice');
    _checkError();
  }

  @override
  Future<void> toggleShuffle() async {
    calledMethods.add('toggleShuffle');
    _checkError();
  }

  @override
  Future<void> toggleRepeat() async {
    calledMethods.add('toggleRepeat');
    _checkError();
  }

  @override
  Future<void> setShuffle(bool shuffle) async {
    calledMethods.add('setShuffle');
    lastShuffle = shuffle;
    _checkError();
  }

  @override
  Future<void> setRepeatMode(RepeatModeDto repeatMode) async {
    calledMethods.add('setRepeatMode');
    lastRepeatMode = repeatMode;
    _checkError();
  }

  @override
  Future<void> addToLibrary(String spotifyUri) async {
    calledMethods.add('addToLibrary');
    lastUri = spotifyUri;
    _checkError();
  }

  @override
  Future<void> removeFromLibrary(String spotifyUri) async {
    calledMethods.add('removeFromLibrary');
    lastUri = spotifyUri;
    _checkError();
  }

  @override
  Future<CapabilitiesDto?> getCapabilities() async {
    calledMethods.add('getCapabilities');
    _checkError();
    return capabilitiesResult;
  }

  @override
  Future<LibraryStateDto?> getLibraryState(String spotifyUri) async {
    calledMethods.add('getLibraryState');
    lastUri = spotifyUri;
    _checkError();
    return libraryStateResult;
  }

  @override
  Future<Uint8List?> getImage(
    String imageUri,
    ImageDimensionDto dimension,
  ) async {
    calledMethods.add('getImage');
    lastUri = imageUri;
    lastImageDimension = dimension;
    _checkError();
    return imageResult;
  }

  @override
  Future<List<ContentItemDto>> getRecommendedContentItems(
    ContentTypeDto contentType,
  ) async {
    calledMethods.add('getRecommendedContentItems');
    lastContentType = contentType;
    _checkError();
    return contentItemsResult;
  }

  @override
  Future<List<ContentItemDto>> getChildrenOfContentItem(
    ContentItemDto item,
    int limit,
    int offset,
  ) async {
    calledMethods.add('getChildrenOfContentItem');
    lastContentItem = item;
    lastContentLimit = limit;
    lastContentOffset = offset;
    _checkError();
    return contentItemsResult;
  }

  @override
  Future<void> playContentItem(ContentItemDto item) async {
    calledMethods.add('playContentItem');
    lastContentItem = item;
    _checkError();
  }

  @override
  Stream<PlayerContextDto> subscribePlayerContext() {
    playerContextController = StreamController<PlayerContextDto>();
    return playerContextController!.stream;
  }

  @override
  Stream<PlayerStateDto> subscribePlayerState() {
    playerStateListenCount++;
    playerStateController = StreamController<PlayerStateDto>(
      onCancel: () {
        playerStateCancelCount++;
      },
    );
    return playerStateController!.stream;
  }

  @override
  Stream<ConnectionStatusDto> subscribeConnectionStatus() {
    connectionStatusController = StreamController<ConnectionStatusDto>();
    return connectionStatusController!.stream;
  }

  @override
  Stream<CapabilitiesDto> subscribeCapabilities() {
    capabilitiesController = StreamController<CapabilitiesDto>();
    return capabilitiesController!.stream;
  }

  @override
  Stream<UserStatusDto> subscribeUserStatus() {
    userStatusController = StreamController<UserStatusDto>();
    return userStatusController!.stream;
  }
}

PlayerStateDto _samplePlayerStateDto({
  RepeatModeDto repeatMode = RepeatModeDto.context,
  bool includeTrack = true,
}) {
  return PlayerStateDto(
    isPaused: false,
    playbackSpeed: 1.5,
    playbackPosition: 12000,
    playbackOptions: PlayerOptionsDto(
      isShuffling: true,
      repeatMode: repeatMode,
    ),
    playbackRestrictions: PlayerRestrictionsDto(
      canSkipNext: true,
      canSkipPrevious: false,
      canRepeatTrack: true,
      canRepeatContext: true,
      canToggleShuffle: true,
      canSeek: false,
    ),
    track: includeTrack
        ? TrackDto(
            album: AlbumDto(name: 'Test Album', uri: 'spotify:album:1'),
            artist: ArtistDto(name: 'Main Artist', uri: 'spotify:artist:1'),
            artists: [
              ArtistDto(name: 'Main Artist', uri: 'spotify:artist:1'),
              ArtistDto(name: 'Featured Artist', uri: 'spotify:artist:2'),
            ],
            duration: 240000,
            imageUri: 'spotify:image:abc',
            isEpisode: false,
            isPodcast: false,
            name: 'Test Track',
            uri: 'spotify:track:1',
            linkedFromUri: 'spotify:track:linked',
          )
        : null,
  );
}

void main() {
  group('PigeonSpotifySdk', () {
    late _FakeSpotifyHostApi fakeApi;
    late InMemorySpotifyTokenStore tokenStore;
    late _FakeSpotifyAuthClient fakeAuthClient;
    late _RecordingLogger logger;
    late PigeonSpotifySdk sdk;

    setUp(() {
      fakeApi = _FakeSpotifyHostApi();
      tokenStore = InMemorySpotifyTokenStore();
      fakeAuthClient = _FakeSpotifyAuthClient(
        tokenStore: tokenStore,
        random: math.Random(42),
      );
      logger = _RecordingLogger();
      sdk = PigeonSpotifySdk(
        api: fakeApi,
        authClient: fakeAuthClient,
        logger: logger,
        random: math.Random(42),
      );
    });

    test('connectToSpotifyRemote forwards typed ConnectRequestDto', () async {
      final result = await sdk.connectToSpotifyRemote(
        clientId: 'cid',
        redirectUrl: 'app://cb',
        spotifyUri: 'spotify:track:1',
        asRadio: true,
        scope: 'streaming',
        playerName: 'My Player',
        accessToken: 'tok',
      );

      expect(result, isTrue);
      expect(fakeApi.lastConnectRequest?.clientId, equals('cid'));
      expect(fakeApi.lastConnectRequest?.redirectUrl, equals('app://cb'));
      expect(fakeApi.lastConnectRequest?.spotifyUri, equals('spotify:track:1'));
      expect(fakeApi.lastConnectRequest?.asRadio, isTrue);
      expect(fakeApi.lastConnectRequest?.scope, equals('streaming'));
      expect(fakeApi.lastConnectRequest?.playerName, equals('My Player'));
      expect(fakeApi.lastConnectRequest?.accessToken, equals('tok'));
    });

    test('authorize (Android code+state), getAccessToken, getValidAccessToken, '
        'getSwapToken, isSpotifyInstalled, disconnect', () async {
      final token = await sdk.authorize(
        clientId: 'cid',
        redirectUrl: 'spotify-sdk://auth',
        scope: 'user-read-email, playlist-read-private',
        showDialog: true,
      );
      expect(token.accessToken, equals('mock_pkce_access_token'));
      expect(token.refreshToken, equals('mock_pkce_refresh_token'));
      expect(tokenStore.load(), equals(token));

      final req = fakeApi.lastPkceAuthRequest!;
      expect(req.clientId, equals('cid'));
      expect(req.redirectUrl, equals('spotify-sdk://auth'));
      expect(req.scope, equals('user-read-email playlist-read-private'));
      expect(req.showDialog, isTrue);
      expect(
        req.codeChallenge,
        equals(SpotifyPkce.createCodeChallenge(req.codeVerifier)),
      );
      final authUri = Uri.parse(req.authorizationUrl);
      expect(authUri.queryParameters['code_challenge'], req.codeChallenge);
      expect(authUri.queryParameters['code_challenge_method'], equals('S256'));
      expect(authUri.queryParameters['state'], equals(req.state));
      expect(authUri.queryParameters['show_dialog'], equals('true'));
      expect(fakeAuthClient.lastExchangeCode, equals('mock_pkce_code'));
      expect(fakeAuthClient.lastExchangeVerifier, equals(req.codeVerifier));

      // getAccessToken delegates through serverless PKCE.
      final accessToken = await sdk.getAccessToken(
        clientId: 'cid',
        redirectUrl: 'spotify-sdk://auth',
        spotifyUri: 'spotify:track:1',
        asRadio: true,
        scope: 'user-read-email',
      );
      expect(accessToken, equals('mock_pkce_access_token'));

      // getValidAccessToken returns cached token & supports forced refresh.
      expect(await sdk.getValidAccessToken(), equals('mock_pkce_access_token'));
      expect(
        await sdk.getValidAccessToken(forceRefresh: true),
        equals('refreshed_access_token'),
      );
      expect(
        fakeAuthClient.lastRefreshToken,
        equals('mock_pkce_refresh_token'),
      );

      final swap = await sdk.getSwapToken(
        clientId: 'cid',
        redirectUrl: 'app://cb',
        scope: 'streaming',
        tokenSwapUrl: 'https://swap.example.com',
      );
      expect(swap, equals('mock_swap_code'));
      expect(
        fakeApi.lastSwapTokenRequest?.tokenSwapUrl,
        equals('https://swap.example.com'),
      );

      expect(await sdk.isSpotifyInstalled(), isTrue);
      expect(await sdk.disconnect(), isTrue);
    });

    test('authorize handles iOS callbackUrl, access_denied, state mismatch, '
        'missing code, and configureAuth', () async {
      // iOS ASWebAuthenticationSession callbackUrl success
      fakeApi.pkceResultBuilder = (req) => PkceAuthResultDto(
        callbackUrl: 'spotify-sdk://auth?code=ios_pkce_code&state=${req.state}',
      );
      final iosToken = await sdk.authorize(
        clientId: 'cid_ios',
        redirectUrl: 'spotify-sdk://auth',
        prefersEphemeralSession: true,
      );
      expect(iosToken.accessToken, equals('mock_pkce_access_token'));
      expect(fakeApi.lastPkceAuthRequest?.prefersEphemeralSession, isTrue);
      expect(fakeAuthClient.lastExchangeCode, equals('ios_pkce_code'));
      // Omitting scope defaults to PigeonSpotifySdk.defaultScopes.
      expect(
        fakeApi.lastPkceAuthRequest!.scope,
        equals(PigeonSpotifySdk.defaultScopes),
      );
      expect(
        Uri.parse(fakeApi.lastPkceAuthRequest!.authorizationUrl)
            .queryParameters['scope'],
        equals(PigeonSpotifySdk.defaultScopes),
      );

      // Passing explicit empty scope omits the scope query param.
      await sdk.authorize(
        clientId: 'cid_ios',
        redirectUrl: 'spotify-sdk://auth',
        scope: '',
      );
      expect(
        Uri.parse(fakeApi.lastPkceAuthRequest!.authorizationUrl).queryParameters
            .containsKey('scope'),
        isFalse,
      );

      // iOS callbackUrl user cancellation -> SpotifyUserCancelledException
      fakeApi.pkceResultBuilder = (req) => PkceAuthResultDto(
        callbackUrl:
            'spotify-sdk://auth?error=access_denied&state=${req.state}',
      );
      await expectLater(
        () => sdk.authorize(
          clientId: 'cid_ios',
          redirectUrl: 'spotify-sdk://auth',
        ),
        throwsA(isA<SpotifyUserCancelledException>()),
      );

      // iOS callbackUrl state mismatch -> SpotifyAuthenticationException
      fakeApi.pkceResultBuilder = (_) => PkceAuthResultDto(
        callbackUrl: 'spotify-sdk://auth?code=ios_code&state=tampered',
      );
      await expectLater(
        () => sdk.authorize(
          clientId: 'cid_ios',
          redirectUrl: 'spotify-sdk://auth',
        ),
        throwsA(
          isA<SpotifyAuthenticationException>().having(
            (e) => e.code,
            'code',
            'invalid_state',
          ),
        ),
      );

      // Android state mismatch -> SpotifyAuthenticationException
      fakeApi.pkceResultBuilder = (_) =>
          PkceAuthResultDto(code: 'android_code', state: 'wrong_state');
      await expectLater(
        () => sdk.authorize(clientId: 'cid', redirectUrl: 'spotify-sdk://auth'),
        throwsA(
          isA<SpotifyAuthenticationException>().having(
            (e) => e.code,
            'code',
            'invalid_state',
          ),
        ),
      );

      // Android null state (legacy Spotify APK) still succeeds
      fakeApi.pkceResultBuilder = (_) =>
          PkceAuthResultDto(code: 'legacy_android_code');
      final legacyToken = await sdk.authorize(
        clientId: 'cid',
        redirectUrl: 'spotify-sdk://auth',
      );
      expect(legacyToken.accessToken, equals('mock_pkce_access_token'));
      expect(fakeAuthClient.lastExchangeCode, equals('legacy_android_code'));

      // Malformed iOS callbackUrl throws SpotifyAuthenticationException
      fakeApi.pkceResultBuilder = (_) =>
          PkceAuthResultDto(callbackUrl: 'http://[::1');
      await expectLater(
        () => sdk.authorize(clientId: 'cid', redirectUrl: 'spotify-sdk://auth'),
        throwsA(
          isA<SpotifyAuthenticationException>().having(
            (e) => e.code,
            'code',
            'authenticationError',
          ),
        ),
      );

      // Missing both code and callbackUrl -> missing_code
      fakeApi.pkceResultBuilder = (_) => PkceAuthResultDto();
      await expectLater(
        () => sdk.authorize(clientId: 'cid', redirectUrl: 'spotify-sdk://auth'),
        throwsA(
          isA<SpotifyAuthenticationException>().having(
            (e) => e.code,
            'code',
            'missing_code',
          ),
        ),
      );

      // configureAuth(authClient: ...) delegates full PKCE flow to real client
      // (using its configured random, httpClient, and tokenStore).
      final customHttpStore = InMemorySpotifyTokenStore();
      String? exchangedVerifier;
      final realCustomClient = SpotifyAuthClient(
        tokenStore: customHttpStore,
        random: math.Random(99),
        httpClient: MockClient((request) async {
          exchangedVerifier = request.bodyFields['code_verifier'];
          return http.Response(
            jsonEncode({
              'access_token': 'real_client_acc',
              'refresh_token': 'real_client_ref',
              'expires_in': 3600,
            }),
            200,
          );
        }),
      );
      addTearDown(realCustomClient.close);
      sdk.configureAuth(authClient: realCustomClient);
      fakeApi.pkceResultBuilder = (req) => PkceAuthResultDto(
        callbackUrl: 'spotify-sdk://auth?code=unified_code&state=${req.state}',
      );
      final unifiedToken = await sdk.authorize(
        clientId: 'cid_unified',
        redirectUrl: 'spotify-sdk://auth',
      );
      expect(unifiedToken.accessToken, equals('real_client_acc'));
      expect(customHttpStore.load()?.accessToken, equals('real_client_acc'));
      expect(
        exchangedVerifier,
        equals(fakeApi.lastPkceAuthRequest!.codeVerifier),
      );
      // Matches expected deterministic verifier from math.Random(99)
      expect(
        fakeApi.lastPkceAuthRequest!.codeVerifier,
        equals(SpotifyPkce.createCodeVerifier(random: math.Random(99))),
      );

      // Rejects localhost redirect URI and blank client ID
      await expectLater(
        () => sdk.authorize(
          clientId: 'cid',
          redirectUrl: 'http://localhost:8080/callback',
        ),
        throwsA(isA<SpotifyAuthenticationException>()),
      );
      await expectLater(
        () => sdk.authorize(clientId: '   ', redirectUrl: 'spotify-sdk://auth'),
        throwsA(isA<SpotifyAuthenticationException>()),
      );

      // configureAuth switches underlying token store cleanly
      final customStore = InMemorySpotifyTokenStore()
        ..save(
          const SpotifyToken(
            clientId: 'cid_custom',
            accessToken: 'custom_stored_token',
            refreshToken: 'custom_refresh',
            expiry: 4102444800,
          ),
        );
      sdk.configureAuth(tokenStore: customStore);
      expect(await sdk.getValidAccessToken(), equals('custom_stored_token'));

      // clearAuth clears cached and persisted PKCE tokens.
      await sdk.clearAuth();
      expect(customStore.load(), isNull);
      await expectLater(
        () => sdk.getValidAccessToken(),
        throwsA(isA<SpotifyAuthenticationException>()),
      );
    });

    test('getCrossFadeState and getPlayerState map DTOs and nulls', () async {
      expect(await sdk.getCrossFadeState(), isNull);
      expect(await sdk.getPlayerState(), isNull);

      fakeApi.crossfadeStateResult = CrossfadeStateDto(
        isEnabled: true,
        duration: 5000,
      );
      final crossfade = await sdk.getCrossFadeState();
      expect(crossfade?.isEnabled, isTrue);
      expect(crossfade?.duration, equals(5000));

      fakeApi.playerStateResult = _samplePlayerStateDto();
      final state = await sdk.getPlayerState();
      expect(state, isNotNull);
      expect(state!.isPaused, isFalse);
      expect(state.playbackSpeed, equals(1.5));
      expect(state.playbackPosition, equals(12000));
      expect(state.playbackOptions.isShuffling, isTrue);
      expect(
        state.playbackOptions.repeatMode,
        equals(SpotifyRepeatMode.context),
      );
      expect(state.playbackRestrictions.canSkipNext, isTrue);
      expect(state.playbackRestrictions.canSkipPrevious, isFalse);
      expect(state.track?.name, equals('Test Track'));
      expect(state.track?.album.name, equals('Test Album'));
      expect(state.track?.artists, hasLength(2));
      expect(state.track?.imageUri.raw, equals('spotify:image:abc'));
      expect(state.track?.linkedFromUri, equals('spotify:track:linked'));

      fakeApi.playerStateResult = _samplePlayerStateDto(
        repeatMode: RepeatModeDto.track,
        includeTrack: false,
      );
      final noTrackState = await sdk.getPlayerState();
      expect(noTrackState?.track, isNull);
      expect(
        noTrackState?.playbackOptions.repeatMode,
        equals(SpotifyRepeatMode.track),
      );
    });

    test('playback control methods forward arguments accurately', () async {
      await sdk.queue(spotifyUri: 'spotify:track:q');
      expect(fakeApi.lastUri, equals('spotify:track:q'));

      await sdk.play(spotifyUri: 'spotify:track:p', asRadio: true);
      expect(fakeApi.lastUri, equals('spotify:track:p'));
      expect(fakeApi.lastAsRadio, isTrue);

      await sdk.pause();
      await sdk.resume();
      await sdk.skipNext();
      await sdk.skipPrevious();
      await sdk.skipToIndex(spotifyUri: 'spotify:playlist:1', trackIndex: 3);
      expect(fakeApi.lastTrackIndex, equals(3));

      await sdk.seekTo(positionedMilliseconds: 42000);
      expect(fakeApi.lastPositionMs, equals(42000));

      await sdk.seekToRelativePosition(relativeMilliseconds: -5000);
      expect(fakeApi.lastRelativeMs, equals(-5000));

      await sdk.switchToLocalDevice();
      await sdk.toggleShuffle();
      await sdk.toggleRepeat();

      await sdk.setShuffle(shuffle: true);
      expect(fakeApi.lastShuffle, isTrue);

      for (final entry in <SpotifyRepeatMode, RepeatModeDto>{
        SpotifyRepeatMode.off: RepeatModeDto.off,
        SpotifyRepeatMode.track: RepeatModeDto.track,
        SpotifyRepeatMode.context: RepeatModeDto.context,
      }.entries) {
        await sdk.setRepeatMode(repeatMode: entry.key);
        expect(fakeApi.lastRepeatMode, equals(entry.value));
      }

      for (final entry in <PodcastPlaybackSpeed, PodcastPlaybackSpeedDto>{
        PodcastPlaybackSpeed.playbackSpeed_50: PodcastPlaybackSpeedDto.speed50,
        PodcastPlaybackSpeed.playbackSpeed_80: PodcastPlaybackSpeedDto.speed80,
        PodcastPlaybackSpeed.playbackSpeed_100:
            PodcastPlaybackSpeedDto.speed100,
        PodcastPlaybackSpeed.playbackSpeed_120:
            PodcastPlaybackSpeedDto.speed120,
        PodcastPlaybackSpeed.playbackSpeed_150:
            PodcastPlaybackSpeedDto.speed150,
        PodcastPlaybackSpeed.playbackSpeed_200:
            PodcastPlaybackSpeedDto.speed200,
        PodcastPlaybackSpeed.playbackSpeed_300:
            PodcastPlaybackSpeedDto.speed300,
      }.entries) {
        await sdk.setPodcastPlaybackSpeed(podcastPlaybackSpeed: entry.key);
        expect(fakeApi.lastPodcastSpeed, equals(entry.value));
      }
    });

    test('library and image methods map DTOs and dimensions', () async {
      await sdk.addToLibrary(spotifyUri: 'spotify:track:lib');
      await sdk.removeFromLibrary(spotifyUri: 'spotify:track:lib');

      fakeApi.capabilitiesResult = CapabilitiesDto(canPlayOnDemand: true);
      final caps = await sdk.getCapabilities();
      expect(caps?.canPlayOnDemand, isTrue);
      // Verify legacy spotifyUri parameter remains accepted (#328).
      final legacyCaps = await sdk.getCapabilities(spotifyUri: 'unused');
      expect(legacyCaps?.canPlayOnDemand, isTrue);

      fakeApi.libraryStateResult = LibraryStateDto(
        uri: 'spotify:track:lib',
        isSaved: true,
        canSave: true,
      );
      final libState = await sdk.getLibraryState(
        spotifyUri: 'spotify:track:lib',
      );
      expect(libState?.uri, equals('spotify:track:lib'));
      expect(libState?.isSaved, isTrue);
      expect(libState?.canSave, isTrue);

      final bytes = Uint8List.fromList([1, 2, 3, 4]);
      fakeApi.imageResult = bytes;
      for (final entry in <ImageDimension, ImageDimensionDto>{
        ImageDimension.large: ImageDimensionDto.large,
        ImageDimension.medium: ImageDimensionDto.medium,
        ImageDimension.small: ImageDimensionDto.small,
        ImageDimension.xSmall: ImageDimensionDto.xSmall,
        ImageDimension.thumbnail: ImageDimensionDto.thumbnail,
      }.entries) {
        final image = await sdk.getImage(
          imageUri: const ImageUri('spotify:image:1'),
          dimension: entry.key,
        );
        expect(image, equals(bytes));
        expect(fakeApi.lastImageDimension, equals(entry.value));
      }
    });

    test(
      'maps PlatformException and channel-error to SpotifyException',
      () async {
        fakeApi.errorToThrow = PlatformException(
          code: 'playError',
          message: 'Playback failed',
        );
        await expectLater(sdk.pause, throwsA(isA<SpotifyPlaybackException>()));
        expect(logger.errors, hasLength(1));

        fakeApi.errorToThrow = PlatformException(
          code: 'channel-error',
          message: 'Unable to establish connection on channel',
        );
        await expectLater(
          sdk.switchToLocalDevice,
          throwsA(isA<SpotifyUnimplementedException>()),
        );
        expect(logger.errors, hasLength(2));
      },
    );

    test('event streams decode all 5 DTO types and share ref-counted broadcast '
        'subscriptions', () async {
      // Two listeners on subscribePlayerState share one native subscription.
      final receivedA = <PlayerState>[];
      final receivedB = <PlayerState>[];
      final subA = sdk.subscribePlayerState().listen(receivedA.add);
      final subB = sdk.subscribePlayerState().listen(receivedB.add);

      expect(fakeApi.playerStateListenCount, equals(1));
      expect(fakeApi.playerStateCancelCount, equals(0));

      fakeApi.playerStateController!.add(_samplePlayerStateDto());
      await Future<void>.delayed(Duration.zero);
      expect(receivedA, hasLength(1));
      expect(receivedB, hasLength(1));
      expect(receivedA.single.track?.name, equals('Test Track'));

      // Cancelling first listener keeps native subscription active.
      await subA.cancel();
      expect(fakeApi.playerStateCancelCount, equals(0));

      // Cancelling last listener cancels native subscription.
      await subB.cancel();
      expect(fakeApi.playerStateCancelCount, equals(1));

      // Re-subscribing opens a fresh native subscription.
      final subC = sdk.subscribePlayerState().listen((_) {});
      expect(fakeApi.playerStateListenCount, equals(2));
      await subC.cancel();

      // Remaining 4 event streams decode cleanly.
      final contextFuture = sdk.subscribePlayerContext().first;
      fakeApi.playerContextController!.add(
        PlayerContextDto(
          title: 'Discover Weekly',
          subtitle: 'Playlist',
          type: 'playlist',
          uri: 'spotify:playlist:123',
        ),
      );
      final ctx = await contextFuture;
      expect(ctx.title, equals('Discover Weekly'));
      expect(ctx.type, equals('playlist'));

      final connFuture = sdk.subscribeConnectionStatus().first;
      fakeApi.connectionStatusController!.add(
        ConnectionStatusDto(connected: true, message: 'Connected'),
      );
      final conn = await connFuture;
      expect(conn.connected, isTrue);
      expect(conn.hasError(), isFalse);

      final capFuture = sdk.subscribeCapabilities().first;
      fakeApi.capabilitiesController!.add(
        CapabilitiesDto(canPlayOnDemand: true),
      );
      expect((await capFuture).canPlayOnDemand, isTrue);

      final userFuture = sdk.subscribeUserStatus().first;
      fakeApi.userStatusController!.add(
        UserStatusDto(code: 0, shortMessage: 'OK', longMessage: 'Logged in'),
      );
      final user = await userFuture;
      expect(user.isLoggedIn(), isTrue);
      expect(user.shortMessage, equals('OK'));
    });

    test(
      'event streams map native PlatformException to SpotifyException',
      () async {
        final errors = <Object>[];
        final sub = sdk.subscribeConnectionStatus().listen(
          (_) {},
          onError: errors.add,
        );

        fakeApi.connectionStatusController!.addError(
          PlatformException(code: 'errorConnection', message: 'Disconnected'),
        );
        await Future<void>.delayed(Duration.zero);

        expect(errors, hasLength(1));
        expect(errors.single, isA<SpotifyConnectionException>());
        expect(logger.errors, hasLength(1));
        await sub.cancel();
      },
    );

    test('broadcast streams re-attach after Pigeon terminal error and deliver '
        'subsequent events to existing listeners', () async {
      final received = <PlayerState>[];
      final errors = <Object>[];
      final sub = sdk.subscribePlayerState().listen(
        received.add,
        onError: errors.add,
      );

      expect(fakeApi.playerStateListenCount, equals(1));

      // Simulate Pigeon 31.1.0 sink.error(...) which emits an error and closes
      // the underlying single-subscription stream.
      final firstController = fakeApi.playerStateController!
        ..addError(
          PlatformException(
            code: 'subscribePlayerStateError',
            message: 'Transient subscription failure',
          ),
        );
      await firstController.close();
      await Future<void>.delayed(Duration.zero);

      expect(errors, hasLength(1));
      expect(errors.single, isA<SpotifyException>());
      expect(fakeApi.playerStateListenCount, equals(2));

      // Reconnected native session emits on the fresh subscription and reaches
      // the existing Dart listener without needing to re-listen.
      fakeApi.playerStateController!.add(_samplePlayerStateDto());
      await Future<void>.delayed(Duration.zero);

      expect(received, hasLength(1));
      expect(received.single.track?.name, equals('Test Track'));

      // A second transient error after receiving data can recover again.
      final secondController = fakeApi.playerStateController!
        ..addError(
          PlatformException(
            code: 'subscribePlayerStateError',
            message: 'Second transient failure',
          ),
        );
      await secondController.close();
      await Future<void>.delayed(Duration.zero);

      expect(errors, hasLength(2));
      expect(fakeApi.playerStateListenCount, equals(3));

      await sub.cancel();
    });

    test('broadcast streams stop re-attaching on permanent channel-error or '
        'consecutive immediate error closes', () async {
      final errors = <Object>[];
      final sub = sdk.subscribePlayerState().listen(
        (_) {},
        onError: errors.add,
      );
      expect(fakeApi.playerStateListenCount, equals(1));

      // Permanent channel-error must not retry at all.
      final permanentController = fakeApi.playerStateController!
        ..addError(
          PlatformException(code: 'channel-error', message: 'No handler'),
        );
      await permanentController.close();
      await Future<void>.delayed(Duration.zero);

      expect(errors, hasLength(1));
      expect(errors.single, isA<SpotifyUnimplementedException>());
      expect(fakeApi.playerStateListenCount, equals(1));
      await sub.cancel();

      // Consecutive immediate errors without data stop after one re-attach.
      errors.clear();
      final sub2 = sdk.subscribePlayerState().listen(
        (_) {},
        onError: errors.add,
      );
      expect(fakeApi.playerStateListenCount, equals(2));

      final failingFirst = fakeApi.playerStateController!
        ..addError(
          PlatformException(code: 'errorConnection', message: 'Fail 1'),
        );
      await failingFirst.close();
      await Future<void>.delayed(Duration.zero);
      expect(fakeApi.playerStateListenCount, equals(3));

      final failingSecond = fakeApi.playerStateController!
        ..addError(
          PlatformException(code: 'errorConnection', message: 'Fail 2'),
        );
      await failingSecond.close();
      await Future<void>.delayed(Duration.zero);

      expect(errors, hasLength(2));
      expect(fakeApi.playerStateListenCount, equals(3));
      await sub2.cancel();
    });

    test(
      'ContentApi methods map SpotifyContentType, ContentItem, and pagination',
      () async {
        fakeApi.contentItemsResult = [
          ContentItemDto(
            id: 'rec_1',
            uri: 'spotify:playlist:rec1',
            imageUri: 'spotify:image:rec1',
            title: 'Workout Mix',
            subtitle: 'High energy',
            playable: true,
            hasChildren: true,
            contentDescription: 'Curated mix',
            isAvailableOffline: true,
          ),
        ];

        final recommended = await sdk.getRecommendedContentItems(
          SpotifyContentType.fitness,
        );
        expect(fakeApi.lastContentType, equals(ContentTypeDto.fitness));
        expect(recommended, hasLength(1));
        expect(recommended.single.id, equals('rec_1'));
        expect(recommended.single.imageUri.raw, equals('spotify:image:rec1'));
        expect(recommended.single.hasChildren, isTrue);
        expect(recommended.single.isAvailableOffline, isTrue);

        final children = await sdk.getChildrenOfContentItem(
          recommended.single,
          limit: 25,
          offset: 10,
        );
        expect(fakeApi.lastContentItem?.uri, equals('spotify:playlist:rec1'));
        expect(fakeApi.lastContentLimit, equals(25));
        expect(fakeApi.lastContentOffset, equals(10));
        expect(children, hasLength(1));

        await sdk.playContentItem(recommended.single);
        expect(fakeApi.calledMethods, contains('playContentItem'));
        expect(fakeApi.lastContentItem?.id, equals('rec_1'));

        for (final pair in <(SpotifyContentType, ContentTypeDto)>[
          (SpotifyContentType.defaultType, ContentTypeDto.defaultType),
          (SpotifyContentType.navigation, ContentTypeDto.navigation),
          (SpotifyContentType.fitness, ContentTypeDto.fitness),
          (SpotifyContentType.automotive, ContentTypeDto.automotive),
          (SpotifyContentType.wake, ContentTypeDto.wake),
          (SpotifyContentType.sleep, ContentTypeDto.sleep),
          (SpotifyContentType.gaming, ContentTypeDto.gaming),
        ]) {
          await sdk.getRecommendedContentItems(pair.$1);
          expect(fakeApi.lastContentType, equals(pair.$2));
        }
      },
    );

    test(
      'Connect REST endpoints reuse active PKCE session on mobile',
      () async {
        final store = InMemorySpotifyTokenStore()
          ..save(
            const SpotifyToken(
              clientId: 'cid',
              accessToken: 'mobile_pkce_token',
              refreshToken: 'mobile_refresh',
              expiry: 4102444800,
            ),
          );
        final mockHttp = MockClient((request) async {
          expect(
            request.headers['Authorization'],
            equals('Bearer mobile_pkce_token'),
          );
          if (request.url.path == '/v1/me/player/devices') {
            return http.Response(
              jsonEncode({
                'devices': [
                  {
                    'id': 'phone_1',
                    'is_active': true,
                    'name': 'Pixel',
                    'type': 'Smartphone',
                    'volume_percent': 40,
                    'supports_volume': true,
                  },
                ],
              }),
              200,
            );
          }
          if (request.url.path == '/v1/me/player/queue') {
            return http.Response(
              jsonEncode({'currently_playing': null, 'queue': <dynamic>[]}),
              200,
            );
          }
          return http.Response('', 204);
        });

        final mobileSdk = PigeonSpotifySdk(
          api: fakeApi,
          authClient: _FakeSpotifyAuthClient(tokenStore: store),
          httpClient: mockHttp,
          logger: logger,
        );

        final devices = await mobileSdk.getAvailableDevices();
        expect(devices.single.id, equals('phone_1'));
        expect(await mobileSdk.getVolume(), closeTo(0.4, 0.0001));
        await mobileSdk.setVolume(0.8);
        await mobileSdk.transferPlayback('phone_1', play: true);
        final queue = await mobileSdk.getQueue();
        expect(queue.queue, isEmpty);
      },
    );

    test(
      'Connect API auth failure logs once and explains PKCE authorize()',
      () async {
        await expectLater(
          () => sdk.setVolume(0.5),
          throwsA(
            isA<SpotifyAuthenticationException>().having(
              (e) => e.message,
              'message',
              contains('authorize()'),
            ),
          ),
        );
        expect(logger.errors, hasLength(1));
        expect(logger.errors.single, startsWith('setVolume failed with:'));
      },
    );

    test('setName throws SpotifyUnimplementedException on mobile', () async {
      await expectLater(
        () => sdk.setName('Mobile Device'),
        throwsA(isA<SpotifyUnimplementedException>()),
      );
      expect(logger.errors, hasLength(1));
    });

    test('v5.0.0 value models implement ==, hashCode, and toString', () {
      const statusA = ConnectionStatus(
        'Reconnecting',
        '',
        '',
        connected: false,
        state: SpotifyConnectionState.reconnecting,
        reconnectAttempt: 2,
      );
      const statusB = ConnectionStatus(
        'Reconnecting',
        '',
        '',
        connected: false,
        state: SpotifyConnectionState.reconnecting,
        reconnectAttempt: 2,
      );
      expect(statusA, equals(statusB));
      expect(statusA.hashCode, equals(statusB.hashCode));
      expect(statusA.toString(), contains('reconnecting'));

      const imgA = ImageUri('spotify:image:1');
      const imgB = ImageUri('spotify:image:1');
      expect(imgA, equals(imgB));
      expect(imgA.hashCode, equals(imgB.hashCode));
      expect(imgA.toString(), contains('spotify:image:1'));

      const itemA = ContentItem(
        id: '1',
        uri: 'spotify:playlist:1',
        imageUri: imgA,
        title: 'Mix',
        subtitle: 'Sub',
        playable: true,
        hasChildren: false,
      );
      const itemB = ContentItem(
        id: '1',
        uri: 'spotify:playlist:1',
        imageUri: imgB,
        title: 'Mix',
        subtitle: 'Sub',
        playable: true,
        hasChildren: false,
      );
      expect(itemA, equals(itemB));
      expect(itemA.hashCode, equals(itemB.hashCode));
      expect(itemA.toString(), contains('Mix'));

      const devA = SpotifyDevice(
        id: 'dev_1',
        isActive: true,
        isPrivateSession: false,
        isRestricted: false,
        name: 'Speaker',
        type: 'Speaker',
        volumePercent: 60,
        supportsVolume: true,
      );
      const devB = SpotifyDevice(
        id: 'dev_1',
        isActive: true,
        isPrivateSession: false,
        isRestricted: false,
        name: 'Speaker',
        type: 'Speaker',
        volumePercent: 60,
        supportsVolume: true,
      );
      expect(devA, equals(devB));
      expect(devA.hashCode, equals(devB.hashCode));
      expect(devA.toString(), contains('Speaker'));

      const queueA = PlaybackQueue();
      const queueB = PlaybackQueue();
      expect(queueA, equals(queueB));
      expect(queueA.hashCode, equals(queueB.hashCode));
      expect(queueA.toString(), contains('queueLength: 0'));
    });
  });
}
