/// Holds the values from the Spotify API for supported image dimensions.
enum ImageDimension {
  /// Large image (720px).
  large(720),

  /// Medium image (480px).
  medium(480),

  /// Small image (360px).
  small(360),

  /// Extra-small image (240px).
  xSmall(240),

  /// Thumbnail image (144px).
  thumbnail(144);

  /// Creates an [ImageDimension] with its pixel [value].
  new(this.value);

  /// Pixel dimension corresponding to this enum value.
  final int value;
}
