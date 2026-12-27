/// Modular, tree-shakeable Spotify Library Web API entrypoint
/// (`/v1/me/library*`), exposing `LibraryApi` and `SpotifyWebApiHttpClient`
/// without pulling in catalog, playlist, or Business-only clients.
library;

import 'package:spotify_sdk_web_api/src/generated/personal/library/library_client.dart';

export 'package:spotify_sdk_web_api/src/generated/personal/http_request_options.dart';
export 'package:spotify_sdk_web_api/src/generated/personal/library/library_client.dart';
export 'package:spotify_sdk_web_api/transport.dart';

/// Modular Spotify Personal-tier Library API client (`/v1/me/library*`).
typedef LibraryApi = LibraryClient;
