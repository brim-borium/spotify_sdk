import 'package:spotify_sdk_web_api/src/pagination/spotify_cursor_page.dart';

/// Pure-Dart interface implemented by generated Spotify offset-based paging
/// DTOs (for example `PagingSavedTrackObject`, `PagingPlaylistTrackObject`,
/// `PagingTrackObject`, and `PagingPlaylistObject`).
///
/// Bridges generated paging models directly to `SpotifyPage.fromPagingObject`,
/// `SpotifyWebApiBase.paginate`, and `.paginate(client)` without pulling
/// generated DTOs into `package:spotify_sdk_web_api/transport.dart`.
abstract interface class SpotifyOffsetPagingObject<T> {
  /// Link to the Spotify Web API endpoint returning this page.
  String get href;

  /// Maximum number of items requested for this page.
  int get limit;

  /// URL to the next page of items, or `null` if none.
  String? get next;

  /// Zero-based index of the first item returned in this page.
  int get offset;

  /// URL to the previous page of items, or `null` if none.
  String? get previous;

  /// Total number of items available across all pages.
  int get total;

  /// Items contained in this page.
  List<T> get items;

  /// Deserializes a single item JSON map from a subsequent page into [T].
  T parseItem(Map<String, dynamic> json);
}

/// Pure-Dart interface implemented by generated Spotify cursor-based paging
/// DTOs (for example `CursorPagingPlayHistoryObject` and
/// `CursorPagingSimplifiedArtistObject`).
///
/// Bridges generated cursor paging models directly to
/// [SpotifyCursorPage.fromPagingObject], `SpotifyWebApiBase.paginateCursor`,
/// and `.paginate(client)` without pulling generated DTOs into
/// `package:spotify_sdk_web_api/transport.dart`.
abstract interface class SpotifyCursorPagingObject<T> {
  /// Link to the Spotify Web API endpoint returning this page, if present.
  String? get href;

  /// Maximum number of items requested for this page, if present.
  int? get limit;

  /// URL to the next page of items, or `null` if none.
  String? get next;

  /// Total number of items available, if reported by the endpoint.
  int? get total;

  /// Items contained in this page, if present.
  List<T>? get items;

  /// Cursor tokens (`after` / `before`) for navigating subsequent pages, if
  /// present.
  SpotifyCursors? get pagingCursors;

  /// Deserializes a single item JSON map from a subsequent page into [T].
  T parseItem(Map<String, dynamic> json);
}
