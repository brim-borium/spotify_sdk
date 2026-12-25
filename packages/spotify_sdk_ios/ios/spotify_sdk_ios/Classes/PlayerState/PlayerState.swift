import CoreGraphics
import SpotifyiOS

struct State {
    static func repeatModeDto(_ mode: SPTAppRemotePlaybackOptionsRepeatMode) -> RepeatModeDto {
        switch mode {
        case .off:
            return .off
        case .track:
            return .track
        case .context:
            return .context
        @unknown default:
            return .off
        }
    }

    static func sdkRepeatMode(_ dto: RepeatModeDto) -> SPTAppRemotePlaybackOptionsRepeatMode {
        switch dto {
        case .off:
            return .off
        case .track:
            return .track
        case .context:
            return .context
        }
    }

    static func imageSize(_ dimension: ImageDimensionDto) -> CGSize {
        let pixels: CGFloat
        switch dimension {
        case .large:
            pixels = 720
        case .medium:
            pixels = 480
        case .small:
            pixels = 360
        case .xSmall:
            pixels = 240
        case .thumbnail:
            pixels = 144
        }
        return CGSize(width: pixels, height: pixels)
    }

    static func playerStateDto(_ playerState: SPTAppRemotePlayerState) -> PlayerStateDto {
        let artist = ArtistDto(
            name: playerState.track.artist.name,
            uri: playerState.track.artist.uri
        )
        let album = AlbumDto(
            name: playerState.track.album.name,
            uri: playerState.track.album.uri
        )
        let track = TrackDto(
            album: album,
            artist: artist,
            artists: [artist],
            duration: Int64(playerState.track.duration),
            imageUri: playerState.track.imageIdentifier,
            isEpisode: playerState.track.isEpisode,
            isPodcast: playerState.track.isPodcast,
            name: playerState.track.name,
            uri: playerState.track.uri,
            linkedFromUri: nil
        )
        let options = PlayerOptionsDto(
            isShuffling: playerState.playbackOptions.isShuffling,
            repeatMode: repeatModeDto(playerState.playbackOptions.repeatMode)
        )
        let restrictions = PlayerRestrictionsDto(
            canSkipNext: playerState.playbackRestrictions.canSkipNext,
            canSkipPrevious: playerState.playbackRestrictions.canSkipPrevious,
            canRepeatTrack: playerState.playbackRestrictions.canRepeatTrack,
            canRepeatContext: playerState.playbackRestrictions.canRepeatContext,
            canToggleShuffle: playerState.playbackRestrictions.canToggleShuffle,
            canSeek: playerState.playbackRestrictions.canSeek
        )
        return PlayerStateDto(
            isPaused: playerState.isPaused,
            playbackSpeed: Double(playerState.playbackSpeed),
            playbackPosition: Int64(playerState.playbackPosition),
            playbackOptions: options,
            playbackRestrictions: restrictions,
            track: track
        )
    }

    static func playerContextDto(_ playerState: SPTAppRemotePlayerState) -> PlayerContextDto {
        let uriString = playerState.contextURI.absoluteString
        let parts = uriString.components(separatedBy: ":")
        let contextType = parts.count > 1 ? parts[1] : ""
        return PlayerContextDto(
            title: playerState.contextTitle,
            subtitle: playerState.contextTitle,
            type: contextType,
            uri: uriString
        )
    }

    static func crossfadeStateDto(_ crossfadeState: SPTAppRemoteCrossfadeState) -> CrossfadeStateDto {
        return CrossfadeStateDto(
            isEnabled: crossfadeState.isEnabled,
            duration: Int64(crossfadeState.duration)
        )
    }

    static func capabilitiesDto(_ userCapabilities: SPTAppRemoteUserCapabilities) -> CapabilitiesDto {
        return CapabilitiesDto(canPlayOnDemand: userCapabilities.canPlayOnDemand)
    }

    static func libraryStateDto(_ libraryState: SPTAppRemoteLibraryState) -> LibraryStateDto {
        return LibraryStateDto(
            uri: libraryState.uri,
            isSaved: libraryState.isAdded,
            canSave: libraryState.canAdd
        )
    }

    static func sdkContentType(_ dto: ContentTypeDto) -> String {
        switch dto {
        case .defaultType:
            return SPTAppRemoteContentTypeDefault
        case .navigation:
            return SPTAppRemoteContentTypeNavigation
        case .fitness:
            return SPTAppRemoteContentTypeFitness
        case .gaming:
            return SPTAppRemoteContentTypeGaming
        case .automotive, .wake, .sleep:
            return SPTAppRemoteContentTypeDefault
        }
    }

    static func contentItemDto(_ item: SPTAppRemoteContentItem) -> ContentItemDto {
        return ContentItemDto(
            id: item.identifier,
            uri: item.uri,
            imageUri: item.imageIdentifier,
            title: item.title ?? "",
            subtitle: item.subtitle ?? "",
            playable: item.isPlayable,
            hasChildren: item.isContainer,
            contentDescription: item.contentDescription,
            isAvailableOffline: item.isAvailableOffline
        )
    }
}
