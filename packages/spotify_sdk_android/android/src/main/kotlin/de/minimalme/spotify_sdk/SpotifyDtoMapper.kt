package de.minimalme.spotify_sdk

import com.spotify.android.appremote.api.ContentApi
import com.spotify.protocol.types.Album
import com.spotify.protocol.types.Artist
import com.spotify.protocol.types.Capabilities
import com.spotify.protocol.types.CrossfadeState
import com.spotify.protocol.types.Image
import com.spotify.protocol.types.ImageUri
import com.spotify.protocol.types.LibraryState
import com.spotify.protocol.types.ListItem
import com.spotify.protocol.types.PlaybackSpeed
import com.spotify.protocol.types.PlayerContext
import com.spotify.protocol.types.PlayerOptions
import com.spotify.protocol.types.PlayerRestrictions
import com.spotify.protocol.types.PlayerState
import com.spotify.protocol.types.Repeat
import com.spotify.protocol.types.Track
import com.spotify.protocol.types.UserStatus

object SpotifyDtoMapper {

    fun toCrossfadeStateDto(state: CrossfadeState): CrossfadeStateDto =
        CrossfadeStateDto(
            isEnabled = state.isEnabled,
            duration = state.duration.toLong(),
        )

    fun toCapabilitiesDto(capabilities: Capabilities): CapabilitiesDto =
        CapabilitiesDto(canPlayOnDemand = capabilities.canPlayOnDemand)

    fun toLibraryStateDto(libraryState: LibraryState): LibraryStateDto =
        LibraryStateDto(
            uri = libraryState.uri ?: "",
            isSaved = libraryState.isAdded,
            canSave = libraryState.canAdd,
        )

    fun toPlayerContextDto(context: PlayerContext): PlayerContextDto =
        PlayerContextDto(
            title = context.title ?: "",
            subtitle = context.subtitle ?: "",
            type = context.type ?: "",
            uri = context.uri ?: "",
        )

    fun toUserStatusDto(status: UserStatus): UserStatusDto =
        UserStatusDto(
            code = status.code.toLong(),
            shortMessage = status.shortMessage ?: "",
            longMessage = status.longMessage ?: "",
        )

    fun toAlbumDto(album: Album?): AlbumDto =
        AlbumDto(name = album?.name, uri = album?.uri)

    fun toArtistDto(artist: Artist?): ArtistDto =
        ArtistDto(name = artist?.name, uri = artist?.uri)

    fun toRepeatModeDto(repeatMode: Int): RepeatModeDto =
        when (repeatMode) {
            Repeat.ONE -> RepeatModeDto.TRACK
            Repeat.ALL -> RepeatModeDto.CONTEXT
            else -> RepeatModeDto.OFF
        }

    fun toSdkRepeatMode(repeatMode: RepeatModeDto): Int =
        when (repeatMode) {
            RepeatModeDto.OFF -> Repeat.OFF
            RepeatModeDto.TRACK -> Repeat.ONE
            RepeatModeDto.CONTEXT -> Repeat.ALL
        }

    fun toSdkDimension(dimension: ImageDimensionDto): Image.Dimension =
        when (dimension) {
            ImageDimensionDto.LARGE -> Image.Dimension.LARGE
            ImageDimensionDto.MEDIUM -> Image.Dimension.MEDIUM
            ImageDimensionDto.SMALL -> Image.Dimension.SMALL
            ImageDimensionDto.X_SMALL -> Image.Dimension.X_SMALL
            ImageDimensionDto.THUMBNAIL -> Image.Dimension.THUMBNAIL
        }

    fun toSdkPodcastSpeed(speed: PodcastPlaybackSpeedDto): PlaybackSpeed.PodcastPlaybackSpeed =
        when (speed) {
            PodcastPlaybackSpeedDto.SPEED50 -> PlaybackSpeed.PodcastPlaybackSpeed.PLAYBACK_SPEED_50
            PodcastPlaybackSpeedDto.SPEED80 -> PlaybackSpeed.PodcastPlaybackSpeed.PLAYBACK_SPEED_80
            PodcastPlaybackSpeedDto.SPEED100 -> PlaybackSpeed.PodcastPlaybackSpeed.PLAYBACK_SPEED_100
            PodcastPlaybackSpeedDto.SPEED120 -> PlaybackSpeed.PodcastPlaybackSpeed.PLAYBACK_SPEED_120
            PodcastPlaybackSpeedDto.SPEED150 -> PlaybackSpeed.PodcastPlaybackSpeed.PLAYBACK_SPEED_150
            PodcastPlaybackSpeedDto.SPEED200 -> PlaybackSpeed.PodcastPlaybackSpeed.PLAYBACK_SPEED_200
            PodcastPlaybackSpeedDto.SPEED300 -> PlaybackSpeed.PodcastPlaybackSpeed.PLAYBACK_SPEED_300
        }

    fun toPlayerOptionsDto(options: PlayerOptions?): PlayerOptionsDto =
        PlayerOptionsDto(
            isShuffling = options?.isShuffling ?: false,
            repeatMode = toRepeatModeDto(options?.repeatMode ?: Repeat.OFF),
        )

    fun toPlayerRestrictionsDto(restrictions: PlayerRestrictions?): PlayerRestrictionsDto =
        PlayerRestrictionsDto(
            canSkipNext = restrictions?.canSkipNext ?: false,
            canSkipPrevious = restrictions?.canSkipPrev ?: false,
            canRepeatTrack = restrictions?.canRepeatTrack ?: false,
            canRepeatContext = restrictions?.canRepeatContext ?: false,
            canToggleShuffle = restrictions?.canToggleShuffle ?: false,
            canSeek = restrictions?.canSeek ?: false,
        )

    fun toTrackDto(track: Track): TrackDto =
        TrackDto(
            album = toAlbumDto(track.album),
            artist = toArtistDto(track.artist),
            artists = track.artists?.map { toArtistDto(it) } ?: emptyList(),
            duration = track.duration,
            imageUri = track.imageUri?.raw ?: "",
            isEpisode = track.isEpisode,
            isPodcast = track.isPodcast,
            name = track.name ?: "",
            uri = track.uri ?: "",
            linkedFromUri = null,
        )

    fun toPlayerStateDto(state: PlayerState): PlayerStateDto =
        PlayerStateDto(
            isPaused = state.isPaused,
            playbackSpeed = state.playbackSpeed.toDouble(),
            playbackPosition = state.playbackPosition,
            playbackOptions = toPlayerOptionsDto(state.playbackOptions),
            playbackRestrictions = toPlayerRestrictionsDto(state.playbackRestrictions),
            track = state.track?.let { toTrackDto(it) },
        )

    fun toSdkContentType(contentType: ContentTypeDto): String =
        when (contentType) {
            ContentTypeDto.DEFAULT_TYPE -> ContentApi.ContentType.DEFAULT
            ContentTypeDto.NAVIGATION -> ContentApi.ContentType.NAVIGATION
            ContentTypeDto.FITNESS -> ContentApi.ContentType.FITNESS
            ContentTypeDto.AUTOMOTIVE -> ContentApi.ContentType.AUTOMOTIVE
            ContentTypeDto.WAKE -> ContentApi.ContentType.WAKE
            ContentTypeDto.SLEEP -> ContentApi.ContentType.SLEEP
            ContentTypeDto.GAMING -> ContentApi.ContentType.DEFAULT
        }

    fun toContentItemDto(item: ListItem): ContentItemDto =
        ContentItemDto(
            id = item.id ?: "",
            uri = item.uri ?: "",
            imageUri = item.imageUri?.raw ?: "",
            title = item.title ?: "",
            subtitle = item.subtitle ?: "",
            playable = item.playable,
            hasChildren = item.hasChildren,
            contentDescription = null,
            isAvailableOffline = false,
        )

    fun toSdkListItem(dto: ContentItemDto): ListItem =
        ListItem(
            dto.id,
            dto.uri,
            ImageUri(dto.imageUri),
            dto.title,
            dto.subtitle,
            dto.playable,
            dto.hasChildren,
        )
}
