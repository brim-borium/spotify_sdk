// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'device_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

DeviceObject _$DeviceObjectFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    disallowNullValues: const [
      'is_active',
      'is_private_session',
      'is_restricted',
      'name',
      'type',
      'supports_volume',
    ],
  );
  return DeviceObject(
    id: json['id'] as String?,
    isActive: json['is_active'] as bool?,
    isPrivateSession: json['is_private_session'] as bool?,
    isRestricted: json['is_restricted'] as bool?,
    name: json['name'] as String?,
    type: json['type'] as String?,
    volumePercent: DeviceObject._read_volumePercent(json['volume_percent']),
    supportsVolume: json['supports_volume'] as bool?,
    additionalProperties:
        DeviceObject._extras(json, 'additionalProperties') == null
        ? const {}
        : DeviceObject._readExtras(
            DeviceObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$DeviceObjectToJson(
  DeviceObject instance,
) => <String, dynamic>{
  'id': ?instance.id,
  'is_active': ?instance.isActive,
  'is_private_session': ?instance.isPrivateSession,
  'is_restricted': ?instance.isRestricted,
  'name': ?instance.name,
  'type': ?instance.type,
  'volume_percent': ?DeviceObject._write_volumePercent(instance.volumePercent),
  'supports_volume': ?instance.supportsVolume,
};
