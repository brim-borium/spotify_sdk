import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:logger/logger.dart';
import 'package:spotify_sdk/spotify_sdk.dart';
import 'package:spotify_sdk_example/models/status_log_entry.dart';
import 'package:spotify_sdk_web_api/spotify_sdk_web_api.dart';

/// State Controller that wraps [SpotifySdk] calls, stream providers, and the
/// first-party [SpotifyPersonalWebApi] client sharing
/// [SpotifySdk.accessTokenProvider].
class SpotifyController extends ChangeNotifier {
  /// Creates a [SpotifyController].
  ///
  /// Supply [webApi] to inject a custom [SpotifyPersonalWebApi] (for example in
  /// unit tests); otherwise creates one backed by
  /// [SpotifySdk.accessTokenProvider].
  new({SpotifyPersonalWebApi? webApi})
    : _webApi =
          webApi ??
          SpotifyPersonalWebApi(tokenProvider: SpotifySdk.accessTokenProvider),
      _ownsWebApi = webApi == null {
    _initConnectionLogging();
    _initPlayerStateListening();
  }

  final SpotifyPersonalWebApi _webApi;
  final bool _ownsWebApi;

  final Logger _logger = Logger(
    printer: PrettyPrinter(methodCount: 0, errorMethodCount: 2),
  );

  static const String _defaultScopes =
      'app-remote-control, streaming, user-read-email, user-read-private, '
      'user-read-playback-state, user-modify-playback-state, '
      'user-read-currently-playing, user-read-recently-played, user-top-read, '
      'user-library-read, user-library-modify, '
      'playlist-read-private, playlist-modify-public';

  // State Properties
  bool _isDisposed = false;
  bool _isLoading = false;
  bool _isConnected = false;
  bool _autoReconnectEnabled = true;
  bool _hasFetchedDevices = false;
  int _unreadErrorCount = 0;
  String? _lastErrorBanner;
  CrossfadeState? _crossfadeState;
  LibraryState? _lastLibraryState;
  Capabilities? _userCapabilities;
  SpotifyToken? _token;
  ConnectionStatus? _lastConnectionStatus;
  PlayerState? _lastPlayerState;
  List<SpotifyDevice> _devices = const [];
  double? _volume;
  PlaybackQueue? _playbackQueue;
  List<ContentItem> _contentItems = const [];
  final List<({String title, List<ContentItem> items})> _contentHistory = [];
  String? _currentContentTitle;
  bool _isWebApiLoading = false;
  PrivateUserObject? _webApiProfile;
  SpotifyPage<SimplifiedPlaylistObject>? _webApiPlaylistsPage;
  final List<SimplifiedPlaylistObject> _webApiPlaylists = [];
  bool _hasLoadedWebApiPlaylists = false;
  SimplifiedPlaylistObject? _selectedWebApiPlaylist;
  SpotifyPage<PlaylistTrackObject?>? _selectedWebApiPlaylistItemsPage;
  final List<PlaylistTrackObject> _selectedWebApiPlaylistItems = [];
  bool _hasLoadedSelectedWebApiPlaylistItems = false;
  SearchTypeItem _webApiSearchType = SearchTypeItem.track;
  SearchResponse200? _webApiSearchResponse;
  List<TrackObject> _webApiSearchTracks = const [];
  String? _lastWebApiSearchQuery;
  GetUsersTopArtistsAndTracksType _webApiTopItemsType =
      GetUsersTopArtistsAndTracksType.tracks;
  String _webApiTopItemsTimeRange = 'short_term';
  SpotifyPage<GetUsersTopArtistsAndTracksResponse200ItemsItem>?
  _webApiTopItemsPage;
  final List<GetUsersTopArtistsAndTracksResponse200ItemsItem> _webApiTopItems =
      [];
  bool _hasLoadedWebApiTopItems = false;
  SpotifyCursorPage<PlayHistoryObject>? _webApiRecentlyPlayedPage;
  final List<PlayHistoryObject> _webApiRecentlyPlayed = [];
  bool _hasLoadedWebApiRecentlyPlayed = false;
  SpotifyPage<SavedTrackObject>? _webApiSavedTracksPage;
  final List<SavedTrackObject> _webApiSavedTracks = [];
  bool _hasLoadedWebApiSavedTracks = false;
  final Map<String, bool> _webApiLibrarySavedByUri = {};
  final List<StatusLogEntry> _logs = [];

  StreamSubscription<ConnectionStatus>? _connectionSubscription;
  StreamSubscription<PlayerState>? _playerStateSubscription;

  // Cached Stream Singletons
  /// Stream of connection status updates.
  late final Stream<ConnectionStatus> connectionStatusStream =
      SpotifySdk.subscribeConnectionStatus().asBroadcastStream();

  /// Stream of player state updates.
  late final Stream<PlayerState> playerStateStream =
      SpotifySdk.subscribePlayerState().asBroadcastStream();

  // Getters
  /// Whether an async operation is currently executing.
  bool get isLoading => _isLoading;

  /// Whether Spotify Remote is connected.
  bool get isConnected => _isConnected;

  /// Resolved redirect URI for the active platform.
  ///
  /// Prefers `WEB_REDIRECT_URL` on Web and `MOBILE_REDIRECT_URL` on Android/iOS,
  /// falling back to `REDIRECT_URL`.
  String get resolvedRedirectUrl {
    const platformKey = kIsWeb ? 'WEB_REDIRECT_URL' : 'MOBILE_REDIRECT_URL';
    final platformValue = _envValue(platformKey);
    if (platformValue.isNotEmpty) {
      return platformValue;
    }
    return _envValue('REDIRECT_URL');
  }

  /// Whether `.env` credentials (`CLIENT_ID` and redirect URL) are configured.
  bool get isEnvConfigured =>
      _envValue('CLIENT_ID').isNotEmpty && resolvedRedirectUrl.isNotEmpty;

  /// Warning message when the configured redirect URI does not match the active
  /// platform's expected scheme.
  String? get redirectUrlMismatchWarning {
    final redirectUrl = resolvedRedirectUrl;
    if (redirectUrl.isEmpty) {
      return null;
    }
    final lower = redirectUrl.toLowerCase();
    if (!kIsWeb && lower.startsWith('http://')) {
      return 'Mobile redirect URL is "$redirectUrl", which is insecure '
          'http:// (for Web loopback only). AndroidManifest.xml and '
          'Info.plist in this example expect "spotify-sdk://auth". Set '
          'MOBILE_REDIRECT_URL=spotify-sdk://auth (or update REDIRECT_URL).';
    }
    if (!kIsWeb && lower.startsWith('https://')) {
      return 'Mobile redirect URL is "$redirectUrl". This example app\'s '
          'AndroidManifest.xml and Info.plist are configured for '
          '"spotify-sdk://auth" unless you register matching App Links / '
          'Universal Links.';
    }
    if (kIsWeb &&
        !lower.startsWith('http://') &&
        !lower.startsWith('https://')) {
      return 'Web redirect URL is "$redirectUrl", which is not an HTTP(S) '
          'callback. Set WEB_REDIRECT_URL=http://127.0.0.1:8080/callback.html.';
    }
    return null;
  }

  /// Whether an active PKCE OAuth token session is available.
  bool get hasPkceSession => _token != null;

  /// Whether opt-in mobile App Remote auto-reconnect is enabled.
  bool get autoReconnectEnabled => _autoReconnectEnabled;

  /// Active [ReconnectPolicy] applied to mobile App Remote sessions.
  ReconnectPolicy get reconnectPolicy => _autoReconnectEnabled
      ? const ReconnectPolicy()
      : ReconnectPolicy.disabled;

  /// Number of error logs recorded since the log console was last opened.
  int get unreadErrorCount => _unreadErrorCount;

  /// Latest user-facing error message shown in the top banner, if any.
  String? get lastErrorBanner => _lastErrorBanner;

  /// Active PKCE token bundle, if authorized.
  SpotifyToken? get token => _token;

  /// Cached access token string.
  String? get accessToken => _token?.accessToken;

  /// Current crossfade state.
  CrossfadeState? get crossfadeState => _crossfadeState;

  /// Last queried library state.
  LibraryState? get lastLibraryState => _lastLibraryState;

  /// User capabilities state.
  Capabilities? get userCapabilities => _userCapabilities;

  /// Last received connection status.
  ConnectionStatus? get lastConnectionStatus => _lastConnectionStatus;

  /// Deterministic connection lifecycle state.
  SpotifyConnectionState get connectionState =>
      _lastConnectionStatus?.state ??
      (_isConnected
          ? SpotifyConnectionState.connected
          : SpotifyConnectionState.disconnected);

  /// Last received player state.
  PlayerState? get lastPlayerState => _lastPlayerState;

  /// Last fetched Spotify Connect devices.
  List<SpotifyDevice> get devices => _devices;

  /// Whether [getAvailableDevices] has completed at least once.
  bool get hasFetchedDevices => _hasFetchedDevices;

  /// Last fetched or set volume (`0.0`..`1.0`).
  double? get volume => _volume;

  /// Last fetched playback queue.
  PlaybackQueue? get playbackQueue => _playbackQueue;

  /// Last fetched native App Remote content items.
  List<ContentItem> get contentItems => _contentItems;

  /// Whether the content browser can step back to a parent list.
  bool get canNavigateContentBack => _contentHistory.isNotEmpty;

  /// Breadcrumb title of the current content list, if any.
  String? get currentContentTitle => _currentContentTitle;

  /// Whether a `SpotifyPersonalWebApi` request is currently in flight.
  bool get isWebApiLoading => _isWebApiLoading;

  /// Current user's profile fetched via `SpotifyPersonalWebApi.users`.
  PrivateUserObject? get webApiProfile => _webApiProfile;

  /// Playlists loaded via `SpotifyPersonalWebApi.playlists` + `api.paginate`.
  List<SimplifiedPlaylistObject> get webApiPlaylists =>
      List.unmodifiable(_webApiPlaylists);

  /// Total playlist count reported by Spotify for the current paging sequence.
  int? get webApiPlaylistsTotal => _webApiPlaylistsPage?.total;

  /// Whether another page of playlists can be fetched via `SpotifyPage.next()`.
  bool get hasMoreWebApiPlaylists => _webApiPlaylistsPage?.hasNext ?? false;

  /// Whether [fetchWebApiPlaylists] has completed at least once.
  bool get hasLoadedWebApiPlaylists => _hasLoadedWebApiPlaylists;

  /// Currently opened playlist in the Web API drill-down view, if any.
  SimplifiedPlaylistObject? get selectedWebApiPlaylist =>
      _selectedWebApiPlaylist;

  /// Items loaded for [selectedWebApiPlaylist].
  List<PlaylistTrackObject> get selectedWebApiPlaylistItems =>
      List.unmodifiable(_selectedWebApiPlaylistItems);

  /// Total item count for [selectedWebApiPlaylist].
  int? get selectedWebApiPlaylistItemsTotal =>
      _selectedWebApiPlaylistItemsPage?.total;

  /// Whether another page of items exists for [selectedWebApiPlaylist].
  bool get hasMoreSelectedWebApiPlaylistItems =>
      _selectedWebApiPlaylistItemsPage?.hasNext ?? false;

  /// Whether [openWebApiPlaylist] has completed for the active playlist.
  bool get hasLoadedSelectedWebApiPlaylistItems =>
      _hasLoadedSelectedWebApiPlaylistItems;

  /// Active catalog search filter (`track`, `album`, `artist`, `playlist`).
  SearchTypeItem get webApiSearchType => _webApiSearchType;

  /// Latest full `SpotifyPersonalWebApi.search` response, if any.
  SearchResponse200? get webApiSearchResponse => _webApiSearchResponse;

  /// Tracks returned by the latest `SpotifyPersonalWebApi.search` call.
  List<TrackObject> get webApiSearchTracks =>
      _webApiSearchResponse?.tracks?.items ?? _webApiSearchTracks;

  /// Albums returned by the latest `SpotifyPersonalWebApi.search` call.
  List<SimplifiedAlbumObject> get webApiSearchAlbums =>
      _webApiSearchResponse?.albums?.items ?? const <SimplifiedAlbumObject>[];

  /// Artists returned by the latest `SpotifyPersonalWebApi.search` call.
  List<ArtistObject> get webApiSearchArtists =>
      _webApiSearchResponse?.artists?.items ?? const <ArtistObject>[];

  /// Playlists returned by the latest `SpotifyPersonalWebApi.search` call.
  List<SimplifiedPlaylistObject> get webApiSearchPlaylists =>
      _webApiSearchResponse?.playlists?.items ??
      const <SimplifiedPlaylistObject>[];

  /// Query string used for the latest catalog search, if any.
  String? get lastWebApiSearchQuery => _lastWebApiSearchQuery;

  /// Active top-items type (`tracks` or `artists`).
  GetUsersTopArtistsAndTracksType get webApiTopItemsType => _webApiTopItemsType;

  /// Active top-items time range (`short_term`, `medium_term`, `long_term`).
  String get webApiTopItemsTimeRange => _webApiTopItemsTimeRange;

  /// Top tracks or artists loaded via `SpotifyPersonalWebApi.users`.
  List<GetUsersTopArtistsAndTracksResponse200ItemsItem> get webApiTopItems =>
      List.unmodifiable(_webApiTopItems);

  /// Total count for the current top-items paging sequence.
  int? get webApiTopItemsTotal => _webApiTopItemsPage?.total;

  /// Whether another page of top items is available.
  bool get hasMoreWebApiTopItems => _webApiTopItemsPage?.hasNext ?? false;

  /// Whether [fetchWebApiTopItems] has completed at least once.
  bool get hasLoadedWebApiTopItems => _hasLoadedWebApiTopItems;

  /// Play history loaded via `SpotifyPersonalWebApi.player.getRecentlyPlayed`
  /// and `api.paginateCursor(...)`.
  List<PlayHistoryObject> get webApiRecentlyPlayed =>
      List.unmodifiable(_webApiRecentlyPlayed);

  /// Whether another cursor page of recently played tracks is available.
  bool get hasMoreWebApiRecentlyPlayed =>
      _webApiRecentlyPlayedPage?.hasNext ?? false;

  /// Whether [fetchWebApiRecentlyPlayed] has completed at least once.
  bool get hasLoadedWebApiRecentlyPlayed => _hasLoadedWebApiRecentlyPlayed;

  /// Saved tracks loaded via `SpotifyPersonalWebApi.tracks.getUsersSavedTracks`
  /// and `api.paginate(...)`.
  List<SavedTrackObject> get webApiSavedTracks =>
      List.unmodifiable(_webApiSavedTracks);

  /// Total count of saved tracks reported by Spotify.
  int? get webApiSavedTracksTotal => _webApiSavedTracksPage?.total;

  /// Whether another page of saved tracks is available.
  bool get hasMoreWebApiSavedTracks => _webApiSavedTracksPage?.hasNext ?? false;

  /// Whether [fetchWebApiSavedTracks] has completed at least once.
  bool get hasLoadedWebApiSavedTracks => _hasLoadedWebApiSavedTracks;

  /// Returns whether [uri] is currently known to be saved in the user's
  /// library (`null` if not yet checked).
  bool? isUriSavedInWebApiLibrary(String uri) => _webApiLibrarySavedByUri[uri];

  /// Unmodifiable view of active log entries.
  List<StatusLogEntry> get logs => List.unmodifiable(_logs);

  String _envValue(String key) {
    if (!dotenv.isInitialized) {
      return '';
    }
    return (dotenv.env[key] ?? '').trim();
  }

  void _safeNotify() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  void _schedulePlayerStateRefresh(Duration delay) {
    unawaited(
      Future<void>.delayed(delay, () {
        if (!_isDisposed) {
          unawaited(getPlayerState());
        }
      }),
    );
  }

  void _initConnectionLogging() {
    try {
      _connectionSubscription = connectionStatusStream.listen(
        (status) {
          _lastConnectionStatus = status;
          _isConnected = status.connected;

          final details = <String>[];
          if (status.message != null && status.message!.isNotEmpty) {
            details.add(status.message!);
          }
          if (status.state == SpotifyConnectionState.reconnecting &&
              status.reconnectAttempt > 0) {
            details.add('Attempt #${status.reconnectAttempt}');
          }
          if (status.errorCode != null && status.errorCode!.isNotEmpty) {
            details.add('[Code: ${status.errorCode}]');
          }
          if (status.errorDetails != null) {
            details.add('${status.errorDetails}');
          }

          final severity = switch (status.state) {
            SpotifyConnectionState.connected => LogSeverity.success,
            SpotifyConnectionState.connecting => LogSeverity.info,
            SpotifyConnectionState.reconnecting => LogSeverity.warning,
            SpotifyConnectionState.disconnected =>
              status.hasError() ? LogSeverity.error : LogSeverity.warning,
          };

          log(
            'Connection state: ${status.state.name}',
            detail: details.isNotEmpty ? details.join(' ') : null,
            severity: severity,
          );
          _safeNotify();
        },
        onError: (Object error) {
          if (error is SpotifyException) {
            _logSpotifyException('connection stream', error);
          } else {
            log(
              'Connection status stream error: $error',
              severity: LogSeverity.error,
            );
          }
        },
      );
    } on Object catch (e) {
      log(
        'Could not initialize connection stream: $e',
        severity: LogSeverity.error,
      );
    }
  }

  void _initPlayerStateListening() {
    try {
      _playerStateSubscription = playerStateStream.listen(
        (state) {
          _lastPlayerState = state;
          _safeNotify();
        },
        onError: (Object error) {
          log('Player state stream error: $error', severity: LogSeverity.error);
        },
      );
    } on Object catch (e) {
      log(
        'Could not initialize player state stream: $e',
        severity: LogSeverity.error,
      );
    }
  }

  /// Toggles opt-in mobile App Remote auto-reconnect policy.
  void setAutoReconnect({required bool enabled}) {
    _autoReconnectEnabled = enabled;
    SpotifySdk.configureReconnectPolicy(reconnectPolicy);
    log(
      enabled
          ? 'Enabled App Remote auto-reconnect '
                '(max 5 retries, resume on foreground)'
          : 'Disabled App Remote auto-reconnect',
    );
    _safeNotify();
  }

  /// Clears unread error count after opening the log console.
  void markErrorsRead() {
    if (_unreadErrorCount > 0) {
      _unreadErrorCount = 0;
      _safeNotify();
    }
  }

  /// Dismisses the visible error banner.
  void dismissErrorBanner() {
    if (_lastErrorBanner != null) {
      _lastErrorBanner = null;
      _safeNotify();
    }
  }

  /// Appends a log entry to the in-memory history.
  void log(
    String message, {
    String? detail,
    LogSeverity severity = LogSeverity.info,
  }) {
    final entry = StatusLogEntry(
      message: message,
      detail: detail,
      severity: severity,
    );
    _logs.insert(0, entry);
    if (_logs.length > 100) {
      _logs.removeLast();
    }
    final formatted = detail != null && detail.isNotEmpty
        ? '$message — $detail'
        : message;
    if (severity == LogSeverity.error) {
      _unreadErrorCount++;
      _lastErrorBanner = formatted;
      _logger.e(formatted);
    } else if (severity == LogSeverity.warning) {
      _logger.w(formatted);
    } else {
      _logger.i(formatted);
    }
    _safeNotify();
  }

  /// Clears log history.
  void clearLogs() {
    _logs.clear();
    _unreadErrorCount = 0;
    _safeNotify();
  }

  void _setLoading(bool loading) {
    _isLoading = loading;
    _safeNotify();
  }

  void _logSpotifyException(String actionName, SpotifyException e) {
    if (e is SpotifyUserCancelledException) {
      log(
        'Cancelled $actionName',
        detail: e.message,
        severity: LogSeverity.warning,
      );
    } else if (e is SpotifyNotInstalledException) {
      log(
        'Spotify app not installed ($actionName)',
        detail: e.message,
        severity: LogSeverity.error,
      );
    } else if (e is SpotifyPremiumRequiredException) {
      log(
        'Spotify Premium required for $actionName',
        detail: e.message,
        severity: LogSeverity.error,
      );
    } else if (e is SpotifyQuotaExceededException) {
      final wait = e.retryAfter != null
          ? ' (retry after ${e.retryAfter!.inSeconds}s)'
          : '';
      log(
        'Quota exceeded while $actionName$wait',
        detail: '${e.message} — ${e.guidance}',
        severity: LogSeverity.error,
      );
    } else if (e is SpotifyRateLimitException) {
      final wait = e.retryAfter != null
          ? ' (retry after ${e.retryAfter!.inSeconds}s)'
          : '';
      log(
        'Rate limited while $actionName$wait',
        detail: e.message,
        severity: LogSeverity.warning,
      );
    } else if (e is SpotifyAuthenticationException) {
      final hint = e.code == 'invalid_grant'
          ? ' (refresh token expired/revoked — tap Authorize PKCE again)'
          : (e.message.contains('AUTHENTICATION_SERVICE_UNAVAILABLE')
                ? ' (verify package name, SHA-1, and redirect URI in '
                      'Spotify Developer Dashboard)'
                : '');
      log(
        'Authentication error while $actionName$hint',
        detail: '${e.code ?? "auth"}: ${e.message}',
        severity: LogSeverity.error,
      );
    } else if (e is SpotifyConnectionException) {
      final hint = e.code == 'spotifyConnectionTerminated'
          ? ' (Spotify terminated — tap Connect Remote to wake it)'
          : '';
      log(
        'Connection error while $actionName$hint',
        detail: '${e.code ?? "connection"}: ${e.message}',
        severity: LogSeverity.error,
      );
    } else if (e is SpotifyPlaybackException) {
      log(
        'Playback error while $actionName',
        detail: '${e.code ?? "playback"}: ${e.message}',
        severity: LogSeverity.error,
      );
    } else if (e is SpotifyLibraryException) {
      log(
        'Library error while $actionName',
        detail: '${e.code ?? "library"}: ${e.message}',
        severity: LogSeverity.error,
      );
    } else if (e is SpotifyImageException) {
      log(
        'Image error while $actionName',
        detail: '${e.code ?? "image"}: ${e.message}',
        severity: LogSeverity.error,
      );
    } else if (e is SpotifyUnimplementedException) {
      log(
        '$actionName not supported on this platform',
        detail: e.message,
        severity: LogSeverity.warning,
      );
    } else {
      log(
        'Error $actionName',
        detail: '${e.code ?? e.runtimeType}: ${e.message}',
        severity: LogSeverity.error,
      );
    }
  }

  Future<T?> _runSdkCall<T>(
    String actionName,
    Future<T?> Function() call, {
    FutureOr<void> Function(T? result)? onSuccess,
  }) async {
    try {
      final result = await call();
      if (!_isDisposed && onSuccess != null) {
        await onSuccess(result);
      }
      return result;
    } on SpotifyException catch (e) {
      _logSpotifyException(actionName, e);
      return null;
    } on Exception catch (e) {
      log(
        'Unexpected error $actionName',
        detail: '$e',
        severity: LogSeverity.error,
      );
      return null;
    }
  }

  /// Connects to Spotify Remote using `.env` credentials.
  Future<bool> connectToSpotifyRemote() async {
    _setLoading(true);
    try {
      final clientId = _envValue('CLIENT_ID');
      final redirectUrl = resolvedRedirectUrl;

      final success = await SpotifySdk.connectToSpotifyRemote(
        clientId: clientId,
        redirectUrl: redirectUrl,
        accessToken: kIsWeb ? _token?.accessToken : null,
        reconnectPolicy: reconnectPolicy,
      );

      _isConnected = success;
      log(
        success ? 'Connected to Spotify Remote' : 'Connection attempt failed',
        severity: success ? LogSeverity.success : LogSeverity.error,
      );
      if (success) {
        unawaited(getPlayerState());
      }
      _safeNotify();
      return success;
    } on SpotifyException catch (e) {
      _logSpotifyException('connecting to Spotify', e);
      return false;
    } on Exception catch (e) {
      log(
        'Unexpected error connecting to Spotify',
        detail: '$e',
        severity: LogSeverity.error,
      );
      return false;
    } finally {
      _setLoading(false);
    }
  }

  /// Retrieves current PlayerState on demand.
  Future<PlayerState?> getPlayerState() async {
    return await _runSdkCall(
      'getting player state',
      SpotifySdk.getPlayerState,
      onSuccess: (state) {
        if (state != null) {
          _lastPlayerState = state;
          _safeNotify();
        }
      },
    );
  }

  /// Authorizes with Spotify using serverless OAuth 2.0 PKCE.
  Future<String?> authorize() async {
    _setLoading(true);
    try {
      final clientId = _envValue('CLIENT_ID');
      final redirectUrl = resolvedRedirectUrl;

      final token = await SpotifySdk.authorize(
        clientId: clientId,
        redirectUrl: redirectUrl,
        scope: _defaultScopes,
      );

      _token = token;
      log(
        'Successfully acquired Spotify PKCE Token',
        detail: token.hasRefreshToken
            ? 'Refreshable token (expires ${token.expiresAt.toIso8601String()})'
            : 'Expires ${token.expiresAt.toIso8601String()}',
        severity: LogSeverity.success,
      );
      _safeNotify();
      return token.accessToken;
    } on SpotifyException catch (e) {
      _logSpotifyException('authorizing with PKCE', e);
      return null;
    } on Exception catch (e) {
      log(
        'Error authorizing with PKCE',
        detail: '$e',
        severity: LogSeverity.error,
      );
      return null;
    } finally {
      _setLoading(false);
    }
  }

  /// Retrieves a valid PKCE access token, optionally forcing a refresh.
  Future<String?> getValidAccessToken({bool forceRefresh = false}) async {
    _setLoading(true);
    try {
      final refreshed = await SpotifySdk.getValidAccessToken(
        forceRefresh: forceRefresh,
      );
      if (_token != null) {
        _token = _token!.copyWith(accessToken: refreshed);
      }
      log(
        forceRefresh
            ? 'Forced PKCE token refresh succeeded'
            : 'Retrieved valid PKCE access token',
        severity: LogSeverity.success,
      );
      _safeNotify();
      return refreshed;
    } on SpotifyException catch (e) {
      if (e is SpotifyAuthenticationException && e.code == 'invalid_grant') {
        _token = null;
      }
      _logSpotifyException('refreshing PKCE token', e);
      return null;
    } on Exception catch (e) {
      log(
        'Error refreshing PKCE token',
        detail: '$e',
        severity: LogSeverity.error,
      );
      return null;
    } finally {
      _setLoading(false);
    }
  }

  /// Clears cached and stored PKCE tokens and resets Connect Web API state.
  Future<bool> clearAuth() async {
    _setLoading(true);
    try {
      await SpotifySdk.clearAuth();
      _token = null;
      _devices = const [];
      _hasFetchedDevices = false;
      _volume = null;
      _playbackQueue = null;
      _webApiProfile = null;
      _webApiPlaylistsPage = null;
      _webApiPlaylists.clear();
      _hasLoadedWebApiPlaylists = false;
      _selectedWebApiPlaylist = null;
      _selectedWebApiPlaylistItemsPage = null;
      _selectedWebApiPlaylistItems.clear();
      _hasLoadedSelectedWebApiPlaylistItems = false;
      _webApiSearchResponse = null;
      _webApiSearchTracks = const [];
      _lastWebApiSearchQuery = null;
      _webApiTopItemsPage = null;
      _webApiTopItems.clear();
      _hasLoadedWebApiTopItems = false;
      _webApiRecentlyPlayedPage = null;
      _webApiRecentlyPlayed.clear();
      _hasLoadedWebApiRecentlyPlayed = false;
      _webApiSavedTracksPage = null;
      _webApiSavedTracks.clear();
      _hasLoadedWebApiSavedTracks = false;
      _webApiLibrarySavedByUri.clear();
      _lastErrorBanner = null;
      log(
        'Cleared PKCE auth session',
        detail: 'App Remote IPC connection is unchanged.',
      );
      _safeNotify();
      return true;
    } on SpotifyException catch (e) {
      _logSpotifyException('clearing auth session', e);
      return false;
    } finally {
      _setLoading(false);
    }
  }

  /// Checks whether Spotify app is installed on the device.
  Future<bool> checkIsSpotifyInstalled() async {
    _setLoading(true);
    try {
      final installed = await SpotifySdk.isSpotifyInstalled();
      log(
        installed ? 'Spotify app is installed' : 'Spotify app is NOT installed',
        severity: installed ? LogSeverity.success : LogSeverity.info,
      );
      return installed;
    } on SpotifyException catch (e) {
      _logSpotifyException('checking if Spotify is installed', e);
      return false;
    } on Exception catch (e) {
      log(
        'Error checking if Spotify is installed',
        detail: '$e',
        severity: LogSeverity.error,
      );
      return false;
    } finally {
      _setLoading(false);
    }
  }

  /// Retrieves Spotify OAuth swap token for custom token-swap backend
  /// architectures.
  Future<String?> getSwapToken() async {
    _setLoading(true);
    try {
      final clientId = _envValue('CLIENT_ID');
      final redirectUrl = resolvedRedirectUrl;

      final token = await SpotifySdk.getSwapToken(
        clientId: clientId,
        redirectUrl: redirectUrl,
        scope: _defaultScopes,
      );

      log(
        'Acquired Swap Token / Authorization Code',
        detail: token,
        severity: LogSeverity.success,
      );
      return token;
    } on SpotifyException catch (e) {
      _logSpotifyException('getting swap token', e);
      return null;
    } on Exception catch (e) {
      log(
        'Error getting swap token',
        detail: '$e',
        severity: LogSeverity.error,
      );
      return null;
    } finally {
      _setLoading(false);
    }
  }

  /// Disconnects from Spotify Remote.
  Future<bool> disconnect() async {
    _setLoading(true);
    try {
      final success = await SpotifySdk.disconnect();
      if (success) {
        _isConnected = false;
        _lastPlayerState = null;
        _lastConnectionStatus = const ConnectionStatus(
          'Disconnected',
          '',
          '',
          connected: false,
        );
        if (kIsWeb) {
          _token = null;
        }
      }
      log(
        success ? 'Disconnected from Spotify' : 'Disconnect call failed',
        severity: success ? LogSeverity.info : LogSeverity.warning,
      );
      _safeNotify();
      return success;
    } on SpotifyException catch (e) {
      _logSpotifyException('disconnecting from Spotify', e);
      return false;
    } on Exception catch (e) {
      log(
        'Error disconnecting from Spotify',
        detail: '$e',
        severity: LogSeverity.error,
      );
      return false;
    } finally {
      _setLoading(false);
    }
  }

  /// Plays track or context URI.
  Future<void> play({required String spotifyUri, bool asRadio = false}) async {
    await _runSdkCall(
      'playing URI',
      () => SpotifySdk.play(spotifyUri: spotifyUri, asRadio: asRadio),
      onSuccess: (_) {
        log('Started playing: $spotifyUri', severity: LogSeverity.success);
        _schedulePlayerStateRefresh(const Duration(milliseconds: 300));
        _schedulePlayerStateRefresh(const Duration(milliseconds: 1000));
      },
    );
  }

  /// Pauses active playback.
  Future<void> pause() async {
    await _runSdkCall(
      'pausing playback',
      SpotifySdk.pause,
      onSuccess: (_) {
        log('Playback paused');
        if (_lastPlayerState != null) {
          _lastPlayerState = PlayerState(
            _lastPlayerState!.track,
            _lastPlayerState!.playbackSpeed,
            _lastPlayerState!.playbackPosition,
            _lastPlayerState!.playbackOptions,
            _lastPlayerState!.playbackRestrictions,
            isPaused: true,
          );
          _safeNotify();
        }
        _schedulePlayerStateRefresh(const Duration(milliseconds: 250));
      },
    );
  }

  /// Resumes paused playback.
  Future<void> resume() async {
    await _runSdkCall(
      'resuming playback',
      SpotifySdk.resume,
      onSuccess: (_) {
        log('Playback resumed');
        if (_lastPlayerState != null) {
          _lastPlayerState = PlayerState(
            _lastPlayerState!.track,
            _lastPlayerState!.playbackSpeed,
            _lastPlayerState!.playbackPosition,
            _lastPlayerState!.playbackOptions,
            _lastPlayerState!.playbackRestrictions,
            isPaused: false,
          );
          _safeNotify();
        }
        _schedulePlayerStateRefresh(const Duration(milliseconds: 250));
      },
    );
  }

  /// Skips to next track.
  Future<void> skipNext() async {
    await _runSdkCall(
      'skipping next',
      SpotifySdk.skipNext,
      onSuccess: (_) {
        log('Skipped to next track');
        _schedulePlayerStateRefresh(const Duration(milliseconds: 300));
        _schedulePlayerStateRefresh(const Duration(milliseconds: 1000));
      },
    );
  }

  /// Skips to previous track.
  Future<void> skipPrevious() async {
    await _runSdkCall(
      'skipping previous',
      SpotifySdk.skipPrevious,
      onSuccess: (_) {
        log('Skipped to previous track');
        _schedulePlayerStateRefresh(const Duration(milliseconds: 300));
        _schedulePlayerStateRefresh(const Duration(milliseconds: 1000));
      },
    );
  }

  /// Skips to specific track index in context.
  Future<void> skipToIndex({
    required String spotifyUri,
    required int index,
  }) async {
    await _runSdkCall(
      'skipping to index',
      () => SpotifySdk.skipToIndex(spotifyUri: spotifyUri, trackIndex: index),
      onSuccess: (_) {
        log('Skipped to index $index in $spotifyUri');
        _schedulePlayerStateRefresh(const Duration(milliseconds: 300));
        _schedulePlayerStateRefresh(const Duration(milliseconds: 1000));
      },
    );
  }

  /// Queues a Spotify track URI.
  Future<void> queue({required String spotifyUri}) async {
    await _runSdkCall(
      'queueing track',
      () => SpotifySdk.queue(spotifyUri: spotifyUri),
      onSuccess: (_) {
        log('Queued URI: $spotifyUri', severity: LogSeverity.success);
        _schedulePlayerStateRefresh(const Duration(milliseconds: 250));
      },
    );
  }

  /// Seeks to absolute milliseconds.
  Future<void> seekTo(int ms) async {
    await _runSdkCall(
      'seeking',
      () => SpotifySdk.seekTo(positionedMilliseconds: ms),
      onSuccess: (_) {
        log('Sought to ${ms}ms');
        if (_lastPlayerState != null) {
          _lastPlayerState = PlayerState(
            _lastPlayerState!.track,
            _lastPlayerState!.playbackSpeed,
            ms,
            _lastPlayerState!.playbackOptions,
            _lastPlayerState!.playbackRestrictions,
            isPaused: _lastPlayerState!.isPaused,
          );
          _safeNotify();
        }
        _schedulePlayerStateRefresh(const Duration(milliseconds: 250));
      },
    );
  }

  /// Seeks relative milliseconds.
  Future<void> seekToRelative(int relativeMs) async {
    await _runSdkCall(
      'relative seek',
      () => SpotifySdk.seekToRelativePosition(relativeMilliseconds: relativeMs),
      onSuccess: (_) {
        log('Sought relative ${relativeMs}ms');
        if (_lastPlayerState != null) {
          final currentMs = _lastPlayerState!.playbackPosition;
          final duration = _lastPlayerState!.track?.duration ?? 0;
          final newMs = (currentMs + relativeMs).clamp(0, duration);
          _lastPlayerState = PlayerState(
            _lastPlayerState!.track,
            _lastPlayerState!.playbackSpeed,
            newMs,
            _lastPlayerState!.playbackOptions,
            _lastPlayerState!.playbackRestrictions,
            isPaused: _lastPlayerState!.isPaused,
          );
          _safeNotify();
        }
        _schedulePlayerStateRefresh(const Duration(milliseconds: 250));
      },
    );
  }

  /// Toggles shuffle mode.
  Future<void> toggleShuffle() async {
    await _runSdkCall(
      'toggling shuffle',
      SpotifySdk.toggleShuffle,
      onSuccess: (_) {
        log('Toggled shuffle mode');
        if (_lastPlayerState != null) {
          final currentShuffle = _lastPlayerState!.playbackOptions.isShuffling;
          final newOptions = PlayerOptions(
            _lastPlayerState!.playbackOptions.repeatMode,
            isShuffling: !currentShuffle,
          );
          _lastPlayerState = PlayerState(
            _lastPlayerState!.track,
            _lastPlayerState!.playbackSpeed,
            _lastPlayerState!.playbackPosition,
            newOptions,
            _lastPlayerState!.playbackRestrictions,
            isPaused: _lastPlayerState!.isPaused,
          );
          _safeNotify();
        }
        _schedulePlayerStateRefresh(const Duration(milliseconds: 250));
      },
    );
  }

  /// Toggles repeat mode.
  Future<void> toggleRepeat() async {
    await _runSdkCall(
      'toggling repeat',
      SpotifySdk.toggleRepeat,
      onSuccess: (_) {
        log('Toggled repeat mode');
        if (_lastPlayerState != null) {
          final currentMode = _lastPlayerState!.playbackOptions.repeatMode;
          final nextMode = currentMode == SpotifyRepeatMode.off
              ? SpotifyRepeatMode.context
              : (currentMode == SpotifyRepeatMode.context
                    ? SpotifyRepeatMode.track
                    : SpotifyRepeatMode.off);
          final newOptions = PlayerOptions(
            nextMode,
            isShuffling: _lastPlayerState!.playbackOptions.isShuffling,
          );
          _lastPlayerState = PlayerState(
            _lastPlayerState!.track,
            _lastPlayerState!.playbackSpeed,
            _lastPlayerState!.playbackPosition,
            newOptions,
            _lastPlayerState!.playbackRestrictions,
            isPaused: _lastPlayerState!.isPaused,
          );
          _safeNotify();
        }
        _schedulePlayerStateRefresh(const Duration(milliseconds: 250));
      },
    );
  }

  /// Sets podcast playback speed.
  Future<void> setPodcastPlaybackSpeed(PodcastPlaybackSpeed speed) async {
    await _runSdkCall(
      'setting podcast speed',
      () => SpotifySdk.setPodcastPlaybackSpeed(podcastPlaybackSpeed: speed),
      onSuccess: (_) {
        log('Set podcast speed to ${speed.name}');
        _schedulePlayerStateRefresh(const Duration(milliseconds: 250));
      },
    );
  }

  /// Adds item to user library.
  Future<void> addToLibrary({required String spotifyUri}) async {
    await _runSdkCall(
      'adding to library',
      () => SpotifySdk.addToLibrary(spotifyUri: spotifyUri),
      onSuccess: (_) {
        log('Added $spotifyUri to library', severity: LogSeverity.success);
      },
    );
  }

  /// Removes item from user library.
  Future<void> removeFromLibrary({required String spotifyUri}) async {
    await _runSdkCall(
      'removing from library',
      () => SpotifySdk.removeFromLibrary(spotifyUri: spotifyUri),
      onSuccess: (_) {
        log('Removed $spotifyUri from library');
      },
    );
  }

  /// Gets library state of item.
  Future<LibraryState?> getLibraryState({required String spotifyUri}) async {
    return await _runSdkCall(
      'getting library state',
      () => SpotifySdk.getLibraryState(spotifyUri: spotifyUri),
      onSuccess: (state) {
        _lastLibraryState = state;
        log('Fetched library state for $spotifyUri');
        _safeNotify();
      },
    );
  }

  /// Gets user capabilities.
  Future<Capabilities?> getCapabilities() async {
    return await _runSdkCall(
      'getting capabilities',
      SpotifySdk.getCapabilities,
      onSuccess: (capabilities) {
        _userCapabilities = capabilities;
        log('Fetched user capabilities');
        _safeNotify();
      },
    );
  }

  /// Fetches current crossfade state.
  Future<CrossfadeState?> getCrossfadeState() async {
    return await _runSdkCall(
      'getting crossfade state',
      SpotifySdk.getCrossFadeState,
      onSuccess: (state) {
        _crossfadeState = state;
        log('Fetched crossfade state: enabled=${state?.isEnabled}');
        _safeNotify();
      },
    );
  }

  /// Switches playback to local device.
  Future<void> switchToLocalDevice() async {
    await _runSdkCall(
      'switching to local device',
      SpotifySdk.switchToLocalDevice,
      onSuccess: (_) {
        log('Switched playback to local device', severity: LogSeverity.success);
      },
    );
  }

  /// Fetches available Spotify Connect devices.
  Future<List<SpotifyDevice>?> getAvailableDevices() async {
    return await _runSdkCall(
      'getting available devices',
      SpotifySdk.getAvailableDevices,
      onSuccess: (devices) {
        if (devices != null) {
          _hasFetchedDevices = true;
          _devices = devices;
          log(
            'Fetched ${devices.length} Spotify Connect device(s)',
            severity: LogSeverity.success,
          );
          _safeNotify();
        }
      },
    );
  }

  /// Transfers playback to the target Spotify Connect [deviceId].
  Future<void> transferPlayback(String deviceId, {bool play = true}) async {
    await _runSdkCall(
      'transferring playback',
      () => SpotifySdk.transferPlayback(deviceId, play: play),
      onSuccess: (_) {
        log(
          'Transferred playback to device $deviceId',
          severity: LogSeverity.success,
        );
        unawaited(getAvailableDevices());
      },
    );
  }

  /// Fetches current playback volume (`0.0`..`1.0`).
  Future<double?> getVolume() async {
    return await _runSdkCall(
      'getting volume',
      SpotifySdk.getVolume,
      onSuccess: (value) {
        _volume = value;
        log(
          value != null
              ? 'Current volume: ${(value * 100).round()}%'
              : 'No active device volume reported',
        );
        _safeNotify();
      },
    );
  }

  /// Sets playback volume (`0.0`..`1.0`). Returns `true` on success.
  Future<bool> setVolume(double volume, {String? deviceId}) async {
    var succeeded = false;
    await _runSdkCall(
      'setting volume',
      () => SpotifySdk.setVolume(volume, deviceId: deviceId),
      onSuccess: (_) {
        succeeded = true;
        _volume = volume;
        log(
          'Set volume to ${(volume * 100).round()}%',
          severity: LogSeverity.success,
        );
        _safeNotify();
      },
    );
    return succeeded;
  }

  /// Fetches the user's current playback queue.
  Future<PlaybackQueue?> getQueue() async {
    return await _runSdkCall(
      'getting playback queue',
      SpotifySdk.getQueue,
      onSuccess: (queue) {
        if (queue != null) {
          _playbackQueue = queue;
          log(
            'Fetched queue (${queue.queue.length} upcoming item(s))',
            severity: LogSeverity.success,
          );
          _safeNotify();
        }
      },
    );
  }

  /// Renames the active Spotify Web Playback SDK player device.
  Future<void> setName(String name) async {
    await _runSdkCall(
      'renaming web player',
      () => SpotifySdk.setName(name),
      onSuccess: (_) {
        log('Renamed player to "$name"', severity: LogSeverity.success);
      },
    );
  }

  /// Fetches recommended native ContentApi items.
  Future<List<ContentItem>?> getRecommendedContentItems([
    SpotifyContentType contentType = SpotifyContentType.defaultType,
  ]) async {
    return await _runSdkCall(
      'getting recommended content items',
      () => SpotifySdk.getRecommendedContentItems(contentType),
      onSuccess: (items) {
        if (items != null) {
          _contentHistory.clear();
          _currentContentTitle = contentType.name;
          _contentItems = items;
          log(
            'Loaded ${items.length} recommended ${contentType.name} item(s)',
            severity: LogSeverity.success,
          );
          _safeNotify();
        }
      },
    );
  }

  /// Fetches child items of a native ContentApi container.
  Future<List<ContentItem>?> getChildrenOfContentItem(ContentItem item) async {
    return await _runSdkCall(
      'getting children of content item',
      () => SpotifySdk.getChildrenOfContentItem(item),
      onSuccess: (items) {
        if (items != null) {
          _contentHistory.add((
            title: _currentContentTitle ?? 'Recommended',
            items: _contentItems,
          ));
          _currentContentTitle = item.title;
          _contentItems = items;
          log(
            'Loaded ${items.length} child item(s) for "${item.title}"',
            severity: LogSeverity.success,
          );
          _safeNotify();
        }
      },
    );
  }

  /// Steps back one level in the native ContentApi browser history.
  void navigateContentBack() {
    if (_contentHistory.isEmpty) {
      return;
    }
    final previous = _contentHistory.removeLast();
    _currentContentTitle = previous.title;
    _contentItems = previous.items;
    _safeNotify();
  }

  /// Plays a native ContentApi item.
  Future<void> playContentItem(ContentItem item) async {
    await _runSdkCall(
      'playing content item',
      () => SpotifySdk.playContentItem(item),
      onSuccess: (_) {
        log(
          'Playing content item "${item.title}"',
          severity: LogSeverity.success,
        );
      },
    );
  }

  Future<T?> _runWebApiCall<T>(
    String actionName,
    Future<T?> Function() call, {
    FutureOr<void> Function(T? result)? onSuccess,
  }) async {
    _isWebApiLoading = true;
    _safeNotify();
    try {
      return await _runSdkCall(actionName, call, onSuccess: onSuccess);
    } finally {
      _isWebApiLoading = false;
      _safeNotify();
    }
  }

  /// Fetches the current user's profile via `SpotifyPersonalWebApi.users`.
  Future<PrivateUserObject?> fetchWebApiProfile() async {
    return await _runWebApiCall(
      'fetching Web API profile',
      () => _webApi.users.getCurrentUsersProfile(),
      onSuccess: (profile) {
        if (profile != null) {
          _webApiProfile = profile;
          final name = profile.displayName ?? profile.id ?? 'unknown';
          log(
            'Loaded Web API profile: $name',
            detail: profile.id != null ? 'id: ${profile.id}' : null,
            severity: LogSeverity.success,
          );
          _safeNotify();
        }
      },
    );
  }

  /// Fetches the first page of the current user's playlists via
  /// `SpotifyPersonalWebApi.playlists` and binds it to `api.paginate(...)`.
  Future<List<SimplifiedPlaylistObject>?> fetchWebApiPlaylists({
    int limit = 5,
  }) async {
    return await _runWebApiCall(
      'fetching Web API playlists',
      () async {
        final firstPage = await _webApi.playlists
            .getAListOfCurrentUsersPlaylists(limit: limit);
        final page = _webApi.paginate(firstPage);
        _webApiPlaylistsPage = page;
        _webApiPlaylists
          ..clear()
          ..addAll(page.items);
        _hasLoadedWebApiPlaylists = true;
        return List<SimplifiedPlaylistObject>.unmodifiable(_webApiPlaylists);
      },
      onSuccess: (playlists) {
        if (playlists != null) {
          log(
            'Loaded ${playlists.length}/${_webApiPlaylistsPage?.total ?? 0} '
            'playlist(s) via SpotifyPersonalWebApi',
            severity: LogSeverity.success,
          );
          _safeNotify();
        }
      },
    );
  }

  /// Loads the next page of playlists via `SpotifyPage.next()`.
  Future<List<SimplifiedPlaylistObject>?> loadMoreWebApiPlaylists() async {
    final currentPage = _webApiPlaylistsPage;
    if (currentPage == null || !currentPage.hasNext) {
      return null;
    }
    return await _runWebApiCall(
      'loading next playlist page',
      () async {
        final nextPage = await currentPage.next();
        if (nextPage == null) {
          return List<SimplifiedPlaylistObject>.unmodifiable(_webApiPlaylists);
        }
        _webApiPlaylistsPage = nextPage;
        _webApiPlaylists.addAll(nextPage.items);
        return List<SimplifiedPlaylistObject>.unmodifiable(_webApiPlaylists);
      },
      onSuccess: (playlists) {
        if (playlists != null) {
          log(
            'Loaded ${playlists.length}/${_webApiPlaylistsPage?.total ?? 0} '
            'playlist(s) via SpotifyPage.next()',
            severity: LogSeverity.success,
          );
          _safeNotify();
        }
      },
    );
  }

  /// Opens [playlist] and loads its first page of items via
  /// `SpotifyPersonalWebApi.playlists.getPlaylistsItems` + `api.paginate(...)`.
  Future<List<PlaylistTrackObject>?> openWebApiPlaylist(
    SimplifiedPlaylistObject playlist, {
    int limit = 10,
  }) async {
    final playlistId = playlist.id;
    if (playlistId == null || playlistId.isEmpty) {
      return null;
    }
    _selectedWebApiPlaylist = playlist;
    _selectedWebApiPlaylistItemsPage = null;
    _selectedWebApiPlaylistItems.clear();
    _hasLoadedSelectedWebApiPlaylistItems = false;
    _safeNotify();

    return await _runWebApiCall(
      'fetching playlist items',
      () async {
        final firstPage = await _webApi.playlists.getPlaylistsItems(
          playlistId: playlistId,
          limit: limit,
        );
        final page = _webApi.paginate(firstPage);
        _selectedWebApiPlaylistItemsPage = page;
        _selectedWebApiPlaylistItems
          ..clear()
          ..addAll(page.items.whereType<PlaylistTrackObject>());
        _hasLoadedSelectedWebApiPlaylistItems = true;
        return List<PlaylistTrackObject>.unmodifiable(
          _selectedWebApiPlaylistItems,
        );
      },
      onSuccess: (items) {
        if (items != null) {
          log(
            'Loaded ${items.length}/${_selectedWebApiPlaylistItemsPage?.total ?? 0} '
            'item(s) in "${playlist.name ?? playlistId}"',
            severity: LogSeverity.success,
          );
          _safeNotify();
        }
      },
    );
  }

  /// Loads the next page of items for [selectedWebApiPlaylist] via
  /// `SpotifyPage.next()`.
  Future<List<PlaylistTrackObject>?>
  loadMoreSelectedWebApiPlaylistItems() async {
    final currentPage = _selectedWebApiPlaylistItemsPage;
    if (currentPage == null || !currentPage.hasNext) {
      return null;
    }
    return await _runWebApiCall(
      'loading next playlist items page',
      () async {
        final nextPage = await currentPage.next();
        if (nextPage == null) {
          return List<PlaylistTrackObject>.unmodifiable(
            _selectedWebApiPlaylistItems,
          );
        }
        _selectedWebApiPlaylistItemsPage = nextPage;
        _selectedWebApiPlaylistItems.addAll(
          nextPage.items.whereType<PlaylistTrackObject>(),
        );
        return List<PlaylistTrackObject>.unmodifiable(
          _selectedWebApiPlaylistItems,
        );
      },
      onSuccess: (items) {
        if (items != null) {
          log(
            'Loaded ${items.length}/${_selectedWebApiPlaylistItemsPage?.total ?? 0} '
            'playlist item(s) via SpotifyPage.next()',
            severity: LogSeverity.success,
          );
          _safeNotify();
        }
      },
    );
  }

  /// Closes the playlist item drill-down and returns to the playlists list.
  void closeWebApiPlaylist() {
    _selectedWebApiPlaylist = null;
    _selectedWebApiPlaylistItemsPage = null;
    _selectedWebApiPlaylistItems.clear();
    _hasLoadedSelectedWebApiPlaylistItems = false;
    _safeNotify();
  }

  /// Searches Spotify's catalog via `SpotifyPersonalWebApi.search`.
  Future<SearchResponse200?> searchWebApi(
    String query, {
    SearchTypeItem? type,
    int limit = 10,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    final activeType = type ?? _webApiSearchType;
    _webApiSearchType = activeType;
    return await _runWebApiCall(
      'searching Spotify catalog',
      () async {
        final response = await _webApi.search.search(
          q: trimmed,
          type: <SearchTypeItem>[activeType],
          limit: limit,
        );
        _lastWebApiSearchQuery = trimmed;
        _webApiSearchResponse = response;
        _webApiSearchTracks = response.tracks?.items ?? const <TrackObject>[];
        return response;
      },
      onSuccess: (response) {
        if (response != null) {
          final count = switch (activeType) {
            SearchTypeItem.album => response.albums?.items.length ?? 0,
            SearchTypeItem.artist => response.artists?.items.length ?? 0,
            SearchTypeItem.playlist => response.playlists?.items.length ?? 0,
            _ => response.tracks?.items.length ?? 0,
          };
          log(
            'Found $count ${activeType.toJson()}(s) for "$trimmed"',
            severity: LogSeverity.success,
          );
          if (activeType == SearchTypeItem.track) {
            final uris = _webApiSearchTracks
                .map((track) => track.uri)
                .whereType<String>();
            if (uris.isNotEmpty) {
              unawaited(checkWebApiLibraryContains(uris));
            }
          }
          _safeNotify();
        }
      },
    );
  }

  /// Searches Spotify's catalog for tracks via `SpotifyPersonalWebApi.search`.
  Future<List<TrackObject>?> searchWebApiTracks(
    String query, {
    int limit = 5,
  }) async {
    final response = await searchWebApi(
      query,
      type: SearchTypeItem.track,
      limit: limit,
    );
    return response?.tracks?.items;
  }

  /// Fetches the user's top tracks or artists via
  /// `SpotifyPersonalWebApi.users.getUsersTopArtistsAndTracks` +
  /// `api.paginate(...)`.
  Future<List<GetUsersTopArtistsAndTracksResponse200ItemsItem>?>
  fetchWebApiTopItems({
    GetUsersTopArtistsAndTracksType? type,
    String? timeRange,
    int limit = 10,
  }) async {
    final activeType = type ?? _webApiTopItemsType;
    final activeRange = timeRange ?? _webApiTopItemsTimeRange;
    _webApiTopItemsType = activeType;
    _webApiTopItemsTimeRange = activeRange;
    return await _runWebApiCall(
      'fetching top ${activeType.toJson()}',
      () async {
        final firstPage = await _webApi.users.getUsersTopArtistsAndTracks(
          type: activeType,
          timeRange: activeRange,
          limit: limit,
        );
        final page = _webApi.paginate(firstPage);
        _webApiTopItemsPage = page;
        _webApiTopItems
          ..clear()
          ..addAll(page.items);
        _hasLoadedWebApiTopItems = true;
        return List<
          GetUsersTopArtistsAndTracksResponse200ItemsItem
        >.unmodifiable(_webApiTopItems);
      },
      onSuccess: (items) {
        if (items != null) {
          log(
            'Loaded ${items.length}/${_webApiTopItemsPage?.total ?? 0} top '
            '${activeType.toJson()} ($activeRange)',
            severity: LogSeverity.success,
          );
          final trackUris = items
              .whereType<TrackObject>()
              .map((track) => track.uri)
              .whereType<String>();
          if (trackUris.isNotEmpty) {
            unawaited(checkWebApiLibraryContains(trackUris));
          }
          _safeNotify();
        }
      },
    );
  }

  /// Loads the next offset page of top items via `SpotifyPage.next()`.
  Future<List<GetUsersTopArtistsAndTracksResponse200ItemsItem>?>
  loadMoreWebApiTopItems() async {
    final currentPage = _webApiTopItemsPage;
    if (currentPage == null || !currentPage.hasNext) {
      return null;
    }
    return await _runWebApiCall(
      'loading more top items',
      () async {
        final nextPage = await currentPage.next();
        if (nextPage == null) {
          return List<
            GetUsersTopArtistsAndTracksResponse200ItemsItem
          >.unmodifiable(_webApiTopItems);
        }
        _webApiTopItemsPage = nextPage;
        _webApiTopItems.addAll(nextPage.items);
        return List<
          GetUsersTopArtistsAndTracksResponse200ItemsItem
        >.unmodifiable(_webApiTopItems);
      },
      onSuccess: (items) {
        if (items != null) {
          log(
            'Loaded ${items.length}/${_webApiTopItemsPage?.total ?? 0} top '
            'items via SpotifyPage.next()',
            severity: LogSeverity.success,
          );
          _safeNotify();
        }
      },
    );
  }

  /// Fetches recently played tracks via
  /// `SpotifyPersonalWebApi.player.getRecentlyPlayed` +
  /// `api.paginateCursor(...)`.
  Future<List<PlayHistoryObject>?> fetchWebApiRecentlyPlayed({
    int limit = 10,
  }) async {
    return await _runWebApiCall(
      'fetching recently played tracks',
      () async {
        final firstPage = await _webApi.player.getRecentlyPlayed(limit: limit);
        final cursorPage = _webApi.paginateCursor(firstPage);
        _webApiRecentlyPlayedPage = cursorPage;
        _webApiRecentlyPlayed
          ..clear()
          ..addAll(cursorPage.items);
        _hasLoadedWebApiRecentlyPlayed = true;
        return List<PlayHistoryObject>.unmodifiable(_webApiRecentlyPlayed);
      },
      onSuccess: (items) {
        if (items != null) {
          log(
            'Loaded ${items.length} recently played track(s) via '
            'api.paginateCursor',
            severity: LogSeverity.success,
          );
          final uris = items
              .map((entry) => entry.track?.uri)
              .whereType<String>();
          if (uris.isNotEmpty) {
            unawaited(checkWebApiLibraryContains(uris));
          }
          _safeNotify();
        }
      },
    );
  }

  /// Loads the next cursor page of recently played tracks via
  /// `SpotifyCursorPage.next()`.
  Future<List<PlayHistoryObject>?> loadMoreWebApiRecentlyPlayed() async {
    final currentPage = _webApiRecentlyPlayedPage;
    if (currentPage == null || !currentPage.hasNext) {
      return null;
    }
    return await _runWebApiCall(
      'loading older recently played tracks',
      () async {
        final nextPage = await currentPage.next();
        if (nextPage == null) {
          return List<PlayHistoryObject>.unmodifiable(_webApiRecentlyPlayed);
        }
        _webApiRecentlyPlayedPage = nextPage;
        _webApiRecentlyPlayed.addAll(nextPage.items);
        return List<PlayHistoryObject>.unmodifiable(_webApiRecentlyPlayed);
      },
      onSuccess: (items) {
        if (items != null) {
          log(
            'Loaded ${items.length} recently played track(s) via '
            'SpotifyCursorPage.next()',
            severity: LogSeverity.success,
          );
          _safeNotify();
        }
      },
    );
  }

  /// Fetches the user's saved tracks via
  /// `SpotifyPersonalWebApi.tracks.getUsersSavedTracks` + `api.paginate(...)`.
  Future<List<SavedTrackObject>?> fetchWebApiSavedTracks({
    int limit = 10,
  }) async {
    return await _runWebApiCall(
      'fetching saved tracks',
      () async {
        final firstPage = await _webApi.tracks.getUsersSavedTracks(
          limit: limit,
        );
        final page = _webApi.paginate(firstPage);
        _webApiSavedTracksPage = page;
        _webApiSavedTracks
          ..clear()
          ..addAll(page.items);
        for (final saved in page.items) {
          final uri = saved.track?.uri;
          if (uri != null && uri.isNotEmpty) {
            _webApiLibrarySavedByUri[uri] = true;
          }
        }
        _hasLoadedWebApiSavedTracks = true;
        return List<SavedTrackObject>.unmodifiable(_webApiSavedTracks);
      },
      onSuccess: (items) {
        if (items != null) {
          log(
            'Loaded ${items.length}/${_webApiSavedTracksPage?.total ?? 0} '
            'saved track(s)',
            severity: LogSeverity.success,
          );
          _safeNotify();
        }
      },
    );
  }

  /// Loads the next offset page of saved tracks via `SpotifyPage.next()`.
  Future<List<SavedTrackObject>?> loadMoreWebApiSavedTracks() async {
    final currentPage = _webApiSavedTracksPage;
    if (currentPage == null || !currentPage.hasNext) {
      return null;
    }
    return await _runWebApiCall(
      'loading more saved tracks',
      () async {
        final nextPage = await currentPage.next();
        if (nextPage == null) {
          return List<SavedTrackObject>.unmodifiable(_webApiSavedTracks);
        }
        _webApiSavedTracksPage = nextPage;
        _webApiSavedTracks.addAll(nextPage.items);
        for (final saved in nextPage.items) {
          final uri = saved.track?.uri;
          if (uri != null && uri.isNotEmpty) {
            _webApiLibrarySavedByUri[uri] = true;
          }
        }
        return List<SavedTrackObject>.unmodifiable(_webApiSavedTracks);
      },
      onSuccess: (items) {
        if (items != null) {
          log(
            'Loaded ${items.length}/${_webApiSavedTracksPage?.total ?? 0} '
            'saved track(s) via SpotifyPage.next()',
            severity: LogSeverity.success,
          );
          _safeNotify();
        }
      },
    );
  }

  /// Checks whether [uris] are saved via the unified Personal library endpoint
  /// `GET /v1/me/library/contains`.
  Future<void> checkWebApiLibraryContains(Iterable<String> uris) async {
    final batch = uris.where((u) => u.isNotEmpty).toSet().take(40).toList();
    if (batch.isEmpty) {
      return;
    }
    await _runSdkCall(
      'checking library status',
      () => _webApi.library.checkLibraryContains(uris: batch.join(',')),
      onSuccess: (flags) {
        if (flags == null) {
          return;
        }
        for (var i = 0; i < batch.length && i < flags.length; i++) {
          _webApiLibrarySavedByUri[batch[i]] = flags[i];
        }
        _safeNotify();
      },
    );
  }

  /// Saves or removes [uri] via the unified Personal library endpoint
  /// `PUT`/`DELETE /v1/me/library`.
  Future<bool?> toggleWebApiLibrarySaved(String uri) async {
    final trimmed = uri.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    final currentlySaved = _webApiLibrarySavedByUri[trimmed] ?? false;
    return await _runWebApiCall(
      currentlySaved ? 'removing item from library' : 'saving item to library',
      () async {
        if (currentlySaved) {
          await _webApi.library.removeLibraryItems(uris: trimmed);
          _webApiLibrarySavedByUri[trimmed] = false;
          _webApiSavedTracks.removeWhere(
            (saved) => saved.track?.uri == trimmed,
          );
          return false;
        }
        await _webApi.library.saveLibraryItems(uris: trimmed);
        _webApiLibrarySavedByUri[trimmed] = true;
        return true;
      },
      onSuccess: (saved) {
        if (saved != null) {
          log(
            saved
                ? 'Saved $trimmed via PUT /v1/me/library'
                : 'Removed $trimmed via DELETE /v1/me/library',
            severity: LogSeverity.success,
          );
          _safeNotify();
        }
      },
    );
  }

  @override
  void dispose() {
    _isDisposed = true;
    if (_ownsWebApi) {
      _webApi.close();
    }
    unawaited(_connectionSubscription?.cancel());
    unawaited(_playerStateSubscription?.cancel());
    super.dispose();
  }
}
