import 'package:yaml/yaml.dart';

/// Known Spotify schema `$ref` -> `type` discriminator string mappings used
/// when the OpenAPI snapshot declares `discriminator.propertyName: type`
/// without an explicit `discriminator.mapping` table.
const Map<String, String> knownTypeDiscriminatorValues = <String, String>{
  '#/components/schemas/TrackObject': 'track',
  '#/components/schemas/EpisodeObject': 'episode',
  '#/components/schemas/ArtistObject': 'artist',
  '#/components/schemas/AlbumObject': 'album',
  '#/components/schemas/SimplifiedPlaylistObject': 'playlist',
  '#/components/schemas/SimplifiedShowObject': 'show',
  '#/components/schemas/SimplifiedEpisodeObject': 'episode',
  '#/components/schemas/SimplifiedAudiobookObject': 'audiobook',
};

/// Normalizes Spotify-specific OpenAPI 3.0.3 constructs so `swagger_parser`
/// emits clean, idiomatic, tree-shakeable Dart models and `package:http`
/// clients without altering the checked-in official YAML snapshots:
///
/// 1. Converts Spotify's `UnavailableBatchItem` / null-enum `oneOf` pattern
///    into standard `nullable: true` schemas (`List<AlbumObject?>`, etc.).
/// 2. Unwraps inline `allOf` discriminator variants (e.g. `SearchItems`'s
///    `best_match`) and populates explicit `discriminator.mapping` tables for
///    known `type`-discriminated unions (`QueueObject`, `SearchItems`, etc.).
/// 3. Strips `securitySchemes`, `security`, and top-level `servers` metadata
///    so generated client methods do not embed repeated OAuth scheme maps in
///    every method's default `extra` map (`SpotifyWebApiHttpClient` manages
///    OAuth bearer tokens and `baseUrl`).
/// 4. Adds `204` responses to `GET /me/player/devices` and
///    `GET /me/player/queue` where Spotify returns `204 No Content` when no
///    active session/devices exist.
Map<String, dynamic> normalizeSpotifyOpenApi(Map<String, dynamic> doc) {
  final copy = (_normalizeNode(doc)! as Map<String, dynamic>)
    ..remove('security')
    ..remove('servers');

  final components = copy['components'];
  if (components is Map<String, dynamic>) {
    components.remove('securitySchemes');
    final schemas = components['schemas'];
    if (schemas is Map<String, dynamic>) {
      schemas.remove('UnavailableBatchItem');
    }
  }

  final paths = copy['paths'];
  if (paths is Map<String, dynamic>) {
    for (final pathEntry in paths.entries) {
      final path = pathEntry.key;
      final pathItem = pathEntry.value;
      if (pathItem is! Map<String, dynamic>) {
        continue;
      }
      for (final opEntry in pathItem.entries) {
        final method = opEntry.key.toLowerCase();
        final operation = opEntry.value;
        if (operation is! Map<String, dynamic>) {
          continue;
        }
        operation.remove('security');
        _normalizeSpotifySuccessStatuses(
          path: path,
          method: method,
          operation: operation,
        );
      }
    }
  }

  return copy;
}

void _normalizeSpotifySuccessStatuses({
  required String path,
  required String method,
  required Map<String, dynamic> operation,
}) {
  final responses = operation['responses'];
  if (responses is! Map<String, dynamic>) {
    return;
  }

  final isNullablePlayerGet =
      method == 'get' &&
      (path == '/me/player/devices' || path == '/me/player/queue');
  if (isNullablePlayerGet &&
      responses.containsKey('200') &&
      !responses.containsKey('204')) {
    responses['204'] = const <String, dynamic>{
      'description': 'No active playback or devices.',
    };
  }
}

bool _isNullVariant(Object? value) {
  if (value is! Map<String, dynamic>) {
    return false;
  }
  if (value[r'$ref'] == '#/components/schemas/UnavailableBatchItem') {
    return true;
  }
  final enumValues = value['enum'];
  return value['nullable'] == true &&
      enumValues is List<dynamic> &&
      enumValues.isNotEmpty &&
      enumValues.every((item) => item == null);
}

Object? _normalizeNode(Object? node) {
  if (node is List<dynamic>) {
    return node.map(_normalizeNode).toList();
  }
  if (node is! Map<String, dynamic>) {
    return node;
  }

  final oneOf = node['oneOf'];
  if (oneOf is List<dynamic>) {
    final hasNullVariant = oneOf.any(_isNullVariant);
    final nonNullVariants = oneOf.where((v) => !_isNullVariant(v)).toList();

    if (hasNullVariant && nonNullVariants.length == 1) {
      return <String, dynamic>{
        'allOf': <Object?>[_normalizeNode(nonNullVariants.single)],
        'nullable': true,
        if (node['description'] != null) 'description': node['description'],
      };
    }

    final result = <String, dynamic>{
      for (final entry in node.entries)
        entry.key: entry.key == 'oneOf'
            ? nonNullVariants.map(_normalizeNode).toList()
            : _normalizeNode(entry.value),
    };
    if (hasNullVariant) {
      result['nullable'] = true;
    }

    final discriminator = result['discriminator'];
    final normalizedOneOf = result['oneOf'];
    if (discriminator is Map<String, dynamic> &&
        discriminator['propertyName'] is String &&
        normalizedOneOf is List<dynamic>) {
      final propName = discriminator['propertyName'] as String;
      final mapping = <String, String>{};
      final unwrapped = <Object?>[];

      for (final variant in normalizedOneOf) {
        final extracted = _extractDiscriminatedRef(variant, propName);
        if (extracted != null) {
          mapping[extracted.discriminatorValue] = extracted.ref;
          unwrapped.add(<String, dynamic>{r'$ref': extracted.ref});
        } else if (propName == 'type' &&
            variant is Map<String, dynamic> &&
            variant[r'$ref'] is String &&
            knownTypeDiscriminatorValues.containsKey(variant[r'$ref'])) {
          final ref = variant[r'$ref']! as String;
          mapping[knownTypeDiscriminatorValues[ref]!] = ref;
          unwrapped.add(variant);
        } else {
          unwrapped.add(variant);
        }
      }

      if (mapping.isNotEmpty && mapping.length == unwrapped.length) {
        result['oneOf'] = unwrapped;
        result['discriminator'] = <String, dynamic>{
          ...discriminator,
          'mapping': mapping,
        };
      }
    }

    return result;
  }

  return <String, dynamic>{
    for (final entry in node.entries) entry.key: _normalizeNode(entry.value),
  };
}

({String ref, String discriminatorValue})? _extractDiscriminatedRef(
  Object? variant,
  String propertyName,
) {
  if (variant is! Map<String, dynamic>) {
    return null;
  }
  final allOf = variant['allOf'];
  if (allOf is! List<dynamic> || allOf.length != 2) {
    return null;
  }
  final first = allOf[0];
  final second = allOf[1];
  if (first is! Map<String, dynamic> || second is! Map<String, dynamic>) {
    return null;
  }
  final ref = first[r'$ref'];
  final properties = second['properties'];
  if (ref is! String || properties is! Map<String, dynamic>) {
    return null;
  }
  final propSchema = properties[propertyName];
  if (propSchema is! Map<String, dynamic>) {
    return null;
  }
  final enumValues = propSchema['enum'];
  if (enumValues is! List<dynamic> || enumValues.length != 1) {
    return null;
  }
  final discriminatorValue = enumValues.single?.toString();
  if (discriminatorValue == null || discriminatorValue.isEmpty) {
    return null;
  }
  return (ref: ref, discriminatorValue: discriminatorValue);
}

/// Recursively converts `package:yaml` [YamlMap] and [YamlList] nodes into
/// plain Dart JSON-encodable collections.
Object? toPlainJson(Object? value) {
  if (value is YamlMap) {
    return <String, dynamic>{
      for (final entry in value.entries)
        entry.key.toString(): toPlainJson(entry.value),
    };
  }
  if (value is YamlList) {
    return value.map(toPlainJson).toList();
  }
  return value;
}
