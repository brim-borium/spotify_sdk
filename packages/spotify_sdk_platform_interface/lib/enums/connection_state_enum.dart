import 'package:json_annotation/json_annotation.dart';

/// Deterministic lifecycle state of a Spotify SDK connection.
enum SpotifyConnectionState {
  /// Initial connection handshake is in progress.
  @JsonValue('connecting')
  connecting,

  /// Actively connected to the Spotify app or Web Playback SDK.
  @JsonValue('connected')
  connected,

  /// Attempting to re-establish a dropped Spotify session.
  @JsonValue('reconnecting')
  reconnecting,

  /// Disconnected from Spotify.
  @JsonValue('disconnected')
  disconnected,
}
