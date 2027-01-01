import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:spotify_sdk_auth/exceptions.dart';
import 'package:spotify_sdk_web_api/src/http/spotify_web_api_http_client.dart';

/// Callback that fetches a subsequent or previous page from [uri].
typedef SpotifyPageFetcher<P> = Future<P> Function(Uri uri);

/// Extracts the Spotify paging JSON map from [json].
///
/// - When [envelopeKey] is provided, reads `json[envelopeKey]` strictly.
/// - When [envelopeKey] is omitted and [autoUnwrapEnvelope] is `true`, returns
///   [json] directly if it already contains `'items'`, or unwraps a single
///   nested paging object (such as `'artists'`, `'categories'`, `'albums'`,
///   `'playlists'`, or `'tracks'`) returned by Spotify's enveloped endpoints.
Map<String, dynamic> extractPagingObject(
  Map<String, dynamic> json, {
  String? envelopeKey,
  bool autoUnwrapEnvelope = false,
}) {
  if (envelopeKey != null) {
    final dynamic nested = json[envelopeKey];
    if (nested is! Map<String, dynamic>) {
      throw FormatException(
        'Expected paging object under key "$envelopeKey".',
        json,
      );
    }
    return nested;
  }

  if (!autoUnwrapEnvelope || json.containsKey('items')) {
    return json;
  }

  final nestedPagingEntries = <MapEntry<String, Map<String, dynamic>>>[
    for (final entry in json.entries)
      if (entry.value is Map<String, dynamic> &&
          (entry.value as Map<String, dynamic>).containsKey('items'))
        MapEntry<String, Map<String, dynamic>>(
          entry.key,
          entry.value as Map<String, dynamic>,
        ),
  ];

  if (nestedPagingEntries.length == 1) {
    return nestedPagingEntries.single.value;
  }

  if (nestedPagingEntries.length > 1) {
    final keys = nestedPagingEntries.map((e) => '"${e.key}"').join(', ');
    throw FormatException(
      'Ambiguous enveloped Spotify paging response containing multiple paging '
      'keys ($keys). Pass an explicit envelopeKey.',
      json,
    );
  }

  return json;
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

/// Performs a GET request and decodes a JSON object response.
///
/// When [client] is a [SpotifyWebApiHttpClient] with `throwOnError: true`
/// (default), HTTP `>= 400` responses, `401` single-flight token refreshes,
/// `429` backoffs, and path-based error-domain inference are handled directly
/// by [SpotifyWebApiHttpClient]. For plain [http.Client] instances (or a
/// [SpotifyWebApiHttpClient] with `throwOnError: false`), error responses fall
/// back to the same [SpotifyWebApiHttpClient.inferErrorDomain] /
/// [SpotifyException.fromHttpResponse] mapping so error semantics stay
/// consistent across both paths.
Future<Map<String, dynamic>> fetchJsonObject({
  required http.Client client,
  required Uri uri,
  SpotifyErrorDomain? domain,
}) async {
  final response = await client.get(uri);
  if (response.statusCode >= 400) {
    final effectiveDomain =
        domain ??
        (client is SpotifyWebApiHttpClient
            ? client.resolveErrorDomain(uri)
            : SpotifyWebApiHttpClient.inferErrorDomain(uri));
    throw SpotifyException.fromHttpResponse(
      statusCode: response.statusCode,
      body: response.body,
      headers: response.headers,
      domain: effectiveDomain,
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

/// Resolves an explicit [fetchPage] callback or binds one backed by [client].
SpotifyPageFetcher<P>? resolvePageFetcher<P>({
  required http.Client? client,
  required SpotifyPageFetcher<P>? fetchPage,
  required Future<P> Function(http.Client client, Uri uri) fetchWithClient,
}) =>
    fetchPage ??
    (client == null ? null : (uri) => fetchWithClient(client, uri));

/// Fetches a relative page at [target] using [fetcher], returning `null` when
/// [target] is absent and throwing a [StateError] when [fetcher] is missing.
Future<P?> fetchRelativePage<P>({
  required Uri? target,
  required SpotifyPageFetcher<P>? fetcher,
  required String direction,
  required String typeName,
}) async {
  if (target == null) {
    return null;
  }
  if (fetcher == null) {
    throw StateError(
      'Cannot fetch $direction $typeName: no fetchPage callback or http.Client '
      'was provided.',
    );
  }
  return await fetcher(target);
}

/// Lazily streams [initial] followed by each subsequent page until `nextUri`
/// is `null` or repeats a previously visited URI.
Stream<P> streamPages<P>({
  required P initial,
  required Uri? Function(P page) hrefOf,
  required Uri? Function(P page) nextUriOf,
  required Future<P?> Function(P page) fetchNext,
}) async* {
  final visited = <Uri>{?hrefOf(initial)};
  P? current = initial;

  while (current != null) {
    yield current;
    final nextTarget = nextUriOf(current);
    if (nextTarget == null || !visited.add(nextTarget)) {
      break;
    }
    current = await fetchNext(current);
  }
}

/// Lazily streams every item yielded across [pages].
Stream<T> streamAllPageItems<T, P>({
  required Stream<P> pages,
  required List<T> Function(P page) itemsOf,
}) async* {
  await for (final page in pages) {
    for (final item in itemsOf(page)) {
      yield item;
    }
  }
}
