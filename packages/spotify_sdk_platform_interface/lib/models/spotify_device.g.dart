// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'spotify_device.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SpotifyDevice _$SpotifyDeviceFromJson(Map<String, dynamic> json) =>
    SpotifyDevice(
      id: json['id'] as String?,
      isActive: json['is_active'] as bool? ?? false,
      isPrivateSession: json['is_private_session'] as bool? ?? false,
      isRestricted: json['is_restricted'] as bool? ?? false,
      name: json['name'] as String? ?? '',
      type: json['type'] as String? ?? '',
      volumePercent: (json['volume_percent'] as num?)?.toInt(),
      supportsVolume: json['supports_volume'] as bool? ?? false,
    );

Map<String, dynamic> _$SpotifyDeviceToJson(SpotifyDevice instance) =>
    <String, dynamic>{
      'id': instance.id,
      'is_active': instance.isActive,
      'is_private_session': instance.isPrivateSession,
      'is_restricted': instance.isRestricted,
      'name': instance.name,
      'type': instance.type,
      'volume_percent': instance.volumePercent,
      'supports_volume': instance.supportsVolume,
    };
