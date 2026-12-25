// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'content_item.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ContentItem _$ContentItemFromJson(Map<String, dynamic> json) => ContentItem(
  id: json['id'] as String,
  uri: json['uri'] as String,
  imageUri: ImageUri.fromJson(json['image_uri'] as Map<String, dynamic>),
  title: json['title'] as String,
  subtitle: json['subtitle'] as String,
  playable: json['playable'] as bool,
  hasChildren: json['has_children'] as bool,
  contentDescription: json['content_description'] as String?,
  isAvailableOffline: json['is_available_offline'] as bool? ?? false,
);

Map<String, dynamic> _$ContentItemToJson(ContentItem instance) =>
    <String, dynamic>{
      'id': instance.id,
      'uri': instance.uri,
      'image_uri': instance.imageUri,
      'title': instance.title,
      'subtitle': instance.subtitle,
      'playable': instance.playable,
      'has_children': instance.hasChildren,
      'content_description': instance.contentDescription,
      'is_available_offline': instance.isAvailableOffline,
    };
