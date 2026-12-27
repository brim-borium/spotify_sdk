// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'get_multiple_audiobooks_response200.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

GetMultipleAudiobooksResponse200 _$GetMultipleAudiobooksResponse200FromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    requiredKeys: const ['audiobooks'],
    disallowNullValues: const ['audiobooks'],
  );
  return GetMultipleAudiobooksResponse200(
    audiobooks: (json['audiobooks'] as List<dynamic>)
        .map((e) => AudiobookObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    additionalProperties:
        GetMultipleAudiobooksResponse200._extras(
              json,
              'additionalProperties',
            ) ==
            null
        ? const {}
        : GetMultipleAudiobooksResponse200._readExtras(
            GetMultipleAudiobooksResponse200._extras(
              json,
              'additionalProperties',
            ),
          ),
  );
}

Map<String, dynamic> _$GetMultipleAudiobooksResponse200ToJson(
  GetMultipleAudiobooksResponse200 instance,
) => <String, dynamic>{
  'audiobooks': instance.audiobooks.map((e) => e.toJson()).toList(),
};
