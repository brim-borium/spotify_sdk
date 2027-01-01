import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spotify_sdk/spotify_sdk.dart';
import 'package:spotify_sdk_example/controllers/spotify_controller.dart';
import 'package:spotify_sdk_example/controllers/web_api_controller.dart';
import 'package:spotify_sdk_example/screens/home_screen.dart';
import 'package:spotify_sdk_example/screens/web_api_tab.dart';
import 'package:spotify_sdk_example/theme/spotify_theme.dart';
import 'package:spotify_sdk_web_api/spotify_sdk_web_api.dart';

class _FakeWebApiController extends WebApiController {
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
  bool _selectedItemsFailed = false;
  bool failNextOpenPlaylist = false;

  final List<GetUsersTopArtistsAndTracksResponse200ItemsItem> _topItems = [];
  bool _hasLoadedTopItems = false;

  final List<PlayHistoryObject> _recentlyPlayed = [];
  bool _hasLoadedRecentlyPlayed = false;
  bool _hasMoreRecentlyPlayed = false;

  final List<SavedTrackObject> _savedTracks = [];
  bool _hasLoadedSavedTracks = false;
  final Map<String, bool> _savedByUri = {};

  String? toggledLibraryUri;
  bool loadedOlderRecentlyPlayed = false;

  @override
  PrivateUserObject? get profile => _profile;

  @override
  SearchTypeItem get searchType => _searchType;

  @override
  SearchResponse200? get searchResponse => _searchResponse;

  @override
  List<TrackObject> get searchTracks =>
      _searchResponse?.tracks?.items ?? const <TrackObject>[];

  @override
  List<SimplifiedAlbumObject> get searchAlbums =>
      _searchResponse?.albums?.items ?? const <SimplifiedAlbumObject>[];

  @override
  List<ArtistObject> get searchArtists =>
      _searchResponse?.artists?.items ?? const <ArtistObject>[];

  @override
  List<SimplifiedPlaylistObject> get searchPlaylists =>
      _searchResponse?.playlists?.items ?? const <SimplifiedPlaylistObject>[];

  @override
  String? get lastSearchQuery => _lastSearchQuery;

  @override
  List<SimplifiedPlaylistObject> get playlists => List.unmodifiable(_playlists);

  @override
  int? get playlistsTotal => _playlistsTotal;

  @override
  bool get hasMorePlaylists => _hasMorePlaylists;

  @override
  bool get hasLoadedPlaylists => _hasLoadedPlaylists;

  @override
  SimplifiedPlaylistObject? get selectedPlaylist => _selectedPlaylist;

  @override
  List<PlaylistTrackObject> get selectedPlaylistItems =>
      List.unmodifiable(_selectedItems);

  @override
  int? get selectedPlaylistItemsTotal => _selectedItems.length;

  @override
  bool get hasMoreSelectedPlaylistItems => false;

  @override
  bool get hasLoadedSelectedPlaylistItems => _hasLoadedSelectedItems;

  @override
  bool get selectedPlaylistItemsFailed => _selectedItemsFailed;

  @override
  List<GetUsersTopArtistsAndTracksResponse200ItemsItem> get topItems =>
      List.unmodifiable(_topItems);

  @override
  int? get topItemsTotal => _topItems.length;

  @override
  bool get hasMoreTopItems => false;

  @override
  bool get hasLoadedTopItems => _hasLoadedTopItems;

  @override
  List<PlayHistoryObject> get recentlyPlayed =>
      List.unmodifiable(_recentlyPlayed);

  @override
  bool get hasMoreRecentlyPlayed => _hasMoreRecentlyPlayed;

  @override
  bool get hasLoadedRecentlyPlayed => _hasLoadedRecentlyPlayed;

  @override
  List<SavedTrackObject> get savedTracks => List.unmodifiable(_savedTracks);

  @override
  int? get savedTracksTotal => _savedTracks.length;

  @override
  bool get hasMoreSavedTracks => false;

  @override
  bool get hasLoadedSavedTracks => _hasLoadedSavedTracks;

  @override
  bool? isUriSavedInLibrary(String uri) => _savedByUri[uri];

  @override
  Future<PrivateUserObject?> fetchProfile() async {
    _profile = const PrivateUserObject(id: 'tobi_42', displayName: 'Tobi');
    notifyListeners();
    return _profile;
  }

  @override
  Future<SearchResponse200?> search(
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
  Future<List<SimplifiedPlaylistObject>?> fetchPlaylists({
    int limit = 10,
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
  Future<List<SimplifiedPlaylistObject>?> loadMorePlaylists() async {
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
  Future<List<PlaylistTrackObject>?> openPlaylist(
    SimplifiedPlaylistObject playlist, {
    int limit = 10,
  }) async {
    _selectedPlaylist = playlist;
    if (failNextOpenPlaylist) {
      failNextOpenPlaylist = false;
      _selectedItems.clear();
      _hasLoadedSelectedItems = false;
      _selectedItemsFailed = true;
      notifyListeners();
      return null;
    }
    _selectedItemsFailed = false;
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
  void closePlaylist() {
    _selectedPlaylist = null;
    _selectedItems.clear();
    _hasLoadedSelectedItems = false;
    _selectedItemsFailed = false;
    notifyListeners();
  }

  @override
  Future<List<GetUsersTopArtistsAndTracksResponse200ItemsItem>?> fetchTopItems({
    GetUsersTopArtistsAndTracksType? type,
    TopItemsTimeRange? timeRange,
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
  Future<List<PlayHistoryObject>?> fetchRecentlyPlayed({int limit = 10}) async {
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
  Future<List<PlayHistoryObject>?> loadMoreRecentlyPlayed() async {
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
  Future<List<SavedTrackObject>?> fetchSavedTracks({int limit = 10}) async {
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
  Future<bool?> toggleLibrarySaved(String uri) async {
    toggledLibraryUri = uri;
    final next = !(_savedByUri[uri] ?? false);
    _savedByUri[uri] = next;
    notifyListeners();
    return next;
  }
}

class _FakeWorkbenchController extends SpotifyController {
  new({
    required _FakeWebApiController super.webApiController,
    this.pkceAuthorized = true,
    this.remoteConnected = false,
    PlayerState? playerState,
  }) : _fakePlayerState = playerState;

  final bool pkceAuthorized;
  final bool remoteConnected;
  final PlayerState? _fakePlayerState;

  bool authorizeCalled = false;
  String? playedUri;
  String? queuedUri;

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
  Future<String?> authorize() async {
    authorizeCalled = true;
    return 'mock_token';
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
    final webApi = _FakeWebApiController();
    final controller = _FakeWorkbenchController(
      webApiController: webApi,
      pkceAuthorized: false,
    );
    addTearDown(() {
      controller.dispose();
      webApi.dispose();
    });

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
    'WebApiTab covers profile, multi-type search, playlists drill-down with '
    'retry on error, top items, cursor-paginated history, and library toggles',
    (tester) async {
      final webApi = _FakeWebApiController()..failNextOpenPlaylist = true;
      final controller = _FakeWorkbenchController(
        webApiController: webApi,
        remoteConnected: true,
      );
      addTearDown(() {
        controller.dispose();
        webApi.dispose();
      });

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
      expect(webApi.toggledLibraryUri, 'spotify:track:tr_1');

      await tester.tap(find.text('Albums'));
      await tester.pump();
      expect(find.text('Random Access Memories'), findsOneWidget);

      // Playlists offset pagination + drill-down failure retry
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
      expect(find.text('Retry'), findsOneWidget);

      await tester.tap(find.text('Retry'));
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
      expect(webApi.loadedOlderRecentlyPlayed, isTrue);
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
      final webApi = _FakeWebApiController();
      final controller = _FakeWorkbenchController(
        webApiController: webApi,
        remoteConnected: true,
        playerState: _samplePlayerState(),
      );
      addTearDown(() {
        controller.dispose();
        webApi.dispose();
      });

      // Compact mobile viewport -> NavigationBar + MiniPlayerBar on Web API tab
      tester.view.physicalSize = const Size(400, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: SpotifyTheme.lightTheme,
          home: HomeScreen(
            controller: controller,
            initialTab: WorkbenchTab.webApi,
          ),
        ),
      );

      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);
      expect(find.text('Aerodynamic'), findsOneWidget);

      // Tapping mini-player jumps to Playback tab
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
