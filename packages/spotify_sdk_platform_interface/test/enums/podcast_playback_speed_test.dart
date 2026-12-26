import 'package:flutter_test/flutter_test.dart';
import 'package:spotify_sdk_platform_interface/spotify_sdk_platform_interface.dart';

void main() {
  group('PodcastPlaybackSpeed', () {
    test('exposes speed percentage directly on enum', () {
      expect(PodcastPlaybackSpeed.playbackSpeed_50.value, equals(50));
      expect(PodcastPlaybackSpeed.playbackSpeed_80.value, equals(80));
      expect(PodcastPlaybackSpeed.playbackSpeed_100.value, equals(100));
      expect(PodcastPlaybackSpeed.playbackSpeed_120.value, equals(120));
      expect(PodcastPlaybackSpeed.playbackSpeed_150.value, equals(150));
      expect(PodcastPlaybackSpeed.playbackSpeed_200.value, equals(200));
      expect(PodcastPlaybackSpeed.playbackSpeed_300.value, equals(300));
    });
  });
}
