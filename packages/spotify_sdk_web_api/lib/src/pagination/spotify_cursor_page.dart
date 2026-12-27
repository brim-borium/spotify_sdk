import 'package:http/http.dart' as http;
import 'package:spotify_sdk_auth/exceptions.dart';
import 'package:spotify_sdk_web_api/src/pagination/pagination_helpers.dart';
import 'package:spotify_sdk_web_api/src/pagination/spotify_page.dart';

/// Cursor tokens returned by Spotify cursor-based paging endpoints
/// (such as `GET /v1/me/player/recently-played` and `GET /v1/me/following`).
class SpotifyCursors {
  /// Creates a [SpotifyCursors] value object.
  const new({this.after, this.before});

  /// Parses a Spotify `cursors` JSON object.
  factory fromJson(Map<String, dynamic> json) => SpotifyCursors(
    after: json['after']?.toString(),
    before: json['before']?.toString(),
  );

  /// Cursor pointing to the item after the current page, if provided.
  final String? after;

  /// Cursor pointing to the item before the current page, if provided.
  final String? before;

  /// Serializes this cursor pair to JSON.
  Map<String, dynamic> toJson() => <String, dynamic>{
    'after': ?after,
    'before': ?before,
  };

  @override
  String toString() => 'SpotifyCursors(after: $after, before: $before)';
}

/// Generic cursor-based paging container matching Spotify Web API cursor paging
/// objects (`href`, `limit`, `next`, `cursors`, optional `total`, `items`).
///
/// Use [next] to fetch the next page on demand, [pages] to iterate page by
/// page, or [all] to lazily stream every item across all remaining pages.
class SpotifyCursorPage<T> {
  /// Creates a [SpotifyCursorPage].
  new({
    required List<T> items,
    required this.limit,
    this.cursors,
    this.total,
    this.href,
    this.nextUri,
    this._fetchPage,
  }) : items = List<T>.unmodifiable(items);

  /// Parses a Spotify cursor-based paging JSON payload into a
  /// [SpotifyCursorPage].
  ///
  /// Pass [envelopeKey] when the paging object is nested under a top-level key
  /// (for example `'artists'` in `GET /v1/me/following?type=artist`). Supply
  /// either [client] or [fetchPage] to enable [next], [pages], and [all].
  ///
  /// When [skipNullItems] is `true` (default), `null` entries in Spotify's
  /// `items` array are skipped rather than throwing a [FormatException].
  factory fromJson(
    Map<String, dynamic> json, {
    required T Function(Map<String, dynamic> json) itemFromJson,
    http.Client? client,
    SpotifyPageFetcher<SpotifyCursorPage<T>>? fetchPage,
    String? envelopeKey,
    bool skipNullItems = true,
    SpotifyErrorDomain errorDomain = SpotifyErrorDomain.general,
  }) {
    final pageJson = extractPagingObject(json, envelopeKey: envelopeKey);
    final items = parsePagingItems<T>(
      pageJson['items'],
      itemFromJson: itemFromJson,
      skipNullItems: skipNullItems,
    );

    final dynamic rawCursors = pageJson['cursors'];
    final cursors = rawCursors is Map<String, dynamic>
        ? SpotifyCursors.fromJson(rawCursors)
        : null;

    final effectiveFetcher =
        fetchPage ??
        (client == null
            ? null
            : (uri) => SpotifyCursorPage.fetch<T>(
                client: client,
                uri: uri,
                itemFromJson: itemFromJson,
                envelopeKey: envelopeKey,
                skipNullItems: skipNullItems,
                errorDomain: errorDomain,
              ));

    return SpotifyCursorPage<T>(
      items: items,
      limit: parseOptionalInt(pageJson['limit']) ?? items.length,
      cursors: cursors,
      total: parseOptionalInt(pageJson['total']),
      href: parseOptionalUri(pageJson['href']),
      nextUri: parseOptionalUri(pageJson['next']),
      fetchPage: effectiveFetcher,
    );
  }

  /// Fetches and parses a [SpotifyCursorPage] from [uri] using [client],
  /// binding the returned page so [next], [pages], and [all] fetch subsequent
  /// pages through the same [client].
  static Future<SpotifyCursorPage<T>> fetch<T>({
    required http.Client client,
    required Uri uri,
    required T Function(Map<String, dynamic> json) itemFromJson,
    String? envelopeKey,
    bool skipNullItems = true,
    SpotifyErrorDomain errorDomain = SpotifyErrorDomain.general,
  }) async {
    final json = await fetchJsonObject(
      client: client,
      uri: uri,
      domain: errorDomain,
    );
    return SpotifyCursorPage<T>.fromJson(
      json,
      itemFromJson: itemFromJson,
      client: client,
      envelopeKey: envelopeKey,
      skipNullItems: skipNullItems,
      errorDomain: errorDomain,
    );
  }

  /// Unmodifiable list of items in this page.
  final List<T> items;

  /// Maximum number of items requested for this page.
  final int limit;

  /// Cursors returned by Spotify for navigating subsequent items, if present.
  final SpotifyCursors? cursors;

  /// Total number of items available, if reported by the endpoint.
  final int? total;

  /// Link to the Spotify Web API endpoint returning this full page, if any.
  final Uri? href;

  /// Link to the next page of items, or `null` if this is the last page.
  final Uri? nextUri;

  final SpotifyPageFetcher<SpotifyCursorPage<T>>? _fetchPage;

  /// Whether another page of items is available via [next].
  bool get hasNext => nextUri != null;

  /// Whether [items] contains no elements.
  bool get isEmpty => items.isEmpty;

  /// Whether [items] contains at least one element.
  bool get isNotEmpty => items.isNotEmpty;

  /// Fetches the next page of items, or returns `null` when [hasNext] is
  /// `false`.
  ///
  /// Throws a [StateError] if neither a bound page fetcher nor an explicit
  /// [fetchPage] callback was provided.
  Future<SpotifyCursorPage<T>?> next({
    SpotifyPageFetcher<SpotifyCursorPage<T>>? fetchPage,
  }) async {
    final target = nextUri;
    if (target == null) {
      return null;
    }
    final fetcher = fetchPage ?? _fetchPage;
    if (fetcher == null) {
      throw StateError(
        'Cannot fetch next SpotifyCursorPage: no fetchPage callback or '
        'http.Client was provided.',
      );
    }
    return await fetcher(target);
  }

  /// Lazily yields this page followed by each subsequent page until [hasNext]
  /// is `false`.
  ///
  /// Guards against repeated `next` URIs to prevent infinite pagination loops.
  Stream<SpotifyCursorPage<T>> pages({
    SpotifyPageFetcher<SpotifyCursorPage<T>>? fetchPage,
  }) async* {
    final visited = <Uri>{?href};
    SpotifyCursorPage<T>? current = this;

    while (current != null) {
      yield current;
      final nextTarget = current.nextUri;
      if (nextTarget == null || !visited.add(nextTarget)) {
        break;
      }
      current = await current.next(fetchPage: fetchPage);
    }
  }

  /// Lazily yields every item from this page and all subsequent pages.
  ///
  /// Stops fetching additional pages immediately if the consumer cancels the
  /// stream (for example with `.take(n)`).
  Stream<T> all({SpotifyPageFetcher<SpotifyCursorPage<T>>? fetchPage}) async* {
    await for (final page in pages(fetchPage: fetchPage)) {
      for (final item in page.items) {
        yield item;
      }
    }
  }
}
