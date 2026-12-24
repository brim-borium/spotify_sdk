package de.minimalme.spotify_sdk.subscriptions

import com.spotify.android.appremote.api.PlayerApi
import com.spotify.protocol.client.Subscription
import com.spotify.protocol.types.PlayerContext
import de.minimalme.spotify_sdk.PlayerContextDto
import de.minimalme.spotify_sdk.SpotifyDtoMapper

class PlayerContextChannel(playerApi: PlayerApi? = null) : BaseSubscriptionChannel<PlayerApi, PlayerContext, PlayerContextDto>(
    api = playerApi,
    errorCode = "subscribePlayerContextError",
    errorMessage = "error when subscribing to the player context",
) {
    override fun createSubscription(api: PlayerApi): Subscription<PlayerContext> =
        api.subscribeToPlayerContext()

    override fun mapEvent(event: PlayerContext): PlayerContextDto =
        SpotifyDtoMapper.toPlayerContextDto(event)
}
