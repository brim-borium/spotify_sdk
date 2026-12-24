import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotify_sdk_platform_interface/logging/logger.dart';
import 'package:spotify_sdk_platform_interface/spotify_sdk_platform_interface.dart';
import 'package:spotify_sdk_platform_interface/src/generated/spotify_sdk_api.g.dart';

class _RecordingLogger extends Logger {
  final List<String> errors = [];

  @override
  void e(String message) {
    errors.add(message);
  }
}

class _FakeSpotifyHostApi extends SpotifyHostApi {
  ConnectRequestDto? lastConnectRequest;
  AccessTokenRequestDto? lastAccessTokenRequest;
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
  final List<String> calledMethods = [];

  bool connectResult = true;
  String accessTokenResult = 'mock_access_token';
  String swapTokenResult = 'mock_swap_code';
  bool installedResult = true;
  bool disconnectResult = true;
  CrossfadeStateDto? crossfadeStateResult;
  PlayerStateDto? playerStateResult;
  CapabilitiesDto? capabilitiesResult;
  LibraryStateDto? libraryStateResult;
  Uint8List? imageResult;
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
  Future<String> getAccessToken(AccessTokenRequestDto request) async {
    calledMethods.add('getAccessToken');
    lastAccessTokenRequest = request;
    _checkError();
    return accessTokenResult;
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
    late _RecordingLogger logger;
    late PigeonSpotifySdk sdk;

    setUp(() {
      fakeApi = _FakeSpotifyHostApi();
      logger = _RecordingLogger();
      sdk = PigeonSpotifySdk(api: fakeApi, logger: logger);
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

    test(
      'getAccessToken, getSwapToken, isSpotifyInstalled, disconnect',
      () async {
        final token = await sdk.getAccessToken(
          clientId: 'cid',
          redirectUrl: 'app://cb',
          spotifyUri: 'spotify:track:1',
          asRadio: true,
          scope: 'user-read-email',
        );
        expect(token, equals('mock_access_token'));
        expect(fakeApi.lastAccessTokenRequest?.clientId, equals('cid'));
        expect(fakeApi.lastAccessTokenRequest?.asRadio, isTrue);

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
      },
    );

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
      final caps = await sdk.getCapabilities(spotifyUri: 'unused');
      expect(caps?.canPlayOnDemand, isTrue);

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
          imageUri: ImageUri('spotify:image:1'),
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
  });
}
