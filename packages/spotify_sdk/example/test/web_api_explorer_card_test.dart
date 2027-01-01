import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spotify_sdk_example/controllers/spotify_controller.dart';
import 'package:spotify_sdk_example/widgets/web_api_explorer_card.dart';
import 'package:spotify_sdk_web_api/spotify_sdk_web_api.dart';

class _FakeWebApiController extends SpotifyController {
  new({
    this.pkceAuthorized = true,
    this.remoteConnected = false,
    List<SimplifiedPlaylistObject> playlists = const [],
    this.playlistsTotal,
    this.hasMorePlaylists = false,
  }) : _playlists = List<SimplifiedPlaylistObject>.of(playlists),
       _hasLoadedPlaylists = playlists.isNotEmpty || playlistsTotal != null;

  final bool pkceAuthorized;
  final bool remoteConnected;
  PrivateUserObject? _profile;
  final List<SimplifiedPlaylistObject> _playlists;
  final int? playlistsTotal;
  bool hasMorePlaylists;
  bool _hasLoadedPlaylists;
  List<TrackObject> _searchTracks = const [];
  String? _lastSearchQuery;

  bool authorizeCalled = false;
  bool fetchProfileCalled = false;
  bool fetchPlaylistsCalled = false;
  bool loadMorePlaylistsCalled = false;
  String? searchedQuery;
  String? playedUri;
  String? queuedUri;

  @override
  bool get hasPkceSession => pkceAuthorized;

  @override
  bool get isConnected => remoteConnected;

  @override
  PrivateUserObject? get webApiProfile => _profile;

  @override
  List<SimplifiedPlaylistObject> get webApiPlaylists =>
      List.unmodifiable(_playlists);

  @override
  int? get webApiPlaylistsTotal => playlistsTotal;

  @override
  bool get hasMoreWebApiPlaylists => hasMorePlaylists;

  @override
  bool get hasLoadedWebApiPlaylists => _hasLoadedPlaylists;

  @override
  List<TrackObject> get webApiSearchTracks => _searchTracks;

  @override
  String? get lastWebApiSearchQuery => _lastSearchQuery;

  @override
  Future<String?> authorize() async {
    authorizeCalled = true;
    return 'mock_token';
  }

  @override
  Future<PrivateUserObject?> fetchWebApiProfile() async {
    fetchProfileCalled = true;
    _profile = const PrivateUserObject(id: 'user_1', displayName: 'Tobi');
    notifyListeners();
    return _profile;
  }

  @override
  Future<List<SimplifiedPlaylistObject>?> fetchWebApiPlaylists({
    int limit = 5,
  }) async {
    fetchPlaylistsCalled = true;
    _hasLoadedPlaylists = true;
    notifyListeners();
    return _playlists;
  }

  @override
  Future<List<SimplifiedPlaylistObject>?> loadMoreWebApiPlaylists() async {
    loadMorePlaylistsCalled = true;
    _playlists.add(
      const SimplifiedPlaylistObject(
        id: 'pl_2',
        name: 'Evening Chill',
        uri: 'spotify:playlist:pl_2',
      ),
    );
    hasMorePlaylists = false;
    notifyListeners();
    return _playlists;
  }

  @override
  Future<List<TrackObject>?> searchWebApiTracks(
    String query, {
    int limit = 5,
  }) async {
    searchedQuery = query;
    _lastSearchQuery = query;
    _searchTracks = const <TrackObject>[
      TrackObject(
        id: 'tr_1',
        name: 'Instant Crush',
        uri: 'spotify:track:tr_1',
        artists: <SimplifiedArtistObject>[
          SimplifiedArtistObject(name: 'Daft Punk'),
        ],
      ),
    ];
    notifyListeners();
    return _searchTracks;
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

void main() {
  testWidgets(
    'WebApiExplorerCard gates actions and offers Authorize CTA until PKCE '
    'session exists',
    (tester) async {
      final controller = _FakeWebApiController(pkceAuthorized: false);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: WebApiExplorerCard(controller: controller),
            ),
          ),
        ),
      );

      expect(
        find.textContaining('Authorize PKCE once to query Web API endpoints'),
        findsOneWidget,
      );

      final loadProfileBtn = tester.widget<OutlinedButton>(
        find.ancestor(
          of: find.text('Load Profile'),
          matching: find.byType(OutlinedButton),
        ),
      );
      expect(loadProfileBtn.onPressed, isNull);

      await tester.tap(find.widgetWithText(TextButton, 'Authorize'));
      await tester.pump();
      expect(controller.authorizeCalled, isTrue);
    },
  );

  testWidgets(
    'WebApiExplorerCard renders profile, paginates playlists, searches tracks, '
    'and triggers playback without overflow on narrow phone width',
    (tester) async {
      final controller = _FakeWebApiController(
        remoteConnected: true,
        playlists: const <SimplifiedPlaylistObject>[
          SimplifiedPlaylistObject(
            id: 'pl_1',
            name: 'Discover Weekly',
            uri: 'spotify:playlist:pl_1',
            owner: PlaylistOwnerObject(displayName: 'Spotify'),
            items: PlaylistTracksRefObject(total: 30),
          ),
        ],
        playlistsTotal: 2,
        hasMorePlaylists: true,
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 375,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: WebApiExplorerCard(controller: controller),
              ),
            ),
          ),
        ),
      );

      // Load Profile
      await tester.tap(find.text('Load Profile'));
      await tester.pump();
      expect(controller.fetchProfileCalled, isTrue);
      expect(find.text('Tobi'), findsOneWidget);
      expect(find.text('ID: user_1'), findsOneWidget);

      // Paginated Playlists & Load More
      expect(find.text('Playlists (1/2)'), findsOneWidget);
      expect(find.text('Discover Weekly'), findsOneWidget);
      await tester.tap(find.text('Load More'));
      await tester.pump();
      expect(controller.loadMorePlaylistsCalled, isTrue);
      expect(find.text('Playlists (2/2)'), findsOneWidget);
      expect(find.text('Evening Chill'), findsOneWidget);

      // Play playlist
      await tester.tap(find.byTooltip('Play playlist').first);
      await tester.pump();
      expect(controller.playedUri, 'spotify:playlist:pl_1');

      // Search tracks and queue/play
      final searchField = find.byType(TextField);
      await tester.ensureVisible(searchField);
      await tester.enterText(searchField, 'Daft Punk');
      final searchButton = find.widgetWithText(OutlinedButton, 'Search');
      await tester.ensureVisible(searchButton);
      await tester.tap(searchButton);
      await tester.pump();
      expect(controller.searchedQuery, 'Daft Punk');
      expect(find.text('Instant Crush'), findsOneWidget);
      expect(find.text('Daft Punk'), findsWidgets);

      final queueButton = find.byTooltip('Queue track');
      await tester.ensureVisible(queueButton);
      await tester.tap(queueButton);
      await tester.pump();
      expect(controller.queuedUri, 'spotify:track:tr_1');

      expect(tester.takeException(), isNull);
    },
  );
}
