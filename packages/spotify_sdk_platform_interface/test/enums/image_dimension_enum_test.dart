import 'package:flutter_test/flutter_test.dart';
import 'package:spotify_sdk_platform_interface/spotify_sdk_platform_interface.dart';

void main() {
  group('ImageDimension', () {
    test('exposes pixel values directly on enum', () {
      expect(ImageDimension.large.value, equals(720));
      expect(ImageDimension.medium.value, equals(480));
      expect(ImageDimension.small.value, equals(360));
      expect(ImageDimension.xSmall.value, equals(240));
      expect(ImageDimension.thumbnail.value, equals(144));
    });
  });
}
