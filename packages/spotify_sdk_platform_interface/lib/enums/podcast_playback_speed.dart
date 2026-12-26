/// Holds the values from the Spotify API for supported podcast playback speeds.
enum PodcastPlaybackSpeed {
  /// 0.5x playback speed.
  playbackSpeed_50(50),

  /// 0.8x playback speed.
  playbackSpeed_80(80),

  /// 1.0x playback speed.
  playbackSpeed_100(100),

  /// 1.2x playback speed.
  playbackSpeed_120(120),

  /// 1.5x playback speed.
  playbackSpeed_150(150),

  /// 2.0x playback speed.
  playbackSpeed_200(200),

  /// 3.0x playback speed.
  playbackSpeed_300(300);

  /// Creates a [PodcastPlaybackSpeed] with its percentage [value].
  new(this.value);

  /// Playback speed percentage (for example `100` for `1.0x`, `150` for
  /// `1.5x`).
  final int value;
}
