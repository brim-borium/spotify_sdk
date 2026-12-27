// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'explicit_content_settings_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ExplicitContentSettingsObject _$ExplicitContentSettingsObjectFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    disallowNullValues: const ['filter_enabled', 'filter_locked'],
  );
  return ExplicitContentSettingsObject(
    filterEnabled: json['filter_enabled'] as bool?,
    filterLocked: json['filter_locked'] as bool?,
    additionalProperties:
        ExplicitContentSettingsObject._extras(json, 'additionalProperties') ==
            null
        ? const {}
        : ExplicitContentSettingsObject._readExtras(
            ExplicitContentSettingsObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$ExplicitContentSettingsObjectToJson(
  ExplicitContentSettingsObject instance,
) => <String, dynamic>{
  'filter_enabled': ?instance.filterEnabled,
  'filter_locked': ?instance.filterLocked,
};
