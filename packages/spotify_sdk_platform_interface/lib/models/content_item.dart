import 'package:json_annotation/json_annotation.dart';
import 'package:meta/meta.dart';
import 'package:spotify_sdk_platform_interface/models/image_uri.dart';

part 'content_item.g.dart';

/// A browsable or playable content item returned by Spotify App Remote
/// `ContentApi` (Android `ListItem` / iOS `SPTAppRemoteContentItem`).
@immutable
@JsonSerializable()
class ContentItem {
  /// Constructs a [ContentItem].
  const new({
    required this.id,
    required this.uri,
    required this.imageUri,
    required this.title,
    required this.subtitle,
    required this.playable,
    required this.hasChildren,
    this.contentDescription,
    this.isAvailableOffline = false,
  });

  /// Converts a [Map<String, dynamic>] to a [ContentItem].
  factory fromJson(Map<String, dynamic> json) => _$ContentItemFromJson(json);

  /// Unique identifier for this content item.
  final String id;

  /// Spotify URI for this content item.
  final String uri;

  /// Artwork image URI for this content item.
  @JsonKey(name: 'image_uri')
  final ImageUri imageUri;

  /// Primary display title.
  final String title;

  /// Secondary display subtitle.
  final String subtitle;

  /// Whether this content item can be played directly via `playContentItem`.
  final bool playable;

  /// Whether this content item is a container with child items that can be
  /// fetched via `getChildrenOfContentItem`.
  @JsonKey(name: 'has_children')
  final bool hasChildren;

  /// Optional extended description (populated on iOS when available).
  @JsonKey(name: 'content_description')
  final String? contentDescription;

  /// Whether this item (or any child) is available offline (populated on iOS).
  @JsonKey(name: 'is_available_offline', defaultValue: false)
  final bool isAvailableOffline;

  /// Converts this [ContentItem] to a [Map<String, dynamic>].
  Map<String, dynamic> toJson() => _$ContentItemToJson(this);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ContentItem &&
          other.id == id &&
          other.uri == uri &&
          other.imageUri == imageUri &&
          other.title == title &&
          other.subtitle == subtitle &&
          other.playable == playable &&
          other.hasChildren == hasChildren &&
          other.contentDescription == contentDescription &&
          other.isAvailableOffline == isAvailableOffline;

  @override
  int get hashCode => Object.hash(
    id,
    uri,
    imageUri,
    title,
    subtitle,
    playable,
    hasChildren,
    contentDescription,
    isAvailableOffline,
  );

  @override
  String toString() =>
      'ContentItem(id: $id, uri: $uri, title: $title, '
      'playable: $playable, hasChildren: $hasChildren)';
}
