/// Modular, tree-shakeable Spotify Player & Connect Web API entrypoint
/// (`/v1/me/player/*`), exposing `PlayerApi`, Player models, and
/// `SpotifyWebApiHttpClient` without pulling in catalog, playlist, or
/// Business-only clients.
library;

import 'package:spotify_sdk_web_api/src/generated/personal/player/player_client.dart';

export 'package:spotify_sdk_web_api/src/generated/personal/albums/models/currently_playing_context_object_item.dart';
export 'package:spotify_sdk_web_api/src/generated/personal/albums/models/external_url_object.dart';
export 'package:spotify_sdk_web_api/src/generated/personal/http_request_options.dart';
export 'package:spotify_sdk_web_api/src/generated/personal/player/models/context_object.dart';
export 'package:spotify_sdk_web_api/src/generated/personal/player/models/currently_playing_context_object.dart';
export 'package:spotify_sdk_web_api/src/generated/personal/player/models/currently_playing_context_object_actions.dart';
export 'package:spotify_sdk_web_api/src/generated/personal/player/models/currently_playing_item_object.dart';
export 'package:spotify_sdk_web_api/src/generated/personal/player/models/cursor_paging_play_history_object.dart';
export 'package:spotify_sdk_web_api/src/generated/personal/player/models/device_object.dart';
export 'package:spotify_sdk_web_api/src/generated/personal/player/models/disallows_object.dart';
export 'package:spotify_sdk_web_api/src/generated/personal/player/models/get_a_users_available_devices_response200.dart';
export 'package:spotify_sdk_web_api/src/generated/personal/player/models/play_history_object.dart';
export 'package:spotify_sdk_web_api/src/generated/personal/player/models/queue_object.dart';
export 'package:spotify_sdk_web_api/src/generated/personal/player/models/start_a_users_playback_request.dart';
export 'package:spotify_sdk_web_api/src/generated/personal/player/models/transfer_a_users_playback_request.dart';
export 'package:spotify_sdk_web_api/src/generated/personal/player/player_client.dart';
export 'package:spotify_sdk_web_api/src/generated/personal/users/models/cursor_object.dart';
export 'package:spotify_sdk_web_api/transport.dart';

/// Modular Spotify Personal-tier Player & Connect API client
/// (`/v1/me/player/*`).
typedef PlayerApi = PlayerClient;
