// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'image_object.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ImageObject _$ImageObjectFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const ['url', 'height', 'width'],
    disallowNullValues: const ['url'],
  );
  return ImageObject(
    url: json['url'] as String,
    height: ImageObject._read_height(json['height']),
    width: ImageObject._read_width(json['width']),
    additionalProperties:
        ImageObject._extras(json, 'additionalProperties') == null
        ? const {}
        : ImageObject._readExtras(
            ImageObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$ImageObjectToJson(ImageObject instance) =>
    <String, dynamic>{
      'url': instance.url,
      'height': ImageObject._write_height(instance.height),
      'width': ImageObject._write_width(instance.width),
    };
