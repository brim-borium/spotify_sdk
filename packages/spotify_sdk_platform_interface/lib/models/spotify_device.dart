import 'package:json_annotation/json_annotation.dart';

part 'spotify_device.g.dart';

/// A Spotify Connect playback device returned by `GET /v1/me/player/devices`.
@JsonSerializable()
class SpotifyDevice {
  /// Constructs a [SpotifyDevice].
  new({
    required this.id,
    required this.isActive,
    required this.isPrivateSession,
    required this.isRestricted,
    required this.name,
    required this.type,
    required this.volumePercent,
    this.supportsVolume = false,
  });

  /// Converts a [Map<String, dynamic>] to a [SpotifyDevice].
  factory fromJson(Map<String, dynamic> json) => _$SpotifyDeviceFromJson(json);

  /// The device ID. May be `null` for some restricted or unknown devices.
  final String? id;

  /// Whether this device is the currently active playback device.
  @JsonKey(name: 'is_active', defaultValue: false)
  final bool isActive;

  /// Whether this device is currently in a private session.
  @JsonKey(name: 'is_private_session', defaultValue: false)
  final bool isPrivateSession;

  /// Whether controlling this device via Spotify Connect is restricted.
  @JsonKey(name: 'is_restricted', defaultValue: false)
  final bool isRestricted;

  /// Human-readable display name of the device (e.g. `"Kitchen speaker"`).
  @JsonKey(defaultValue: '')
  final String name;

  /// Device type (e.g. `"Computer"`, `"Smartphone"`, `"Speaker"`).
  @JsonKey(defaultValue: '')
  final String type;

  /// Current volume percentage (`0`..`100`), or `null` if unavailable.
  @JsonKey(name: 'volume_percent')
  final int? volumePercent;

  /// Whether this device supports remote volume control.
  @JsonKey(name: 'supports_volume', defaultValue: false)
  final bool supportsVolume;

  /// Converts this [SpotifyDevice] to a [Map<String, dynamic>].
  Map<String, dynamic> toJson() => _$SpotifyDeviceToJson(this);
}
