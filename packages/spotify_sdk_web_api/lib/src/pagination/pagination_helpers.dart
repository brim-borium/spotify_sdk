import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:spotify_sdk_auth/exceptions.dart';

/// Shared JSON and HTTP helpers for Spotify Web API paging containers.
Map<String, dynamic> extractPagingObject(
  Map<String, dynamic> json, {
  String? envelopeKey,
}) {
  if (envelopeKey == null) {
    return json;
  }
  final dynamic nested = json[envelopeKey];
  if (nested is! Map<String, dynamic>) {
    throw FormatException(
      'Expected paging object under key "$envelopeKey".',
      json,
    );
  }
  return nested;
}

/// Parses an optional URI field from a Spotify paging JSON object.
Uri? parseOptionalUri(dynamic raw) {
  if (raw is! String) {
    return null;
  }
  final trimmed = raw.trim();
  if (trimmed.isEmpty) {
    return null;
  }
  return Uri.tryParse(trimmed);
}

/// Parses an optional integer field from a Spotify paging JSON object.
int? parseOptionalInt(dynamic raw) {
  if (raw is int) {
    return raw;
  }
  if (raw is num) {
    return raw.toInt();
  }
  return null;
}

/// Parses the `items` array from a Spotify paging JSON object.
List<T> parsePagingItems<T>(
  dynamic rawItems, {
  required T Function(Map<String, dynamic> json) itemFromJson,
  required bool skipNullItems,
}) {
  if (rawItems == null) {
    return const [];
  }
  if (rawItems is! List<dynamic>) {
    throw FormatException(
      'Expected "items" to be a JSON array in Spotify paging response.',
      rawItems,
    );
  }

  final items = <T>[];
  for (final dynamic entry in rawItems) {
    if (entry == null) {
      if (skipNullItems) {
        continue;
      }
      throw const FormatException(
        'Encountered null item in Spotify paging response.',
      );
    }
    if (entry is! Map<String, dynamic>) {
      throw FormatException(
        'Expected each item in Spotify paging response to be a JSON object.',
        entry,
      );
    }
    items.add(itemFromJson(entry));
  }
  return List<T>.unmodifiable(items);
}

/// Performs a GET request and decodes a JSON object response, mapping any HTTP
/// `>= 400` status to a typed [SpotifyException] via
/// [SpotifyException.fromHttpResponse].
Future<Map<String, dynamic>> fetchJsonObject({
  required http.Client client,
  required Uri uri,
  SpotifyErrorDomain domain = SpotifyErrorDomain.general,
}) async {
  final response = await client.get(uri);
  if (response.statusCode >= 400) {
    throw SpotifyException.fromHttpResponse(
      statusCode: response.statusCode,
      body: response.body,
      headers: response.headers,
      domain: domain,
    );
  }

  final dynamic decoded = jsonDecode(response.body);
  if (decoded is! Map<String, dynamic>) {
    throw FormatException(
      'Expected JSON object from Spotify paging endpoint $uri.',
      response.body,
    );
  }
  return decoded;
}
