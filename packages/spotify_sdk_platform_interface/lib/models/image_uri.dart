import 'package:json_annotation/json_annotation.dart';
import 'package:meta/meta.dart';

part 'image_uri.g.dart';

/// A URI for an image in the Spotify library.
@immutable
@JsonSerializable()
class ImageUri {
  /// Constructor for [ImageUri].
  const new(this.raw);

  /// Converts a [Map<String, dynamic>] to an [ImageUri].
  factory fromJson(Map<String, dynamic> json) => _$ImageUriFromJson(json);

  /// The raw URI string.
  final String raw;

  /// Converts an [ImageUri] to a [Map<String, dynamic>].
  Map<String, dynamic> toJson() => _$ImageUriToJson(this);

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is ImageUri && other.raw == raw;

  @override
  int get hashCode => raw.hashCode;

  @override
  String toString() => 'ImageUri($raw)';
}
