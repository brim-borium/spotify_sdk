import 'package:json_annotation/json_annotation.dart';
import 'package:meta/meta.dart';
import 'package:spotify_sdk_platform_interface/enums/connection_state_enum.dart';

part 'connection_status.g.dart';

Object? _readConnectionState(Map map, String key) =>
    map['state'] ?? (map['connected'] == true ? 'connected' : 'disconnected');

/// The connection status of the Spotify SDK.
@immutable
@JsonSerializable()
class ConnectionStatus {
  /// Constructor for [ConnectionStatus].
  const new(
    this.message,
    this.errorCode,
    this.errorDetails, {
    required this.connected,
    SpotifyConnectionState? state,
    this.reconnectAttempt = 0,
  }) : state =
           state ??
           (connected
               ? SpotifyConnectionState.connected
               : SpotifyConnectionState.disconnected);

  /// Converts a [Map<String, dynamic>] to a [ConnectionStatus].
  factory fromJson(Map<String, dynamic> json) =>
      _$ConnectionStatusFromJson(json);

  /// Whether the SDK is connected.
  @JsonKey(name: 'connected')
  final bool connected;

  /// Deterministic lifecycle phase (`connecting`, `connected`, `reconnecting`,
  /// or `disconnected`).
  @JsonKey(name: 'state', readValue: _readConnectionState)
  final SpotifyConnectionState state;

  /// 1-based reconnect attempt number while [state] is
  /// [SpotifyConnectionState.reconnecting] (or the final attempt count when
  /// retries are exhausted), otherwise `0`.
  @JsonKey(name: 'reconnect_attempt', defaultValue: 0)
  final int reconnectAttempt;

  /// The status message.
  @JsonKey(name: 'message')
  final String? message;

  /// The error code, if any.
  @JsonKey(name: 'errorCode')
  final String? errorCode;

  /// The error details, if any.
  @JsonKey(name: 'errorDetails')
  final String? errorDetails;

  /// Returns whether the status represents an error.
  bool hasError() {
    return errorCode?.isNotEmpty ?? false;
  }

  /// Converts a [ConnectionStatus] to a [Map<String, dynamic>].
  Map<String, dynamic> toJson() => _$ConnectionStatusToJson(this);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ConnectionStatus &&
          other.connected == connected &&
          other.state == state &&
          other.reconnectAttempt == reconnectAttempt &&
          other.message == message &&
          other.errorCode == errorCode &&
          other.errorDetails == errorDetails;

  @override
  int get hashCode => Object.hash(
    connected,
    state,
    reconnectAttempt,
    message,
    errorCode,
    errorDetails,
  );

  @override
  String toString() =>
      'ConnectionStatus(connected: $connected, state: $state, '
      'reconnectAttempt: $reconnectAttempt, message: $message, '
      'errorCode: $errorCode)';
}
