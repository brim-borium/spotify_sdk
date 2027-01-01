import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spotify_sdk/spotify_sdk.dart';
import 'package:spotify_sdk_example/controllers/spotify_controller.dart';
import 'package:spotify_sdk_example/screens/home_screen.dart';
import 'package:spotify_sdk_example/screens/web_api_tab.dart';
import 'package:spotify_sdk_example/theme/spotify_theme.dart';
import 'package:spotify_sdk_web_api/spotify_sdk_web_api.dart';

class _FakeWorkbenchController extends SpotifyController {
  new({
    this.pkceAuthorized = true,
    this.remoteConnected = false,
    PlayerState? playerState,
  }) : _fakePlayerState = playerState;

  final bool pkceAuthorized;
  final bool remoteConnected;
  final PlayerState? _fakePlayerState;

  PrivateUserObject? _profile;
  SearchTypeItem _searchType = SearchTypeItem.track;
  SearchResponse200? _searchResponse;
  String? _lastSearchQuery;

  final List<SimplifiedPlaylistObject> _playlists = [];
  bool _hasLoadedPlaylists = false;
  bool _hasMorePlaylists = false;
  int? _playlistsTotal;

  SimplifiedPlaylistObject? _selectedPlaylist;
  final List<PlaylistTrackObject> _selectedItems = [];
  bool _hasLoadedSelectedItems = false;

  final List<GetUsersTopArtistsAndTracksResponse200ItemsItem> _topItems = [];
  bool _hasLoadedTopItems = false;

  final List<PlayHistoryObject> _recentlyPlayed = [];
  bool _hasLoadedRecentlyPlayed = false;
  bool _hasMoreRecentlyPlayed = false;

  final List<SavedTrackObject> _savedTracks = [];
  bool _hasLoadedSavedTracks = false;
  final Map<String, bool> _savedByUri = {};

  bool authorizeCalled = false;
  String? playedUri;
  String? queuedUri;
  String? toggledLibraryUri;
  bool loadedOlderRecentlyPlayed = false;

  @override
  bool get isEnvConfigured => true;

  @override
  bool get hasPkceSession => pkceAuthorized;

  @override
  bool get isConnected => remoteConnected;

  @override
  SpotifyConnectionState get connectionState => remoteConnected
      ? SpotifyConnectionState.connected
      : SpotifyConnectionState.disconnected;

  @override
  PlayerState? get lastPlayerState => _fakePlayerState;

  @override
  PrivateUserObject? get webApiProfile => _profile;

  @override
  SearchTypeItem get webApiSearchType => _searchType;

  @override
  SearchResponse200? get webApiSearchResponse => _searchResponse;

  @override
  List<TrackObject> get webApiSearchTracks =>
      _searchResponse?.tracks?.items ?? const <TrackObject>[];

  @override
  List<SimplifiedAlbumObject> get webApiSearchAlbums =>
      _searchResponse?.albums?.items ?? const <SimplifiedAlbumObject>[];

  @override
  List<ArtistObject> get webApiSearchArtists =>
      _searchResponse?.artists?.items ?? const <ArtistObject>[];

  @override
  List<SimplifiedPlaylistObject> get webApiSearchPlaylists =>
      _searchResponse?.playlists?.items ?? const <SimplifiedPlaylistObject>[];

  @override
  String? get lastWebApiSearchQuery => _lastSearchQuery;

  @override
  List<SimplifiedPlaylistObject> get webApiPlaylists =>
      List.unmodifiable(_playlists);

  @override
  int? get webApiPlaylistsTotal => _playlistsTotal;

  @override
  bool get hasMoreWebApiPlaylists => _hasMorePlaylists;

  @override
  bool get hasLoadedWebApiPlaylists => _hasLoadedPlaylists;

  @override
  SimplifiedPlaylistObject? get selectedWebApiPlaylist => _selectedPlaylist;

  @override
  List<PlaylistTrackObject> get selectedWebApiPlaylistItems =>
      List.unmodifiable(_selectedItems);

  @override
  int? get selectedWebApiPlaylistItemsTotal => _selectedItems.length;

  @override
  bool get hasMoreSelectedWebApiPlaylistItems => false;

  @override
  bool get hasLoadedSelectedWebApiPlaylistItems => _hasLoadedSelectedItems;

  @override
  List<GetUsersTopArtistsAndTracksResponse200ItemsItem> get webApiTopItems =>
      List.unmodifiable(_topItems);

  @override
  int? get webApiTopItemsTotal => _topItems.length;

  @override
  bool get hasMoreWebApiTopItems => false;

  @override
  bool get hasLoadedWebApiTopItems => _hasLoadedTopItems;

  @override
  List<PlayHistoryObject> get webApiRecentlyPlayed =>
      List.unmodifiable(_recentlyPlayed);

  @override
  bool get hasMoreWebApiRecentlyPlayed => _hasMoreRecentlyPlayed;

  @override
  bool get hasLoadedWebApiRecentlyPlayed => _hasLoadedRecentlyPlayed;

  @override
  List<SavedTrackObject> get webApiSavedTracks =>
      List.unmodifiable(_savedTracks);

  @override
  int? get webApiSavedTracksTotal => _savedTracks.length;

  @override
  bool get hasMoreWebApiSavedTracks => false;

  @override
  bool get hasLoadedWebApiSavedTracks => _hasLoadedSavedTracks;

  @override
  bool? isUriSavedInWebApiLibrary(String uri) => _savedByUri[uri];

  @override
  Future<String?> authorize() async {
    authorizeCalled = true;
    return 'mock_token';
  }

  @override
  Future<PrivateUserObject?> fetchWebApiProfile() async {
    _profile = const PrivateUserObject(id: 'tobi_42', displayName: 'Tobi');
    notifyListeners();
    return _profile;
  }

  @override
  Future<SearchResponse200?> searchWebApi(
    String query, {
    SearchTypeItem? type,
    int limit = 10,
  }) async {
    _searchType = type ?? SearchTypeItem.track;
    _lastSearchQuery = query;
    _searchResponse = const SearchResponse200(
      tracks: PagingTrackObject(
        href: 'https://api.spotify.com/v1/search',
        limit: 10,
        next: null,
        offset: 0,
        previous: null,
        total: 1,
        items: <TrackObject>[
          TrackObject(
            id: 'tr_1',
            name: 'Instant Crush',
            uri: 'spotify:track:tr_1',
            artists: <SimplifiedArtistObject>[
              SimplifiedArtistObject(name: 'Daft Punk'),
            ],
          ),
        ],
      ),
      albums: PagingSimplifiedAlbumObject(
        href: 'https://api.spotify.com/v1/search',
        limit: 10,
        next: null,
        offset: 0,
        previous: null,
        total: 1,
        items: <SimplifiedAlbumObject>[
          SimplifiedAlbumObject(
            id: 'al_1',
            name: 'Random Access Memories',
            uri: 'spotify:album:al_1',
            releaseDate: '2013-05-17',
          ),
        ],
      ),
    );
    notifyListeners();
    return _searchResponse;
  }

  @override
  Future<List<SimplifiedPlaylistObject>?> fetchWebApiPlaylists({
    int limit = 5,
  }) async {
    _playlists
      ..clear()
      ..add(
        const SimplifiedPlaylistObject(
          id: 'pl_1',
          name: 'Roadtrip',
          uri: 'spotify:playlist:pl_1',
          owner: PlaylistOwnerObject(displayName: 'Tobi'),
          items: PlaylistTracksRefObject(total: 24),
        ),
      );
    _playlistsTotal = 2;
    _hasMorePlaylists = true;
    _hasLoadedPlaylists = true;
    notifyListeners();
    return _playlists;
  }

  @override
  Future<List<SimplifiedPlaylistObject>?> loadMoreWebApiPlaylists() async {
    _playlists.add(
      const SimplifiedPlaylistObject(
        id: 'pl_2',
        name: 'Afternoon Lounge',
        uri: 'spotify:playlist:pl_2',
      ),
    );
    _hasMorePlaylists = false;
    notifyListeners();
    return _playlists;
  }

  @override
  Future<List<PlaylistTrackObject>?> openWebApiPlaylist(
    SimplifiedPlaylistObject playlist, {
    int limit = 10,
  }) async {
    _selectedPlaylist = playlist;
    _selectedItems
      ..clear()
      ..add(
        const PlaylistTrackObject(
          item: PlaylistCatalogTrackObject(
            id: 'pt_1',
            name: 'Midnight City',
            uri: 'spotify:track:pt_1',
            artists: <SimplifiedArtistObject>[
              SimplifiedArtistObject(name: 'M83'),
            ],
          ),
        ),
      );
    _hasLoadedSelectedItems = true;
    notifyListeners();
    return _selectedItems;
  }

  @override
  void closeWebApiPlaylist() {
    _selectedPlaylist = null;
    _selectedItems.clear();
    _hasLoadedSelectedItems = false;
    notifyListeners();
  }

  @override
  Future<List<GetUsersTopArtistsAndTracksResponse200ItemsItem>?>
  fetchWebApiTopItems({
    GetUsersTopArtistsAndTracksType? type,
    String? timeRange,
    int limit = 10,
  }) async {
    _topItems
      ..clear()
      ..add(
        const TrackObject(
          id: 'top_1',
          name: 'Veridis Quo',
          uri: 'spotify:track:top_1',
          artists: <SimplifiedArtistObject>[
            SimplifiedArtistObject(name: 'Daft Punk'),
          ],
        ),
      );
    _hasLoadedTopItems = true;
    notifyListeners();
    return _topItems;
  }

  @override
  Future<List<PlayHistoryObject>?> fetchWebApiRecentlyPlayed({
    int limit = 10,
  }) async {
    _recentlyPlayed
      ..clear()
      ..add(
        PlayHistoryObject(
          playedAt: DateTime.utc(2027, 1, 1, 12),
          track: const TrackObject(
            id: 'rec_1',
            name: 'Get Lucky',
            uri: 'spotify:track:rec_1',
          ),
        ),
      );
    _hasLoadedRecentlyPlayed = true;
    _hasMoreRecentlyPlayed = true;
    notifyListeners();
    return _recentlyPlayed;
  }

  @override
  Future<List<PlayHistoryObject>?> loadMoreWebApiRecentlyPlayed() async {
    loadedOlderRecentlyPlayed = true;
    _recentlyPlayed.add(
      const PlayHistoryObject(
        track: TrackObject(
          id: 'rec_2',
          name: 'One More Time',
          uri: 'spotify:track:rec_2',
        ),
      ),
    );
    _hasMoreRecentlyPlayed = false;
    notifyListeners();
    return _recentlyPlayed;
  }

  @override
  Future<List<SavedTrackObject>?> fetchWebApiSavedTracks({
    int limit = 10,
  }) async {
    _savedTracks
      ..clear()
      ..add(
        SavedTrackObject(
          addedAt: DateTime.utc(2026, 12),
          track: const TrackObject(
            id: 'sav_1',
            name: 'Digital Love',
            uri: 'spotify:track:sav_1',
          ),
        ),
      );
    _savedByUri['spotify:track:sav_1'] = true;
    _hasLoadedSavedTracks = true;
    notifyListeners();
    return _savedTracks;
  }

  @override
  Future<bool?> toggleWebApiLibrarySaved(String uri) async {
    toggledLibraryUri = uri;
    final next = !(_savedByUri[uri] ?? false);
    _savedByUri[uri] = next;
    notifyListeners();
    return next;
  }

  @override
  Future<void> play({required String spotifyUri, bool asRadio = false}) async {
    playedUri = spotifyUri;
  }

  @override
  Future<void> queue({required String spotifyUri}) async {
    queuedUri = spotifyUri;
  }
}

PlayerState _samplePlayerState() => PlayerState(
  Track(
    Album('Discovery', 'spotify:album:1'),
    Artist('Daft Punk', 'spotify:artist:1'),
    [Artist('Daft Punk', 'spotify:artist:1')],
    240000,
    const ImageUri('spotify:image:1'),
    'Aerodynamic',
    'spotify:track:aero',
    null,
    isEpisode: false,
    isPodcast: false,
  ),
  1,
  30000,
  PlayerOptions(SpotifyRepeatMode.off, isShuffling: false),
  PlayerRestrictions(
    canSkipNext: true,
    canSkipPrevious: true,
    canRepeatTrack: true,
    canRepeatContext: true,
    canToggleShuffle: true,
    canSeek: true,
  ),
  isPaused: false,
);

void main() {
  testWidgets('WebApiTab shows single PKCE auth empty state until authorized', (
    tester,
  ) async {
    final controller = _FakeWorkbenchController(pkceAuthorized: false);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: SpotifyTheme.lightTheme,
        home: Scaffold(body: WebApiTab(controller: controller)),
      ),
    );

    expect(find.text('Web API playground'), findsOneWidget);
    await tester.tap(find.text('Authorize with PKCE'));
    await tester.pump();
    expect(controller.authorizeCalled, isTrue);
  });

  testWidgets(
    'WebApiTab covers profile, multi-type search, playlists drill-down, '
    'top items, cursor-paginated recent history, and unified library toggles',
    (tester) async {
      final controller = _FakeWorkbenchController(remoteConnected: true);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: SpotifyTheme.lightTheme,
          home: Scaffold(
            body: SizedBox(
              width: 390,
              child: WebApiTab(controller: controller),
            ),
          ),
        ),
      );

      // Profile header
      await tester.tap(find.text('Load profile'));
      await tester.pump();
      expect(find.text('Tobi'), findsOneWidget);

      // Search tracks + library heart toggle + album filter
      await tester.enterText(find.byType(TextField), 'Daft Punk');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Search'));
      await tester.pump();
      expect(find.text('Instant Crush'), findsOneWidget);

      await tester.tap(find.byTooltip('Save to library'));
      await tester.pump();
      expect(controller.toggledLibraryUri, 'spotify:track:tr_1');

      await tester.tap(find.text('Albums'));
      await tester.pump();
      expect(find.text('Random Access Memories'), findsOneWidget);

      // Playlists offset pagination + drill-down
      await tester.tap(find.text('Playlists').first);
      await tester.pump();
      await tester.tap(find.text('Load playlists'));
      await tester.pump();
      expect(find.text('Playlists (1 / 2)'), findsOneWidget);
      expect(find.text('Roadtrip'), findsOneWidget);

      await tester.tap(find.text('Load more'));
      await tester.pump();
      expect(find.text('Playlists (2 / 2)'), findsOneWidget);
      expect(find.text('Afternoon Lounge'), findsOneWidget);

      await tester.tap(find.text('Roadtrip'));
      await tester.pump();
      expect(find.text('Midnight City'), findsOneWidget);
      await tester.tap(find.text('Back'));
      await tester.pump();
      expect(find.text('Your playlists'), findsOneWidget);

      // Top & Recent (cursor pagination)
      await tester.tap(find.text('Top & Recent'));
      await tester.pump();
      await tester.tap(find.text('Load').first);
      await tester.pump();
      expect(find.text('Veridis Quo'), findsOneWidget);

      final loadRecentButton = find.text('Load').last;
      await tester.ensureVisible(loadRecentButton);
      await tester.pumpAndSettle();
      await tester.tap(loadRecentButton);
      await tester.pump();
      expect(find.text('Get Lucky'), findsOneWidget);

      final loadOlderButton = find.text('Load older');
      await tester.ensureVisible(loadOlderButton);
      await tester.pumpAndSettle();
      await tester.tap(loadOlderButton);
      await tester.pump();
      expect(controller.loadedOlderRecentlyPlayed, isTrue);
      expect(find.text('One More Time'), findsOneWidget);

      // Saved Library
      await tester.scrollUntilVisible(
        find.text('Saved Library'),
        -250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Saved Library'));
      await tester.pump();
      await tester.tap(find.text('Load saved'));
      await tester.pump();
      expect(find.text('Digital Love'), findsOneWidget);

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'HomeScreen switches between NavigationBar on mobile and NavigationRail on '
    'desktop and displays MiniPlayerBar on non-Playback tabs',
    (tester) async {
      final controller = _FakeWorkbenchController(
        remoteConnected: true,
        playerState: _samplePlayerState(),
      );
      addTearDown(controller.dispose);

      // Compact mobile viewport -> NavigationBar + MiniPlayerBar on Web API tab
      tester.view.physicalSize = const Size(400, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: SpotifyTheme.lightTheme,
          home: HomeScreen(controller: controller, initialTabIndex: 1),
        ),
      );

      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);
      expect(find.text('Aerodynamic'), findsOneWidget);

      // Tapping mini-player jumps to Playback tab (index 0)
      await tester.tap(find.text('Aerodynamic'));
      await tester.pump();
      expect(find.text('No Track Playing'), findsNothing);

      // Wide desktop/web viewport -> NavigationRail
      tester.view.physicalSize = const Size(1200, 844);
      await tester.pump();

      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);

      // Switch to Session tab via NavigationRail
      await tester.tap(find.text('Session'));
      await tester.pump();
      expect(find.text('Two independent sessions'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
