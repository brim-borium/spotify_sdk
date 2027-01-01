import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:spotify_sdk/spotify_sdk.dart';
import 'package:spotify_sdk_example/models/status_log_entry.dart';
import 'package:spotify_sdk_web_api/spotify_sdk_web_api.dart';

/// Time window supported by `GET /v1/me/top/{type}`.
enum TopItemsTimeRange {
  /// Approximately last 4 weeks.
  shortTerm('short_term', '4 weeks'),

  /// Approximately last 6 months.
  mediumTerm('medium_term', '6 months'),

  /// Calculated from several years of data.
  longTerm('long_term', 'All time');

  new(this.apiValue, this.label);

  /// Query value sent to Spotify's `time_range` parameter.
  final String apiValue;

  /// Human-readable label shown in the UI.
  final String label;
}

/// Callback for recording informational/success Web API log entries.
typedef WebApiLogCallback = void Function(
  String message, {
  String? detail,
  LogSeverity severity,
});

/// Callback for routing [SpotifyException] errors into the host error banner
/// and log console.
typedef WebApiSpotifyErrorCallback = void Function(
  String actionName,
  SpotifyException error,
);

class _OffsetPagedState<P, T> {
  SpotifyPage<P>? _page;
  final List<T> items = <T>[];
  bool hasLoaded = false;
  int? _totalOverride;

  int? get total => _totalOverride ?? _page?.total;

  bool get hasNext => _page?.hasNext ?? false;

  void setFirstPage(SpotifyPage<P> page, Iterable<T> mappedItems) {
    _page = page;
    _totalOverride = null;
    items
      ..clear()
      ..addAll(mappedItems);
    hasLoaded = true;
  }

  Future<List<T>?> loadNext(
    Iterable<T> Function(List<P> rawItems) mapItems,
  ) async {
    final currentPage = _page;
    if (currentPage == null || !currentPage.hasNext) {
      return null;
    }
    final nextPage = await currentPage.next();
    if (nextPage == null) {
      return const <Never>[];
    }
    _page = nextPage;
    final added = mapItems(nextPage.items).toList();
    items.addAll(added);
    return added;
  }

  void adjustTotal(int delta) {
    final current = total;
    if (current == null) {
      return;
    }
    final next = current + delta;
    _totalOverride = next < 0 ? 0 : next;
  }

  void clear() {
    _page = null;
    _totalOverride = null;
    items.clear();
    hasLoaded = false;
  }
}

class _CursorPagedState<T> {
  SpotifyCursorPage<T>? _page;
  final List<T> items = <T>[];
  bool hasLoaded = false;

  bool get hasNext => _page?.hasNext ?? false;

  void setFirstPage(SpotifyCursorPage<T> page) {
    _page = page;
    items
      ..clear()
      ..addAll(page.items);
    hasLoaded = true;
  }

  Future<List<T>?> loadNext() async {
    final currentPage = _page;
    if (currentPage == null || !currentPage.hasNext) {
      return null;
    }
    final nextPage = await currentPage.next();
    if (nextPage == null) {
      return const <Never>[];
    }
    _page = nextPage;
    final added = List<T>.of(nextPage.items);
    items.addAll(added);
    return added;
  }

  void clear() {
    _page = null;
    items.clear();
    hasLoaded = false;
  }
}

/// Focused state controller for the Personal-tier `spotify_sdk_web_api`
/// playground, sharing `SpotifySdk.accessTokenProvider` by default.
class WebApiController extends ChangeNotifier {
  /// Creates a [WebApiController].
  ///
  /// Supply [api] to inject a custom [SpotifyPersonalWebApi] (for example in
  /// unit tests); otherwise creates one backed by
  /// [SpotifySdk.accessTokenProvider].
  new({SpotifyPersonalWebApi? api, this._onLog, this._onSpotifyError})
    : _api =
          api ??
          SpotifyPersonalWebApi(tokenProvider: SpotifySdk.accessTokenProvider),
      _ownsApi = api == null;

  final SpotifyPersonalWebApi _api;
  final bool _ownsApi;
  final WebApiLogCallback? _onLog;
  final WebApiSpotifyErrorCallback? _onSpotifyError;

  bool _isDisposed = false;
  bool _isLoading = false;

  PrivateUserObject? _profile;

  SearchTypeItem _searchType = SearchTypeItem.track;
  SearchResponse200? _searchResponse;
  String? _lastSearchQuery;

  final _OffsetPagedState<SimplifiedPlaylistObject, SimplifiedPlaylistObject>
  _playlists = _OffsetPagedState();

  SimplifiedPlaylistObject? _selectedPlaylist;
  final _OffsetPagedState<PlaylistTrackObject?, PlaylistTrackObject>
  _selectedPlaylistItems = _OffsetPagedState();
  bool _selectedPlaylistItemsFailed = false;

  GetUsersTopArtistsAndTracksType _topItemsType =
      GetUsersTopArtistsAndTracksType.tracks;
  TopItemsTimeRange _topItemsTimeRange = TopItemsTimeRange.shortTerm;
  final _OffsetPagedState<
    GetUsersTopArtistsAndTracksResponse200ItemsItem,
    GetUsersTopArtistsAndTracksResponse200ItemsItem
  >
  _topItems = _OffsetPagedState();

  final _CursorPagedState<PlayHistoryObject> _recentlyPlayed =
      _CursorPagedState();

  final _OffsetPagedState<SavedTrackObject, SavedTrackObject> _savedTracks =
      _OffsetPagedState();

  final Map<String, bool> _librarySavedByUri = <String, bool>{};

  /// Whether a `SpotifyPersonalWebApi` request is currently in flight.
  bool get isLoading => _isLoading;

  /// Current user's profile fetched via `SpotifyPersonalWebApi.users`.
  PrivateUserObject? get profile => _profile;

  /// Active catalog search filter (`track`, `album`, `artist`, `playlist`).
  SearchTypeItem get searchType => _searchType;

  /// Latest full `SpotifyPersonalWebApi.search` response, if any.
  SearchResponse200? get searchResponse => _searchResponse;

  /// Tracks returned by the latest catalog search.
  List<TrackObject> get searchTracks =>
      _searchResponse?.tracks?.items ?? const <TrackObject>[];

  /// Albums returned by the latest catalog search.
  List<SimplifiedAlbumObject> get searchAlbums =>
      _searchResponse?.albums?.items ?? const <SimplifiedAlbumObject>[];

  /// Artists returned by the latest catalog search.
  List<ArtistObject> get searchArtists =>
      _searchResponse?.artists?.items ?? const <ArtistObject>[];

  /// Playlists returned by the latest catalog search.
  List<SimplifiedPlaylistObject> get searchPlaylists =>
      _searchResponse?.playlists?.items ?? const <SimplifiedPlaylistObject>[];

  /// Query string used for the latest completed catalog search, if any.
  String? get lastSearchQuery => _lastSearchQuery;

  /// Playlists loaded via `SpotifyPersonalWebApi.playlists` + `api.paginate`.
  List<SimplifiedPlaylistObject> get playlists =>
      List.unmodifiable(_playlists.items);

  /// Total playlist count reported by Spotify.
  int? get playlistsTotal => _playlists.total;

  /// Whether another page of playlists is available.
  bool get hasMorePlaylists => _playlists.hasNext;

  /// Whether [fetchPlaylists] has completed at least once.
  bool get hasLoadedPlaylists => _playlists.hasLoaded;

  /// Currently opened playlist in the drill-down view, if any.
  SimplifiedPlaylistObject? get selectedPlaylist => _selectedPlaylist;

  /// Items loaded for [selectedPlaylist].
  List<PlaylistTrackObject> get selectedPlaylistItems =>
      List.unmodifiable(_selectedPlaylistItems.items);

  /// Total item count for [selectedPlaylist].
  int? get selectedPlaylistItemsTotal => _selectedPlaylistItems.total;

  /// Whether another page of items exists for [selectedPlaylist].
  bool get hasMoreSelectedPlaylistItems => _selectedPlaylistItems.hasNext;

  /// Whether [openPlaylist] has loaded items for the active playlist.
  bool get hasLoadedSelectedPlaylistItems => _selectedPlaylistItems.hasLoaded;

  /// Whether the most recent [openPlaylist] attempt failed.
  bool get selectedPlaylistItemsFailed => _selectedPlaylistItemsFailed;

  /// Active top-items type (`tracks` or `artists`).
  GetUsersTopArtistsAndTracksType get topItemsType => _topItemsType;

  /// Active top-items time range.
  TopItemsTimeRange get topItemsTimeRange => _topItemsTimeRange;

  /// Top tracks or artists loaded via `SpotifyPersonalWebApi.users`.
  List<GetUsersTopArtistsAndTracksResponse200ItemsItem> get topItems =>
      List.unmodifiable(_topItems.items);

  /// Total count for the current top-items paging sequence.
  int? get topItemsTotal => _topItems.total;

  /// Whether another page of top items is available.
  bool get hasMoreTopItems => _topItems.hasNext;

  /// Whether [fetchTopItems] has completed at least once.
  bool get hasLoadedTopItems => _topItems.hasLoaded;

  /// Play history loaded via `SpotifyPersonalWebApi.player.getRecentlyPlayed`
  /// and `api.paginateCursor(...)`.
  List<PlayHistoryObject> get recentlyPlayed =>
      List.unmodifiable(_recentlyPlayed.items);

  /// Whether another cursor page of recently played tracks is available.
  bool get hasMoreRecentlyPlayed => _recentlyPlayed.hasNext;

  /// Whether [fetchRecentlyPlayed] has completed at least once.
  bool get hasLoadedRecentlyPlayed => _recentlyPlayed.hasLoaded;

  /// Saved tracks loaded via `SpotifyPersonalWebApi.tracks.getUsersSavedTracks`
  /// and `api.paginate(...)`.
  List<SavedTrackObject> get savedTracks =>
      List.unmodifiable(_savedTracks.items);

  /// Total count of saved tracks (adjusted locally when items are unsaved).
  int? get savedTracksTotal => _savedTracks.total;

  /// Whether another page of saved tracks is available.
  bool get hasMoreSavedTracks => _savedTracks.hasNext;

  /// Whether [fetchSavedTracks] has completed at least once.
  bool get hasLoadedSavedTracks => _savedTracks.hasLoaded;

  /// Returns whether [uri] is currently known to be saved in the user's
  /// library (`null` if not yet checked).
  bool? isUriSavedInLibrary(String uri) => _librarySavedByUri[uri];

  void _safeNotify() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  void _log(
    String message, {
    String? detail,
    LogSeverity severity = LogSeverity.info,
  }) {
    _onLog?.call(message, detail: detail, severity: severity);
  }

  Future<T?> _runGuarded<T>(
    String actionName,
    Future<T?> Function() call, {
    bool trackLoading = true,
    FutureOr<void> Function(T? result)? onSuccess,
    VoidCallback? onError,
  }) async {
    if (trackLoading) {
      _isLoading = true;
      _safeNotify();
    }
    try {
      final result = await call();
      if (!_isDisposed && onSuccess != null) {
        await onSuccess(result);
      }
      return result;
    } on SpotifyException catch (e) {
      onError?.call();
      _onSpotifyError?.call(actionName, e);
      return null;
    } on Exception catch (e) {
      onError?.call();
      _log(
        'Unexpected error $actionName',
        detail: '$e',
        severity: LogSeverity.error,
      );
      return null;
    } finally {
      if (trackLoading) {
        _isLoading = false;
        _safeNotify();
      }
    }
  }

  /// Fetches the current user's profile via `SpotifyPersonalWebApi.users`.
  Future<PrivateUserObject?> fetchProfile() async {
    return await _runGuarded(
      'fetching Web API profile',
      () => _api.users.getCurrentUsersProfile(),
      onSuccess: (loaded) {
        if (loaded != null) {
          _profile = loaded;
          final name = loaded.displayName ?? loaded.id ?? 'unknown';
          _log(
            'Loaded Web API profile: $name',
            detail: loaded.id != null ? 'id: ${loaded.id}' : null,
            severity: LogSeverity.success,
          );
          _safeNotify();
        }
      },
    );
  }

  /// Fetches the first page of the current user's playlists via
  /// `SpotifyPersonalWebApi.playlists` and binds it to `api.paginate(...)`.
  Future<List<SimplifiedPlaylistObject>?> fetchPlaylists({
    int limit = 10,
  }) async {
    return await _runGuarded(
      'fetching Web API playlists',
      () async {
        final firstPage = await _api.playlists.getAListOfCurrentUsersPlaylists(
          limit: limit,
        );
        final page = _api.paginate(firstPage);
        _playlists.setFirstPage(page, page.items);
        return playlists;
      },
      onSuccess: (loaded) {
        if (loaded != null) {
          _log(
            'Loaded ${loaded.length}/${_playlists.total ?? 0} playlist(s) '
            'via SpotifyPersonalWebApi',
            severity: LogSeverity.success,
          );
          _safeNotify();
        }
      },
    );
  }

  /// Loads the next offset page of playlists via `SpotifyPage.next()`.
  Future<List<SimplifiedPlaylistObject>?> loadMorePlaylists() async {
    if (!_playlists.hasNext) {
      return null;
    }
    return await _runGuarded(
      'loading next playlist page',
      () async {
        await _playlists.loadNext((raw) => raw);
        return playlists;
      },
      onSuccess: (loaded) {
        if (loaded != null) {
          _log(
            'Loaded ${loaded.length}/${_playlists.total ?? 0} playlist(s) '
            'via SpotifyPage.next()',
            severity: LogSeverity.success,
          );
          _safeNotify();
        }
      },
    );
  }

  /// Opens [playlist] and loads its first page of items via
  /// `SpotifyPersonalWebApi.playlists.getPlaylistsItems` + `api.paginate(...)`.
  Future<List<PlaylistTrackObject>?> openPlaylist(
    SimplifiedPlaylistObject playlist, {
    int limit = 10,
  }) async {
    final playlistId = playlist.id;
    if (playlistId == null || playlistId.isEmpty) {
      return null;
    }
    _selectedPlaylist = playlist;
    _selectedPlaylistItems.clear();
    _selectedPlaylistItemsFailed = false;
    _safeNotify();

    return await _runGuarded(
      'fetching playlist items',
      () async {
        final firstPage = await _api.playlists.getPlaylistsItems(
          playlistId: playlistId,
          limit: limit,
        );
        final page = _api.paginate(firstPage);
        final items = page.items.whereType<PlaylistTrackObject>().toList();
        _selectedPlaylistItems.setFirstPage(page, items);
        return selectedPlaylistItems;
      },
      onError: () {
        _selectedPlaylistItemsFailed = true;
        _safeNotify();
      },
      onSuccess: (items) {
        if (items != null) {
          _log(
            'Loaded ${items.length}/${_selectedPlaylistItems.total ?? 0} '
            'item(s) in "${playlist.name ?? playlistId}"',
            severity: LogSeverity.success,
          );
          _scheduleLibraryContainsCheck(_extractPlaylistItemUris(items));
          _safeNotify();
        }
      },
    );
  }

  /// Loads the next offset page of items for [selectedPlaylist] via
  /// `SpotifyPage.next()`.
  Future<List<PlaylistTrackObject>?> loadMoreSelectedPlaylistItems() async {
    if (!_selectedPlaylistItems.hasNext) {
      return null;
    }
    return await _runGuarded(
      'loading next playlist items page',
      () async {
        final added = await _selectedPlaylistItems.loadNext(
          (raw) => raw.whereType<PlaylistTrackObject>(),
        );
        if (added != null && added.isNotEmpty) {
          _scheduleLibraryContainsCheck(_extractPlaylistItemUris(added));
        }
        return selectedPlaylistItems;
      },
      onSuccess: (items) {
        if (items != null) {
          _log(
            'Loaded ${items.length}/${_selectedPlaylistItems.total ?? 0} '
            'playlist item(s) via SpotifyPage.next()',
            severity: LogSeverity.success,
          );
          _safeNotify();
        }
      },
    );
  }

  /// Closes the playlist drill-down and returns to the playlists list.
  void closePlaylist() {
    _selectedPlaylist = null;
    _selectedPlaylistItems.clear();
    _selectedPlaylistItemsFailed = false;
    _safeNotify();
  }

  /// Searches Spotify's catalog via `SpotifyPersonalWebApi.search`.
  ///
  /// Commits [type], [query], and results atomically on success so switching
  /// filters never flashes an empty state or desyncs on failure.
  Future<SearchResponse200?> search(
    String query, {
    SearchTypeItem? type,
    int limit = 10,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    final requestedType = type ?? _searchType;
    return await _runGuarded(
      'searching Spotify catalog',
      () => _api.search.search(
        q: trimmed,
        type: <SearchTypeItem>[requestedType],
        limit: limit,
      ),
      onSuccess: (response) {
        if (response == null) {
          return;
        }
        _searchType = requestedType;
        _lastSearchQuery = trimmed;
        _searchResponse = response;
        final count = switch (requestedType) {
          SearchTypeItem.album => response.albums?.items.length ?? 0,
          SearchTypeItem.artist => response.artists?.items.length ?? 0,
          SearchTypeItem.playlist => response.playlists?.items.length ?? 0,
          _ => response.tracks?.items.length ?? 0,
        };
        _log(
          'Found $count ${requestedType.toJson()}(s) for "$trimmed"',
          severity: LogSeverity.success,
        );
        if (requestedType == SearchTypeItem.track) {
          _scheduleLibraryContainsCheck(
            searchTracks.map((track) => track.uri).whereType<String>(),
          );
        } else if (requestedType == SearchTypeItem.album) {
          _scheduleLibraryContainsCheck(
            searchAlbums.map((album) => album.uri).whereType<String>(),
          );
        }
        _safeNotify();
      },
    );
  }

  /// Fetches the user's top tracks or artists via
  /// `SpotifyPersonalWebApi.users.getUsersTopArtistsAndTracks` +
  /// `api.paginate(...)`.
  Future<List<GetUsersTopArtistsAndTracksResponse200ItemsItem>?> fetchTopItems({
    GetUsersTopArtistsAndTracksType? type,
    TopItemsTimeRange? timeRange,
    int limit = 10,
  }) async {
    final requestedType = type ?? _topItemsType;
    final requestedRange = timeRange ?? _topItemsTimeRange;
    return await _runGuarded(
      'fetching top ${requestedType.toJson()}',
      () async {
        final firstPage = await _api.users.getUsersTopArtistsAndTracks(
          type: requestedType,
          timeRange: requestedRange.apiValue,
          limit: limit,
        );
        final page = _api.paginate(firstPage);
        _topItemsType = requestedType;
        _topItemsTimeRange = requestedRange;
        _topItems.setFirstPage(page, page.items);
        return topItems;
      },
      onSuccess: (items) {
        if (items != null) {
          _log(
            'Loaded ${items.length}/${_topItems.total ?? 0} top '
            '${requestedType.toJson()} (${requestedRange.apiValue})',
            severity: LogSeverity.success,
          );
          _scheduleLibraryContainsCheck(
            items
                .whereType<TrackObject>()
                .map((track) => track.uri)
                .whereType<String>(),
          );
          _safeNotify();
        }
      },
    );
  }

  /// Loads the next offset page of top items via `SpotifyPage.next()`.
  Future<List<GetUsersTopArtistsAndTracksResponse200ItemsItem>?>
  loadMoreTopItems() async {
    if (!_topItems.hasNext) {
      return null;
    }
    return await _runGuarded(
      'loading more top items',
      () async {
        final added = await _topItems.loadNext((raw) => raw);
        if (added != null && added.isNotEmpty) {
          _scheduleLibraryContainsCheck(
            added
                .whereType<TrackObject>()
                .map((track) => track.uri)
                .whereType<String>(),
          );
        }
        return topItems;
      },
      onSuccess: (items) {
        if (items != null) {
          _log(
            'Loaded ${items.length}/${_topItems.total ?? 0} top items via '
            'SpotifyPage.next()',
            severity: LogSeverity.success,
          );
          _safeNotify();
        }
      },
    );
  }

  /// Fetches recently played tracks via
  /// `SpotifyPersonalWebApi.player.getRecentlyPlayed` +
  /// `api.paginateCursor(...)`.
  Future<List<PlayHistoryObject>?> fetchRecentlyPlayed({int limit = 10}) async {
    return await _runGuarded(
      'fetching recently played tracks',
      () async {
        final firstPage = await _api.player.getRecentlyPlayed(limit: limit);
        final cursorPage = _api.paginateCursor(firstPage);
        _recentlyPlayed.setFirstPage(cursorPage);
        return recentlyPlayed;
      },
      onSuccess: (items) {
        if (items != null) {
          _log(
            'Loaded ${items.length} recently played track(s) via '
            'api.paginateCursor',
            severity: LogSeverity.success,
          );
          _scheduleLibraryContainsCheck(
            items.map((entry) => entry.track?.uri).whereType<String>(),
          );
          _safeNotify();
        }
      },
    );
  }

  /// Loads the next cursor page of recently played tracks via
  /// `SpotifyCursorPage.next()`.
  Future<List<PlayHistoryObject>?> loadMoreRecentlyPlayed() async {
    if (!_recentlyPlayed.hasNext) {
      return null;
    }
    return await _runGuarded(
      'loading older recently played tracks',
      () async {
        final added = await _recentlyPlayed.loadNext();
        if (added != null && added.isNotEmpty) {
          _scheduleLibraryContainsCheck(
            added.map((entry) => entry.track?.uri).whereType<String>(),
          );
        }
        return recentlyPlayed;
      },
      onSuccess: (items) {
        if (items != null) {
          _log(
            'Loaded ${items.length} recently played track(s) via '
            'SpotifyCursorPage.next()',
            severity: LogSeverity.success,
          );
          _safeNotify();
        }
      },
    );
  }

  /// Fetches the user's saved tracks via
  /// `SpotifyPersonalWebApi.tracks.getUsersSavedTracks` + `api.paginate(...)`.
  Future<List<SavedTrackObject>?> fetchSavedTracks({int limit = 10}) async {
    return await _runGuarded(
      'fetching saved tracks',
      () async {
        final firstPage = await _api.tracks.getUsersSavedTracks(limit: limit);
        final page = _api.paginate(firstPage);
        _savedTracks.setFirstPage(page, page.items);
        for (final saved in page.items) {
          final uri = saved.track?.uri;
          if (uri != null && uri.isNotEmpty) {
            _librarySavedByUri[uri] = true;
          }
        }
        return savedTracks;
      },
      onSuccess: (items) {
        if (items != null) {
          _log(
            'Loaded ${items.length}/${_savedTracks.total ?? 0} saved track(s)',
            severity: LogSeverity.success,
          );
          _safeNotify();
        }
      },
    );
  }

  /// Loads the next offset page of saved tracks via `SpotifyPage.next()`.
  Future<List<SavedTrackObject>?> loadMoreSavedTracks() async {
    if (!_savedTracks.hasNext) {
      return null;
    }
    return await _runGuarded(
      'loading more saved tracks',
      () async {
        final added = await _savedTracks.loadNext((raw) => raw);
        if (added != null) {
          for (final saved in added) {
            final uri = saved.track?.uri;
            if (uri != null && uri.isNotEmpty) {
              _librarySavedByUri[uri] = true;
            }
          }
        }
        return savedTracks;
      },
      onSuccess: (items) {
        if (items != null) {
          _log(
            'Loaded ${items.length}/${_savedTracks.total ?? 0} saved track(s) '
            'via SpotifyPage.next()',
            severity: LogSeverity.success,
          );
          _safeNotify();
        }
      },
    );
  }

  /// Checks whether [uris] are saved via the unified Personal library endpoint
  /// `GET /v1/me/library/contains`.
  Future<void> checkLibraryContains(Iterable<String> uris) async {
    final batch = uris.where((u) => u.isNotEmpty).toSet().take(40).toList();
    if (batch.isEmpty) {
      return;
    }
    await _runGuarded(
      'checking library status',
      () => _api.library.checkLibraryContains(uris: batch.join(',')),
      trackLoading: false,
      onSuccess: (flags) {
        if (flags == null) {
          return;
        }
        for (var i = 0; i < batch.length && i < flags.length; i++) {
          _librarySavedByUri[batch[i]] = flags[i];
        }
        _safeNotify();
      },
    );
  }

  /// Saves or removes [uri] via the unified Personal library endpoint
  /// `PUT`/`DELETE /v1/me/library`.
  Future<bool?> toggleLibrarySaved(String uri) async {
    final trimmed = uri.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    final currentlySaved = _librarySavedByUri[trimmed] ?? false;
    return await _runGuarded(
      currentlySaved ? 'removing item from library' : 'saving item to library',
      () async {
        if (currentlySaved) {
          await _api.library.removeLibraryItems(uris: trimmed);
          _librarySavedByUri[trimmed] = false;
          final beforeCount = _savedTracks.items.length;
          _savedTracks.items.removeWhere(
            (saved) => saved.track?.uri == trimmed,
          );
          final removed = beforeCount - _savedTracks.items.length;
          if (removed > 0) {
            _savedTracks.adjustTotal(-removed);
          }
          return false;
        }
        await _api.library.saveLibraryItems(uris: trimmed);
        _librarySavedByUri[trimmed] = true;
        return true;
      },
      onSuccess: (saved) {
        if (saved != null) {
          _log(
            saved
                ? 'Saved $trimmed via PUT /v1/me/library'
                : 'Removed $trimmed via DELETE /v1/me/library',
            severity: LogSeverity.success,
          );
          _safeNotify();
        }
      },
    );
  }

  /// Clears all cached Web API state (called when signing out of PKCE auth).
  void clear() {
    _profile = null;
    _searchResponse = null;
    _lastSearchQuery = null;
    _playlists.clear();
    _selectedPlaylist = null;
    _selectedPlaylistItems.clear();
    _selectedPlaylistItemsFailed = false;
    _topItems.clear();
    _recentlyPlayed.clear();
    _savedTracks.clear();
    _librarySavedByUri.clear();
    _safeNotify();
  }

  void _scheduleLibraryContainsCheck(Iterable<String> uris) {
    final list = uris.where((u) => u.isNotEmpty).toList();
    if (list.isNotEmpty) {
      unawaited(checkLibraryContains(list));
    }
  }

  static Iterable<String> _extractPlaylistItemUris(
    Iterable<PlaylistTrackObject> entries,
  ) sync* {
    for (final entry in entries) {
      final uri = switch (entry.item) {
        PlaylistCatalogTrackObject(:final uri) => uri,
        EpisodeObject(:final uri) => uri,
        _ => null,
      };
      if (uri != null && uri.isNotEmpty) {
        yield uri;
      }
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    if (_ownsApi) {
      _api.close();
    }
    super.dispose();
  }
}
