import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spotify_sdk/spotify_sdk.dart';
import 'package:spotify_sdk_example/controllers/spotify_controller.dart';
import 'package:spotify_sdk_example/widgets/connection_status_card.dart';
import 'package:spotify_sdk_example/widgets/content_browser_card.dart';
import 'package:spotify_sdk_example/widgets/log_console_sheet.dart';

class _FakeController extends SpotifyController {
  ConnectionStatus? _status;
  List<ContentItem> _items = const [];
  bool _canGoBack = false;
  String? _title;
  bool wentBack = false;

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

      expect(find.text('DISCONNECTED'), findsOneWidget);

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
      expect(find.text('CONNECTING'), findsOneWidget);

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
      expect(find.text('RECONNECTING (#2)'), findsOneWidget);

      controller.setStatus(
        const ConnectionStatus('Connected', '', '', connected: true),
      );
      await tester.pump();
      expect(find.text('CONNECTED'), findsOneWidget);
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
}
