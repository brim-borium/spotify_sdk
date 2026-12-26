import 'package:json_annotation/json_annotation.dart';

/// Content categories supported by native Spotify App Remote `ContentApi`
/// recommendations.
///
/// Cross-platform values: [defaultType], [navigation], [fitness].
/// Android-specific values: [automotive], [wake], [sleep] (fall back to
/// default on iOS).
/// iOS-specific values: [gaming] (falls back to default on Android).
enum SpotifyContentType {
  /// Default home/recommended feed.
  @JsonValue('default')
  defaultType,

  /// Navigation-oriented recommendations.
  @JsonValue('navigation')
  navigation,

  /// Fitness and workout recommendations.
  @JsonValue('fitness')
  fitness,

  /// Automotive recommendations (Android; falls back to default on iOS).
  @JsonValue('automotive')
  automotive,

  /// Wake-up recommendations (Android; falls back to default on iOS).
  @JsonValue('wake')
  wake,

  /// Sleep recommendations (Android; falls back to default on iOS).
  @JsonValue('sleep')
  sleep,

  /// Gaming recommendations (iOS; falls back to default on Android).
  @JsonValue('gaming')
  gaming,
}
