// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'saved_show_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SavedShowObject _$SavedShowObjectFromJson(Map<String, dynamic> json) {
  $checkKeys(json, disallowNullValues: const ['added_at', 'show']);
  return SavedShowObject(
    addedAt: SavedShowObject._read_addedAt(json['added_at']),
    show2: json['show'] == null
        ? null
        : SimplifiedShowObject.fromJson(json['show'] as Map<String, dynamic>),
    additionalProperties:
        SavedShowObject._extras(json, 'additionalProperties') == null
        ? const {}
        : SavedShowObject._readExtras(
            SavedShowObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$SavedShowObjectToJson(SavedShowObject instance) =>
    <String, dynamic>{
      'added_at': ?SavedShowObject._write_addedAt(instance.addedAt),
      'show': ?instance.show2?.toJson(),
    };
