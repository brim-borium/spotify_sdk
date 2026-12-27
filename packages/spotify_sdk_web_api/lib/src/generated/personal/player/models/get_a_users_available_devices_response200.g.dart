// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'get_a_users_available_devices_response200.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

GetAUsersAvailableDevicesResponse200
_$GetAUsersAvailableDevicesResponse200FromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const ['devices'],
    disallowNullValues: const ['devices'],
  );
  return GetAUsersAvailableDevicesResponse200(
    devices: (json['devices'] as List<dynamic>)
        .map((e) => DeviceObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    additionalProperties:
        GetAUsersAvailableDevicesResponse200._extras(
              json,
              'additionalProperties',
            ) ==
            null
        ? const {}
        : GetAUsersAvailableDevicesResponse200._readExtras(
            GetAUsersAvailableDevicesResponse200._extras(
              json,
              'additionalProperties',
            ),
          ),
  );
}

Map<String, dynamic> _$GetAUsersAvailableDevicesResponse200ToJson(
  GetAUsersAvailableDevicesResponse200 instance,
) => <String, dynamic>{
  'devices': instance.devices.map((e) => e.toJson()).toList(),
};
