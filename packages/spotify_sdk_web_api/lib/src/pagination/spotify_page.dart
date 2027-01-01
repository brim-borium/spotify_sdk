import 'package:http/http.dart' as http;
import 'package:spotify_sdk_auth/exceptions.dart';
import 'package:spotify_sdk_web_api/src/pagination/pagination_helpers.dart';
import 'package:spotify_sdk_web_api/src/pagination/spotify_paging_object.dart';

export 'package:spotify_sdk_web_api/src/pagination/pagination_helpers.dart'
    show SpotifyPageFetcher;

/// Generic offset-based paging container matching Spotify Web API paging
/// objects (`href`, `limit`, `next`, `offset`, `previous`, `total`, `items`).
///
/// Use [next] to fetch the next page on demand, [pages] to iterate page by
/// page, or [all] to lazily stream every item across all remaining pages.
class SpotifyPage<T> {
  /// Creates a [SpotifyPage].
  new({
    required List<T> items,
    required this.limit,
    required this.offset,
    required this.total,
    this.href,
    this.nextUri,
    this.previousUri,
    this._fetchPage,
  }) : items = List<T>.unmodifiable(items);

  /// Parses a Spotify offset-based paging JSON payload into a [SpotifyPage].
  ///
  /// Pass [envelopeKey] when the paging object is nested under a top-level key
  /// (for example `'tracks'` in `/v1/search` responses). Supply either
  /// [client] or [fetchPage] to enable [next], [previous], [pages], and [all].
  ///
  /// When [skipNullItems] is `true` (default), `null` entries in Spotify's
  /// `items` array (such as unavailable playlist tracks) are skipped rather
  /// than throwing a [FormatException].
  factory fromJson(
    Map<String, dynamic> json, {
    required T Function(Map<String, dynamic> json) itemFromJson,
    http.Client? client,
    SpotifyPageFetcher<SpotifyPage<T>>? fetchPage,
    String? envelopeKey,
    bool skipNullItems = true,
    SpotifyErrorDomain? errorDomain,
  }) => _fromJsonInternal<T>(
    json,
    itemFromJson: itemFromJson,
    client: client,
    fetchPage: fetchPage,
    envelopeKey: envelopeKey,
    autoUnwrapEnvelope: false,
    skipNullItems: skipNullItems,
    errorDomain: errorDomain,
  );

  /// Wraps a generated Spotify offset-based paging DTO (such as
  /// `PagingSavedTrackObject` or `PagingPlaylistTrackObject`) into a
  /// traversable [SpotifyPage] without hand-crafting URLs or JSON parsers.
  ///
  /// Supply either [client] (typically `api.httpClient` or a
  /// `SpotifyWebApiHttpClient`) or [fetchPage] to enable [next], [previous],
  /// [pages], and lazy [all] traversal.
  ///
  /// When [envelopeKey] is omitted, direct paging payloads are decoded from
  /// the response root and single-key enveloped responses (such as
  /// `categories`, `albums`, `playlists`, or `tracks` from search/browse
  /// endpoints) are unwrapped automatically.
  factory fromPagingObject(
    SpotifyOffsetPagingObject<T> pagingObject, {
    http.Client? client,
    SpotifyPageFetcher<SpotifyPage<T>>? fetchPage,
    String? envelopeKey,
    bool skipNullItems = true,
    SpotifyErrorDomain? errorDomain,
  }) {
    final autoUnwrap = envelopeKey == null;
    final effectiveFetcher = resolvePageFetcher<SpotifyPage<T>>(
      client: client,
      fetchPage: fetchPage,
      fetchWithClient: (httpClient, uri) => _fetchInternal<T>(
        client: httpClient,
        uri: uri,
        itemFromJson: pagingObject.parseItem,
        envelopeKey: envelopeKey,
        autoUnwrapEnvelope: autoUnwrap,
        skipNullItems: skipNullItems,
        errorDomain: errorDomain,
      ),
    );

    return SpotifyPage<T>(
      items: pagingObject.items,
      limit: pagingObject.limit,
      offset: pagingObject.offset,
      total: pagingObject.total,
      href: parseOptionalUri(pagingObject.href),
      nextUri: parseOptionalUri(pagingObject.next),
      previousUri: parseOptionalUri(pagingObject.previous),
      fetchPage: effectiveFetcher,
    );
  }

  /// Fetches and parses a [SpotifyPage] from [uri] using [client], binding the
  /// returned page so [next], [previous], [pages], and [all] fetch subsequent
  /// pages through the same [client].
  static Future<SpotifyPage<T>> fetch<T>({
    required http.Client client,
    required Uri uri,
    required T Function(Map<String, dynamic> json) itemFromJson,
    String? envelopeKey,
    bool skipNullItems = true,
    SpotifyErrorDomain? errorDomain,
  }) => _fetchInternal<T>(
    client: client,
    uri: uri,
    itemFromJson: itemFromJson,
    envelopeKey: envelopeKey,
    autoUnwrapEnvelope: false,
    skipNullItems: skipNullItems,
    errorDomain: errorDomain,
  );

  static Future<SpotifyPage<T>> _fetchInternal<T>({
    required http.Client client,
    required Uri uri,
    required T Function(Map<String, dynamic> json) itemFromJson,
    required String? envelopeKey,
    required bool autoUnwrapEnvelope,
    required bool skipNullItems,
    required SpotifyErrorDomain? errorDomain,
  }) async {
    final json = await fetchJsonObject(
      client: client,
      uri: uri,
      domain: errorDomain,
    );
    return _fromJsonInternal<T>(
      json,
      itemFromJson: itemFromJson,
      client: client,
      fetchPage: null,
      envelopeKey: envelopeKey,
      autoUnwrapEnvelope: autoUnwrapEnvelope,
      skipNullItems: skipNullItems,
      errorDomain: errorDomain,
    );
  }

  static SpotifyPage<T> _fromJsonInternal<T>(
    Map<String, dynamic> json, {
    required T Function(Map<String, dynamic> json) itemFromJson,
    required http.Client? client,
    required SpotifyPageFetcher<SpotifyPage<T>>? fetchPage,
    required String? envelopeKey,
    required bool autoUnwrapEnvelope,
    required bool skipNullItems,
    required SpotifyErrorDomain? errorDomain,
  }) {
    final pageJson = extractPagingObject(
      json,
      envelopeKey: envelopeKey,
      autoUnwrapEnvelope: autoUnwrapEnvelope,
    );
    final items = parsePagingItems<T>(
      pageJson['items'],
      itemFromJson: itemFromJson,
      skipNullItems: skipNullItems,
    );

    final effectiveFetcher = resolvePageFetcher<SpotifyPage<T>>(
      client: client,
      fetchPage: fetchPage,
      fetchWithClient: (httpClient, uri) => _fetchInternal<T>(
        client: httpClient,
        uri: uri,
        itemFromJson: itemFromJson,
        envelopeKey: envelopeKey,
        autoUnwrapEnvelope: autoUnwrapEnvelope,
        skipNullItems: skipNullItems,
        errorDomain: errorDomain,
      ),
    );

    return SpotifyPage<T>(
      items: items,
      limit: parseOptionalInt(pageJson['limit']) ?? items.length,
      offset: parseOptionalInt(pageJson['offset']) ?? 0,
      total: parseOptionalInt(pageJson['total']) ?? items.length,
      href: parseOptionalUri(pageJson['href']),
      nextUri: parseOptionalUri(pageJson['next']),
      previousUri: parseOptionalUri(pageJson['previous']),
      fetchPage: effectiveFetcher,
    );
  }

  /// Unmodifiable list of items in this page.
  final List<T> items;

  /// Maximum number of items requested for this page.
  final int limit;

  /// Zero-based index of the first item returned in this page.
  final int offset;

  /// Total number of items available across all pages.
  final int total;

  /// Link to the Spotify Web API endpoint returning this full page, if any.
  final Uri? href;

  /// Link to the next page of items, or `null` if this is the last page.
  final Uri? nextUri;

  /// Link to the previous page of items, or `null` if this is the first page.
  final Uri? previousUri;

  final SpotifyPageFetcher<SpotifyPage<T>>? _fetchPage;

  /// Whether another page of items is available via [next].
  bool get hasNext => nextUri != null;

  /// Whether a preceding page of items is available via [previous].
  bool get hasPrevious => previousUri != null;

  /// Whether [items] contains no elements.
  bool get isEmpty => items.isEmpty;

  /// Whether [items] contains at least one element.
  bool get isNotEmpty => items.isNotEmpty;

  /// Fetches the next page of items, or returns `null` when [hasNext] is
  /// `false`.
  ///
  /// Throws a [StateError] if no page fetcher or [http.Client] was bound.
  Future<SpotifyPage<T>?> next() => fetchRelativePage<SpotifyPage<T>>(
    target: nextUri,
    fetcher: _fetchPage,
    direction: 'next',
    typeName: 'SpotifyPage',
  );

  /// Fetches the previous page of items, or returns `null` when [hasPrevious]
  /// is `false`.
  ///
  /// Throws a [StateError] if no page fetcher or [http.Client] was bound.
  Future<SpotifyPage<T>?> previous() => fetchRelativePage<SpotifyPage<T>>(
    target: previousUri,
    fetcher: _fetchPage,
    direction: 'previous',
    typeName: 'SpotifyPage',
  );

  /// Lazily yields this page followed by each subsequent page until [hasNext]
  /// is `false`.
  ///
  /// Guards against repeated `next` URIs to prevent infinite pagination loops.
  Stream<SpotifyPage<T>> pages() => streamPages<SpotifyPage<T>>(
    initial: this,
    hrefOf: (page) => page.href,
    nextUriOf: (page) => page.nextUri,
    fetchNext: (page) => page.next(),
  );

  /// Lazily yields every item from this page and all subsequent pages.
  ///
  /// Stops fetching additional pages immediately if the consumer cancels the
  /// stream (for example with `.take(n)`).
  Stream<T> all() => streamAllPageItems<T, SpotifyPage<T>>(
    pages: pages(),
    itemsOf: (page) => page.items,
  );
}

/// Convenience extension binding any generated offset-based Spotify paging DTO
/// to an [http.Client] as a traversable [SpotifyPage].
extension SpotifyOffsetPagingObjectPagination<T>
    on SpotifyOffsetPagingObject<T> {
  /// Wraps this paging DTO into a [SpotifyPage] backed by [client] so callers
  /// can call `.next()`, `.previous()`, `.pages()`, or lazy `.all()`.
  SpotifyPage<T> paginate(
    http.Client client, {
    String? envelopeKey,
    bool skipNullItems = true,
    SpotifyErrorDomain? errorDomain,
  }) => SpotifyPage<T>.fromPagingObject(
    this,
    client: client,
    envelopeKey: envelopeKey,
    skipNullItems: skipNullItems,
    errorDomain: errorDomain,
  );
}
