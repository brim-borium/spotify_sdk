package de.minimalme.spotify_sdk.subscriptions

import com.spotify.android.appremote.api.PlayerApi
import com.spotify.protocol.client.Subscription
import com.spotify.protocol.types.PlayerState
import de.minimalme.spotify_sdk.PlayerStateDto
import de.minimalme.spotify_sdk.SpotifyDtoMapper

class PlayerStateChannel(playerApi: PlayerApi? = null) : BaseSubscriptionChannel<PlayerApi, PlayerState, PlayerStateDto>(
    api = playerApi,
    errorCode = "subscribePlayerStateError",
    errorMessage = "error when subscribing to the player state",
) {
    override fun createSubscription(api: PlayerApi): Subscription<PlayerState> =
        api.subscribeToPlayerState()

    override fun mapEvent(event: PlayerState): PlayerStateDto =
        SpotifyDtoMapper.toPlayerStateDto(event)
}
