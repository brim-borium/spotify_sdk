import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spotify_sdk/spotify_sdk.dart';
import 'package:spotify_sdk_example/controllers/spotify_controller.dart';
import 'package:spotify_sdk_example/widgets/connect_controls_card.dart';

class _TestSpotifyController extends SpotifyController {
  new({this.pkceAuthorized = true, this.fakeDevices = const []});

  final bool pkceAuthorized;
  final List<SpotifyDevice> fakeDevices;
  double? _fakeVolume = 0.7;
  double? committedVolume;
  bool authorizeCalled = false;

  @override
  bool get hasPkceSession => pkceAuthorized;

  @override
  List<SpotifyDevice> get devices => fakeDevices;

  @override
  bool get hasFetchedDevices => fakeDevices.isNotEmpty;

  @override
  double? get volume => _fakeVolume;

  @override
  Future<String?> authorize() async {
    authorizeCalled = true;
    return 'mock_token';
  }

  @override
  Future<bool> setVolume(double volume, {String? deviceId}) async {
    committedVolume = volume;
    _fakeVolume = volume;
    notifyListeners();
    return true;
  }
}

void main() {
  testWidgets('ConnectControlsCard slider updates smoothly while dragging', (
    tester,
  ) async {
    final controller = _TestSpotifyController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ConnectControlsCard(controller: controller)),
      ),
    );

    expect(find.text('Volume (70%)'), findsOneWidget);

    final slider = tester.widget<Slider>(find.byType(Slider));
    expect(slider.value, closeTo(0.7, 0.001));

    // Simulate an in-progress drag while controller.volume is still 0.7.
    slider.onChanged!(0.25);
    await tester.pump();

    expect(find.text('Volume (25%)'), findsOneWidget);
    expect(
      tester.widget<Slider>(find.byType(Slider)).value,
      closeTo(0.25, 0.001),
    );
    expect(controller.committedVolume, isNull);

    // Commit drag end and verify controller.setVolume is called.
    slider.onChangeEnd!(0.25);
    await tester.pumpAndSettle();

    expect(controller.committedVolume, closeTo(0.25, 0.001));
    expect(find.text('Volume (25%)'), findsOneWidget);
  });

  testWidgets(
    'ConnectControlsCard gates mobile controls and offers Authorize CTA '
    'when PKCE session is missing',
    (tester) async {
      final controller = _TestSpotifyController(pkceAuthorized: false);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: ConnectControlsCard(controller: controller)),
        ),
      );

      final slider = tester.widget<Slider>(find.byType(Slider));
      expect(slider.onChanged, isNull);
      expect(slider.onChangeEnd, isNull);
      expect(
        find.text('Requires PKCE OAuth on mobile (separate from App Remote).'),
        findsOneWidget,
      );

      final authorizeButton = find.widgetWithText(TextButton, 'Authorize');
      expect(authorizeButton, findsOneWidget);
      await tester.tap(authorizeButton);
      await tester.pump();
      expect(controller.authorizeCalled, isTrue);
    },
  );

  testWidgets(
    'ConnectControlsCard disables volume slider and explains when active '
    'device does not support remote volume',
    (tester) async {
      final controller = _TestSpotifyController(
        fakeDevices: const [
          SpotifyDevice(
            id: 'phone_1',
            isActive: true,
            isPrivateSession: false,
            isRestricted: false,
            name: 'Pixel 10 Pro',
            type: 'Smartphone',
            volumePercent: 100,
          ),
        ],
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ConnectControlsCard(controller: controller),
            ),
          ),
        ),
      );

      final slider = tester.widget<Slider>(find.byType(Slider));
      expect(slider.onChanged, isNull);
      expect(slider.onChangeEnd, isNull);
      expect(
        find.textContaining('does not allow remote volume control'),
        findsOneWidget,
      );
      expect(find.textContaining('Volume locked'), findsOneWidget);
    },
  );
}
