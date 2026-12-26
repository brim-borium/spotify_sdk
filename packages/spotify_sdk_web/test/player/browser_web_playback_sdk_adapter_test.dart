import 'dart:async';
import 'dart:js_interop';

import 'package:flutter_test/flutter_test.dart';
import 'package:spotify_sdk_platform_interface/logging/logger.dart';
import 'package:spotify_sdk_web/spotify_sdk_web.dart';
import 'package:spotify_sdk_web/src/player/web_playback_session.dart';
import 'package:web/web.dart' as web;

class _RecordingLogger extends Logger {
  final List<String> infos = [];
  final List<String> errors = [];

  @override
  void i(String message) => infos.add(message);

  @override
  void e(String message) => errors.add(message);
}

void main() {
  group('BrowserWebPlaybackSdkAdapter', () {
    test('initial state reports SDK not loaded', () {
      final adapter = BrowserWebPlaybackSdkAdapter();
      expect(adapter.isSdkLoaded, isFalse);
    });

    test('toPlayerState and toPlayerContext return null for null input', () {
      expect(BrowserWebPlaybackSdkAdapter.toPlayerState(null), isNull);
      expect(BrowserWebPlaybackSdkAdapter.toPlayerContext(null), isNull);
    });

    test('toPlayerState and toPlayerContext map JS WebPlaybackState directly '
        'to typed domain models', () {
      final jsState = WebPlaybackState(
        paused: false,
        position: 42000,
        duration: 210000,
        repeat_mode: 2,
        shuffle: true,
        context: WebPlayerContext(
          uri: 'spotify:playlist:123',
          metadata: WebPlayerContextMetadata(
            title: 'Focus Flow',
            subtitle: 'Editorial',
            type: 'playlist',
          ),
        ),
        track_window: WebPlayerTrackWindow(
          current_track: WebPlaybackTrack(
            uri: 'spotify:episode:ep1',
            type: 'episode',
            name: 'Episode 1',
            duration_ms: 205000,
            album: WebPlaybackAlbum(
              uri: 'spotify:show:sh1',
              name: 'Podcast Show',
              images: [
                WebPlaybackAlbumImage(url: 'https://i.scdn.co/image/cover1'),
              ].toJS,
            ),
            artists: [
              WebPlaybackArtist(name: 'Host One', uri: 'spotify:artist:host1'),
              WebPlaybackArtist(name: 'Host Two', uri: 'spotify:artist:host2'),
            ].toJS,
            linked_from: WebLinkedFrom(uri: 'spotify:episode:orig'),
          ),
        ),
      );

      final playerState = BrowserWebPlaybackSdkAdapter.toPlayerState(jsState);
      expect(playerState, isNotNull);
      expect(playerState!.isPaused, isFalse);
      expect(playerState.playbackPosition, equals(42000));
      expect(playerState.playbackOptions.isShuffling, isTrue);
      expect(
        playerState.playbackOptions.repeatMode,
        equals(SpotifyRepeatMode.track),
      );
      expect(playerState.track?.name, equals('Episode 1'));
      expect(playerState.track?.uri, equals('spotify:episode:ep1'));
      expect(playerState.track?.linkedFromUri, equals('spotify:episode:orig'));
      expect(playerState.track?.duration, equals(210000));
      expect(playerState.track?.isEpisode, isTrue);
      expect(playerState.track?.isPodcast, isTrue);
      expect(playerState.track?.album.name, equals('Podcast Show'));
      expect(
        playerState.track?.imageUri.raw,
        equals('https://i.scdn.co/image/cover1'),
      );
      expect(
        playerState.track?.artists.map((a) => a.name).toList(),
        equals(['Host One', 'Host Two']),
      );

      final playerContext = BrowserWebPlaybackSdkAdapter.toPlayerContext(
        jsState,
      );
      expect(playerContext, isNotNull);
      expect(playerContext!.title, equals('Focus Flow'));
      expect(playerContext.subtitle, equals('Editorial'));
      expect(playerContext.type, equals('playlist'));
      expect(playerContext.uri, equals('spotify:playlist:123'));
    });

    test(
      'ensureSdkLoaded cleans up pending state and script element on timeout',
      () async {
        onSpotifyWebPlaybackSDKReady = null;
        final logger = _RecordingLogger();
        // Use a valid data URL that executes nothing so neither `onerror` nor
        // `onSpotifyWebPlaybackSDKReady` fires, exercising timeout cleanup.
        const scriptUrl = 'data:application/javascript,//%20noop';
        final adapter = BrowserWebPlaybackSdkAdapter(
          scriptUrl: scriptUrl,
          logger: logger,
        );

        await expectLater(
          () => adapter.ensureSdkLoaded(
            timeout: const Duration(milliseconds: 25),
          ),
          throwsA(isA<TimeoutException>()),
        );
        expect(adapter.isSdkLoaded, isFalse);
        expect(onSpotifyWebPlaybackSDKReady, isNull);
        expect(web.document.querySelector('script[src="$scriptUrl"]'), isNull);
        expect(logger.infos, contains('Loading Spotify Web SDK script...'));
      },
    );
  });
}
