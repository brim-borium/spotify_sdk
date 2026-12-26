import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spotify_sdk_example/controllers/spotify_controller.dart';
import 'package:spotify_sdk_example/widgets/connect_controls_card.dart';

class _TestSpotifyController extends SpotifyController {
  double? _fakeVolume = 0.7;
  double? committedVolume;

  @override
  double? get volume => _fakeVolume;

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
}
