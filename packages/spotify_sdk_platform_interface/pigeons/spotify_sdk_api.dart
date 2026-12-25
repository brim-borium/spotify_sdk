import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/src/generated/spotify_sdk_api.g.dart',
    dartOptions: DartOptions(),
    kotlinOut: '../spotify_sdk_android/android/src/main/kotlin/de/minimalme/spotify_sdk/SpotifySdkApi.g.kt',
    kotlinOptions: KotlinOptions(package: 'de.minimalme.spotify_sdk'),
    swiftOut:
        '../spotify_sdk_ios/ios/spotify_sdk_ios/Classes/SpotifySdkApi.g.swift',
    swiftOptions: SwiftOptions(),
    dartPackageName: 'spotify_sdk_platform_interface',
  ),
)
enum RepeatModeDto { off, track, context }

enum ImageDimensionDto { large, medium, small, xSmall, thumbnail }

enum PodcastPlaybackSpeedDto {
  speed50,
  speed80,
  speed100,
  speed120,
  speed150,
  speed200,
  speed300,
}

enum ContentTypeDto {
  defaultType,
  navigation,
  fitness,
  automotive,
  wake,
  sleep,
  gaming,
}

class ContentItemDto {
  ContentItemDto({
    required this.id,
    required this.uri,
    required this.imageUri,
    required this.title,
    required this.subtitle,
    required this.playable,
    required this.hasChildren,
    this.contentDescription,
    this.isAvailableOffline = false,
  });

  final String id;
  final String uri;
  final String imageUri;
  final String title;
  final String subtitle;
  final bool playable;
  final bool hasChildren;
  final String? contentDescription;
  final bool isAvailableOffline;
}

class ConnectRequestDto {
  ConnectRequestDto({
    required this.clientId,
    required this.redirectUrl,
    required this.spotifyUri,
    required this.asRadio,
    required this.playerName,
    this.scope,
    this.accessToken,
  });

  final String clientId;
  final String redirectUrl;
  final String spotifyUri;
  final bool asRadio;
  final String playerName;
  final String? scope;
  final String? accessToken;
}

class PkceAuthRequestDto {
  PkceAuthRequestDto({
    required this.clientId,
    required this.redirectUrl,
    required this.codeVerifier,
    required this.codeChallenge,
    required this.state,
    required this.authorizationUrl,
    this.scope,
    this.showDialog = false,
    this.prefersEphemeralSession = false,
  });

  final String clientId;
  final String redirectUrl;
  final String codeVerifier;
  final String codeChallenge;
  final String state;
  final String authorizationUrl;
  final String? scope;
  final bool showDialog;
  final bool prefersEphemeralSession;
}

class PkceAuthResultDto {
  PkceAuthResultDto({this.code, this.state, this.callbackUrl});

  final String? code;
  final String? state;
  final String? callbackUrl;
}

class SwapTokenRequestDto {
  SwapTokenRequestDto({
    required this.clientId,
    required this.redirectUrl,
    this.scope,
    this.tokenSwapUrl,
  });

  final String clientId;
  final String redirectUrl;
  final String? scope;
  final String? tokenSwapUrl;
}

class AlbumDto {
  AlbumDto({this.name, this.uri});

  final String? name;
  final String? uri;
}

class ArtistDto {
  ArtistDto({this.name, this.uri});

  final String? name;
  final String? uri;
}

class CapabilitiesDto {
  CapabilitiesDto({required this.canPlayOnDemand});

  final bool canPlayOnDemand;
}

class ConnectionStatusDto {
  ConnectionStatusDto({
    required this.connected,
    this.message,
    this.errorCode,
    this.errorDetails,
  });

  final bool connected;
  final String? message;
  final String? errorCode;
  final String? errorDetails;
}

class CrossfadeStateDto {
  CrossfadeStateDto({required this.isEnabled, required this.duration});

  final bool isEnabled;
  final int duration;
}

class LibraryStateDto {
  LibraryStateDto({
    required this.uri,
    required this.isSaved,
    required this.canSave,
  });

  final String uri;
  final bool isSaved;
  final bool canSave;
}

class PlayerContextDto {
  PlayerContextDto({
    required this.title,
    required this.subtitle,
    required this.type,
    required this.uri,
  });

  final String title;
  final String subtitle;
  final String type;
  final String uri;
}

class PlayerOptionsDto {
  PlayerOptionsDto({required this.isShuffling, required this.repeatMode});

  final bool isShuffling;
  final RepeatModeDto repeatMode;
}

class PlayerRestrictionsDto {
  PlayerRestrictionsDto({
    required this.canSkipNext,
    required this.canSkipPrevious,
    required this.canRepeatTrack,
    required this.canRepeatContext,
    required this.canToggleShuffle,
    required this.canSeek,
  });

  final bool canSkipNext;
  final bool canSkipPrevious;
  final bool canRepeatTrack;
  final bool canRepeatContext;
  final bool canToggleShuffle;
  final bool canSeek;
}

class TrackDto {
  TrackDto({
    required this.album,
    required this.artist,
    required this.artists,
    required this.duration,
    required this.imageUri,
    required this.isEpisode,
    required this.isPodcast,
    required this.name,
    required this.uri,
    this.linkedFromUri,
  });

  final AlbumDto album;
  final ArtistDto artist;
  final List<ArtistDto> artists;
  final int duration;
  final String imageUri;
  final bool isEpisode;
  final bool isPodcast;
  final String name;
  final String uri;
  final String? linkedFromUri;
}

class PlayerStateDto {
  PlayerStateDto({
    required this.isPaused,
    required this.playbackSpeed,
    required this.playbackPosition,
    required this.playbackOptions,
    required this.playbackRestrictions,
    this.track,
  });

  final bool isPaused;
  final double playbackSpeed;
  final int playbackPosition;
  final PlayerOptionsDto playbackOptions;
  final PlayerRestrictionsDto playbackRestrictions;
  final TrackDto? track;
}

class UserStatusDto {
  UserStatusDto({
    required this.code,
    required this.shortMessage,
    required this.longMessage,
  });

  final int code;
  final String shortMessage;
  final String longMessage;
}

@HostApi()
abstract class SpotifyHostApi {
  @asyncCallback
  bool connectToSpotifyRemote(ConnectRequestDto request);

  @asyncCallback
  PkceAuthResultDto authorizePkce(PkceAuthRequestDto request);

  @asyncCallback
  String getSwapToken(SwapTokenRequestDto request);

  bool isSpotifyInstalled();

  @asyncCallback
  bool disconnect();

  @asyncCallback
  CrossfadeStateDto? getCrossFadeState();

  @asyncCallback
  PlayerStateDto? getPlayerState();

  @asyncCallback
  void queue(String spotifyUri);

  @asyncCallback
  void play(String spotifyUri, bool asRadio);

  @asyncCallback
  void pause();

  @asyncCallback
  void resume();

  @asyncCallback
  void setPodcastPlaybackSpeed(PodcastPlaybackSpeedDto speed);

  @asyncCallback
  void skipNext();

  @asyncCallback
  void skipPrevious();

  @asyncCallback
  void skipToIndex(String spotifyUri, int trackIndex);

  @asyncCallback
  void seekTo(int positionedMilliseconds);

  @asyncCallback
  void seekToRelativePosition(int relativeMilliseconds);

  @asyncCallback
  void switchToLocalDevice();

  @asyncCallback
  void toggleShuffle();

  @asyncCallback
  void toggleRepeat();

  @asyncCallback
  void setShuffle(bool shuffle);

  @asyncCallback
  void setRepeatMode(RepeatModeDto repeatMode);

  @asyncCallback
  void addToLibrary(String spotifyUri);

  @asyncCallback
  void removeFromLibrary(String spotifyUri);

  @asyncCallback
  CapabilitiesDto? getCapabilities();

  @asyncCallback
  LibraryStateDto? getLibraryState(String spotifyUri);

  @asyncCallback
  Uint8List? getImage(String imageUri, ImageDimensionDto dimension);

  @asyncCallback
  List<ContentItemDto> getRecommendedContentItems(ContentTypeDto contentType);

  @asyncCallback
  List<ContentItemDto> getChildrenOfContentItem(
    ContentItemDto item,
    int limit,
    int offset,
  );

  @asyncCallback
  void playContentItem(ContentItemDto item);

  @asyncCallback
  Stream<PlayerContextDto> subscribePlayerContext();

  @asyncCallback
  Stream<PlayerStateDto> subscribePlayerState();

  @asyncCallback
  Stream<ConnectionStatusDto> subscribeConnectionStatus();

  @asyncCallback
  Stream<CapabilitiesDto> subscribeCapabilities();

  @asyncCallback
  Stream<UserStatusDto> subscribeUserStatus();
}
