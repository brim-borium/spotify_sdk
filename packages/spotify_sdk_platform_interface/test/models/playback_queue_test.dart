import 'package:flutter_test/flutter_test.dart';
import 'package:spotify_sdk_platform_interface/spotify_sdk_platform_interface.dart';

void main() {
  group('PlaybackQueue.fromJson', () {
    test(
      'parses App Remote snapshots alongside Web API Track & Episode items',
      () {
        final queue = PlaybackQueue.fromJson(const {
          'currently_playing': {
            'album': {'name': 'App Album', 'uri': 'spotify:album:a'},
            'artist': {'name': 'App Artist', 'uri': 'spotify:artist:a'},
            'artists': [
              {'name': 'App Artist', 'uri': 'spotify:artist:a'},
            ],
            'duration': 123000,
            'imageUri': 'spotify:image:app',
            'isEpisode': false,
            'isPodcast': false,
            'name': 'App Track',
            'uri': 'spotify:track:app',
          },
          'queue': [
            {
              'type': 'track',
              'name': 'Next Track',
              'uri': 'spotify:track:next',
              'duration_ms': 200000,
              'album': {
                'name': 'Next Album',
                'uri': 'spotify:album:next',
                'images': [
                  {'url': 'https://i.scdn.co/image/next'},
                ],
              },
              'artists': [
                {'name': 'Next Artist', 'uri': 'spotify:artist:next'},
              ],
            },
            {
              'type': 'episode',
              'name': 'Next Episode',
              'uri': 'spotify:episode:next_ep',
              'duration_ms': 600000,
              'show': {
                'name': 'Daily Brief',
                'uri': 'spotify:show:daily',
                'publisher': 'Brief Co',
              },
            },
            'non-map-entry-ignored',
          ],
        });

        expect(queue.currentlyPlaying?.name, equals('App Track'));
        expect(queue.currentlyPlaying?.duration, equals(123000));
        expect(
          queue.currentlyPlaying?.imageUri.raw,
          equals('spotify:image:app'),
        );
        expect(queue.queue, hasLength(2));
        expect(queue.queue[0].name, equals('Next Track'));
        expect(
          queue.queue[0].imageUri.raw,
          equals('https://i.scdn.co/image/next'),
        );
        expect(queue.queue[1].name, equals('Next Episode'));
        expect(queue.queue[1].isEpisode, isTrue);
        expect(queue.queue[1].artist.name, equals('Brief Co'));
      },
    );
  });
}
