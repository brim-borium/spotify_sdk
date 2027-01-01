import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spotify_sdk/spotify_sdk.dart';
import 'package:spotify_sdk_example/controllers/spotify_controller.dart';
import 'package:spotify_sdk_example/widgets/connection_status_card.dart';
import 'package:spotify_sdk_example/widgets/content_browser_card.dart';
import 'package:spotify_sdk_example/widgets/library_card.dart';
import 'package:spotify_sdk_example/widgets/log_console_sheet.dart';

class _FakeController extends SpotifyController {
  ConnectionStatus? _status;
  SpotifyToken? _fakeToken;
  PlayerState? _fakePlayerState;
  List<ContentItem> _items = const [];
  bool _canGoBack = false;
  String? _title;
  bool wentBack = false;
  bool clearedAuth = false;

  @override
  SpotifyToken? get token => _fakeToken;

  @override
  bool get hasPkceSession => _fakeToken != null;

  @override
  PlayerState? get lastPlayerState => _fakePlayerState;

  @override
  ConnectionStatus? get lastConnectionStatus => _status;

  @override
  SpotifyConnectionState get connectionState =>
      _status?.state ?? SpotifyConnectionState.disconnected;

  @override
  bool get isConnected => connectionState == SpotifyConnectionState.connected;

  @override
  List<ContentItem> get contentItems => _items;

  @override
  bool get canNavigateContentBack => _canGoBack;

  @override
  String? get currentContentTitle => _title;

  void setStatus(ConnectionStatus status) {
    _status = status;
    notifyListeners();
  }

  void setToken(SpotifyToken? token) {
    _fakeToken = token;
    notifyListeners();
  }

  void setPlayerState(PlayerState? state) {
    _fakePlayerState = state;
    notifyListeners();
  }

  @override
  Future<bool> clearAuth() async {
    clearedAuth = true;
    _fakeToken = null;
    notifyListeners();
    return true;
  }

  void setContent({
    required String title,
    required List<ContentItem> items,
    bool canGoBack = false,
  }) {
    _title = title;
    _items = items;
    _canGoBack = canGoBack;
    notifyListeners();
  }

  @override
  void navigateContentBack() {
    wentBack = true;
    _canGoBack = false;
    notifyListeners();
  }
}

void main() {
  testWidgets(
    'ConnectionStatusCard renders all 4 SpotifyConnectionState phases',
    (tester) async {
      final controller = _FakeController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ConnectionStatusCard(controller: controller),
            ),
          ),
        ),
      );

      expect(find.text('Disconnected'), findsOneWidget);

      controller.setStatus(
        const ConnectionStatus(
          'Connecting...',
          '',
          '',
          connected: false,
          state: SpotifyConnectionState.connecting,
        ),
      );
      await tester.pump();
      expect(find.text('Connecting'), findsOneWidget);

      controller.setStatus(
        const ConnectionStatus(
          'Reconnecting...',
          '',
          '',
          connected: false,
          state: SpotifyConnectionState.reconnecting,
          reconnectAttempt: 2,
        ),
      );
      await tester.pump();
      expect(find.text('Reconnecting (#2)'), findsOneWidget);

      controller.setStatus(
        const ConnectionStatus('Connected', '', '', connected: true),
      );
      await tester.pump();
      expect(find.text('Connected'), findsOneWidget);
    },
  );

  testWidgets('LogConsoleSheet updates live when logs are cleared', (
    tester,
  ) async {
    final controller = _FakeController();
    addTearDown(controller.dispose);
    controller.log('First log entry');

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: LogConsoleSheet(controller: controller)),
      ),
    );

    expect(find.text('First log entry'), findsOneWidget);

    await tester.tap(find.byTooltip('Clear logs'));
    await tester.pump();

    expect(find.text('First log entry'), findsNothing);
    expect(find.text('No SDK logs recorded yet.'), findsOneWidget);
  });

  testWidgets('ContentBrowserCard shows breadcrumb title and Back button', (
    tester,
  ) async {
    final controller = _FakeController()
      ..setContent(
        title: 'Workout Mix',
        canGoBack: true,
        items: const [
          ContentItem(
            id: '1',
            uri: 'spotify:track:1',
            imageUri: ImageUri('spotify:image:1'),
            title: 'Track One',
            subtitle: 'Artist One',
            playable: true,
            hasChildren: false,
          ),
        ],
      );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ContentBrowserCard(controller: controller),
          ),
        ),
      ),
    );

    expect(find.text('Viewing: Workout Mix (1 item)'), findsOneWidget);
    expect(find.text('Track One'), findsOneWidget);

    await tester.tap(find.text('Back'));
    await tester.pump();
    expect(controller.wentBack, isTrue);
  });

  testWidgets('LibraryCard does not overflow on narrow phone width with '
      'Use Playing button visible', (tester) async {
    final controller = _FakeController()
      ..setStatus(const ConnectionStatus('Connected', '', '', connected: true))
      ..setPlayerState(
        PlayerState(
          Track(
            Album('Album', 'spotify:album:1'),
            Artist('Artist', 'spotify:artist:1'),
            [Artist('Artist', 'spotify:artist:1')],
            180000,
            const ImageUri('spotify:image:1'),
            'Track',
            'spotify:track:65xvfgI2nNrOYHhGUzw9XP',
            null,
            isEpisode: false,
            isPodcast: false,
          ),
          1,
          0,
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
        ),
      );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 375,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: LibraryCard(controller: controller),
            ),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('Use Playing'), findsOneWidget);
  });

  testWidgets('ConnectionStatusCard shows PKCE status and disables Refresh / '
      'Clear Auth until authorized', (tester) async {
    final controller = _FakeController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ConnectionStatusCard(controller: controller),
          ),
        ),
      ),
    );

    expect(find.textContaining('PKCE auth: Not authorized'), findsOneWidget);
    final clearBtnDisabled = tester.widget<OutlinedButton>(
      find.ancestor(
        of: find.text('Clear Auth'),
        matching: find.byType(OutlinedButton),
      ),
    );
    expect(clearBtnDisabled.onPressed, isNull);

    controller.setToken(
      const SpotifyToken(
        clientId: 'cid',
        accessToken: 'tok_123',
        refreshToken: 'ref_123',
        expiry: 4102444800,
      ),
    );
    await tester.pump();

    expect(find.text('PKCE auth: Authorized'), findsOneWidget);
    await tester.tap(find.text('Clear Auth'));
    await tester.pump();
    expect(controller.clearedAuth, isTrue);
    expect(find.textContaining('PKCE auth: Not authorized'), findsOneWidget);
  });
}
