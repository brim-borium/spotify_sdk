// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'search_response200_best_match.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

SearchResponse200BestMatch _$SearchResponse200BestMatchFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(json, disallowNullValues: const ['items']);
  return SearchResponse200BestMatch(
    items: (json['items'] as List<dynamic>?)
        ?.map(
          (e) => SearchResponse200BestMatchItemsItem.fromJson(
            e as Map<String, dynamic>,
          ),
        )
        .toList(),
    additionalProperties:
        SearchResponse200BestMatch._extras(json, 'additionalProperties') == null
        ? const {}
        : SearchResponse200BestMatch._readExtras(
            SearchResponse200BestMatch._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$SearchResponse200BestMatchToJson(
  SearchResponse200BestMatch instance,
) => <String, dynamic>{
  'items': ?instance.items?.map((e) => e.toJson()).toList(),
};
