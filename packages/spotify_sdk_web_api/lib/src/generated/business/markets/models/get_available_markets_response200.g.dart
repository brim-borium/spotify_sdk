// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'get_available_markets_response200.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

GetAvailableMarketsResponse200 _$GetAvailableMarketsResponse200FromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(json, disallowNullValues: const ['markets']);
  return GetAvailableMarketsResponse200(
    markets: (json['markets'] as List<dynamic>?)
        ?.map((e) => e as String)
        .toList(),
    additionalProperties:
        GetAvailableMarketsResponse200._extras(json, 'additionalProperties') ==
            null
        ? const {}
        : GetAvailableMarketsResponse200._readExtras(
            GetAvailableMarketsResponse200._extras(
              json,
              'additionalProperties',
            ),
          ),
  );
}

Map<String, dynamic> _$GetAvailableMarketsResponse200ToJson(
  GetAvailableMarketsResponse200 instance,
) => <String, dynamic>{'markets': ?instance.markets};
