import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:spotify_sdk_platform_interface/logging/logger.dart';
import 'package:spotify_sdk_platform_interface/spotify_sdk_platform_interface.dart';

/// Fetches Spotify artwork bytes from `https://i.scdn.co/image/...` or an
/// explicit HTTP(S) URL, matching Web behavior.
Future<Uint8List?> fetchDesktopArtworkImage({
  required http.Client httpClient,
  required ImageUri imageUri,
  required Logger logger,
}) async {
  final rawUri = imageUri.raw.trim();
  if (rawUri.isEmpty) {
    return null;
  }

  final String imageUrl;
  if (rawUri.startsWith('http://') || rawUri.startsWith('https://')) {
    imageUrl = rawUri;
  } else if (rawUri.startsWith('spotify:image:')) {
    final imageHash = rawUri.split(':').last;
    if (imageHash.isEmpty) {
      return null;
    }
    imageUrl = 'https://i.scdn.co/image/$imageHash';
  } else {
    imageUrl = 'https://i.scdn.co/image/$rawUri';
  }

  try {
    final response = await httpClient.get(Uri.parse(imageUrl));
    if (response.statusCode == 200) {
      return response.bodyBytes;
    }
    return null;
  } on Object catch (e) {
    logger.e('Failed to fetch Spotify artwork image: $e');
    return null;
  }
}
