package de.minimalme.spotify_sdk.subscriptions

import com.spotify.android.appremote.api.UserApi
import com.spotify.protocol.client.Subscription
import com.spotify.protocol.types.UserStatus
import de.minimalme.spotify_sdk.SpotifyDtoMapper
import de.minimalme.spotify_sdk.UserStatusDto

class UserStatusChannel(userApi: UserApi? = null) : BaseSubscriptionChannel<UserApi, UserStatus, UserStatusDto>(
    api = userApi,
    errorCode = "subscribeUserStatusError",
    errorMessage = "error when subscribing to the users status",
) {
    override fun createSubscription(api: UserApi): Subscription<UserStatus> =
        api.subscribeToUserStatus()

    override fun mapEvent(event: UserStatus): UserStatusDto =
        SpotifyDtoMapper.toUserStatusDto(event)
}
