/// Pure-Dart, WASM-compatible Spotify Web API HTTP transport, pagination
/// helpers, and Personal-tier OpenAPI 3.0 client (`SpotifyPersonalWebApi`).
///
/// For KYB-approved Business-tier endpoints (all 70 paths), import
/// `package:spotify_sdk_web_api/business.dart`.
///
/// For tree-shakeable Web/WASM integrations that only need playback or library
/// endpoints, import `package:spotify_sdk_web_api/player.dart` and/or
/// `package:spotify_sdk_web_api/library.dart`.
library;

export 'package:spotify_sdk_web_api/personal.dart';
