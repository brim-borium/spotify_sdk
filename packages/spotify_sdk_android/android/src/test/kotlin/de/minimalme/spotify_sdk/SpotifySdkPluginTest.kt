package de.minimalme.spotify_sdk

import android.app.Activity
import com.spotify.android.appremote.api.ContentApi
import com.spotify.protocol.client.ErrorCallback
import com.spotify.protocol.client.PendingResult
import com.spotify.protocol.client.Subscription
import com.spotify.protocol.types.Image
import com.spotify.protocol.types.ImageUri
import com.spotify.protocol.types.ListItem
import com.spotify.protocol.types.PlaybackSpeed
import com.spotify.protocol.types.Repeat
import com.spotify.sdk.android.auth.AuthorizationResponse
import com.spotify.sdk.android.auth.PKCEInformation
import de.minimalme.spotify_sdk.handlers.AuthHandler
import de.minimalme.spotify_sdk.handlers.ContentHandler
import de.minimalme.spotify_sdk.subscriptions.BaseSubscriptionChannel
import io.flutter.plugin.common.BasicMessageChannel
import io.flutter.plugin.common.BinaryMessenger
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.nio.ByteBuffer

class SpotifySdkPluginTest {

    private class FakeBinaryMessenger : BinaryMessenger {
        val handlers = mutableMapOf<String, BinaryMessenger.BinaryMessageHandler>()
        val sentMessages = mutableListOf<Pair<String, Any?>>()

        override fun send(channel: String, message: ByteBuffer?) {
            send(channel, message, null)
        }

        override fun send(
            channel: String,
            message: ByteBuffer?,
            callback: BinaryMessenger.BinaryReply?,
        ) {
            val decoded = message?.let {
                it.rewind()
                SpotifyHostApi.codec.decodeMessage(it)
            }
            sentMessages.add(channel to decoded)
            val handler = handlers[channel]
            if (handler == null) {
                callback?.reply(null)
            } else {
                message?.rewind()
                handler.onMessage(message) { reply ->
                    callback?.reply(reply)
                }
            }
        }

        override fun setMessageHandler(
            channel: String,
            handler: BinaryMessenger.BinaryMessageHandler?,
        ) {
            if (handler == null) {
                handlers.remove(channel)
            } else {
                handlers[channel] = handler
            }
        }
    }

    @Test
    fun pigeonHostApiRegistersAllMethodsAndStreamsBeforeSpotifyConnected() {
        val messenger = FakeBinaryMessenger()
        val plugin = SpotifySdkPlugin()

        plugin.registerApi(messenger, null)

        val expectedChannels = listOf(
            "dev.flutter.pigeon.spotify_sdk_platform_interface.SpotifyHostApi.connectToSpotifyRemote",
            "dev.flutter.pigeon.spotify_sdk_platform_interface.SpotifyHostApi.authorizePkce",
            "dev.flutter.pigeon.spotify_sdk_platform_interface.SpotifyHostApi.getSwapToken",
            "dev.flutter.pigeon.spotify_sdk_platform_interface.SpotifyHostApi.isSpotifyInstalled",
            "dev.flutter.pigeon.spotify_sdk_platform_interface.SpotifyHostApi.getRecommendedContentItems",
            "dev.flutter.pigeon.spotify_sdk_platform_interface.SpotifyHostApi.getChildrenOfContentItem",
            "dev.flutter.pigeon.spotify_sdk_platform_interface.SpotifyHostApi.playContentItem",
            "dev.flutter.pigeon.spotify_sdk_platform_interface.SpotifyHostApi.subscribePlayerContext",
            "dev.flutter.pigeon.spotify_sdk_platform_interface.SpotifyHostApi.subscribePlayerState",
            "dev.flutter.pigeon.spotify_sdk_platform_interface.SpotifyHostApi.subscribeConnectionStatus",
            "dev.flutter.pigeon.spotify_sdk_platform_interface.SpotifyHostApi.subscribeCapabilities",
            "dev.flutter.pigeon.spotify_sdk_platform_interface.SpotifyHostApi.subscribeUserStatus",
        )

        for (channel in expectedChannels) {
            assertTrue(
                "Expected Pigeon channel handler to be registered eagerly: $channel",
                messenger.handlers.containsKey(channel),
            )
        }
    }

    private class FakeSubscription : Subscription<String>(null, null) {
        var cancelled = false
        var eventCallback: EventCallback<String>? = null
        var errorCallback: ErrorCallback? = null

        override fun cancel() {
            cancelled = true
        }

        override fun setEventCallback(callback: EventCallback<String>?): Subscription<String> {
            eventCallback = callback
            return this
        }

        override fun setErrorCallback(callback: ErrorCallback?): PendingResult<String> {
            errorCallback = callback
            return this
        }
    }

    @Test
    fun baseSubscriptionChannelSubscribesOnAttachAndCancelsOnDetachAndClose() {
        var latestSub: FakeSubscription? = null
        val handler = object : BaseSubscriptionChannel<String, String, CapabilitiesDto>(
            errorCode = "testError",
            errorMessage = "test message",
        ) {
            override fun createSubscription(api: String): Subscription<String> {
                return FakeSubscription().also { latestSub = it }
            }

            override fun mapEvent(event: String): CapabilitiesDto =
                CapabilitiesDto(canPlayOnDemand = event == "premium")
        }

        val messenger = FakeBinaryMessenger()
        val channel = BasicMessageChannel<Any?>(messenger, "test.stream", SpotifyHostApi.codec)
        val sink = SpotifySdkApiPigeonEventSink<CapabilitiesDto>(1L, channel)

        // Listen before API is attached
        val handle = handler.listen(sink)
        assertNull(latestSub)

        // Attach API -> triggers subscription and forwards typed DTO
        handler.attachApi("connected_api")
        val sub = latestSub
        assertNotNull(sub)
        assertFalse(sub!!.cancelled)

        sub.eventCallback?.onEvent("premium")
        assertEquals(1, messenger.sentMessages.size)
        val frame = messenger.sentMessages.single().second as List<*>
        assertEquals(CapabilitiesDto(canPlayOnDemand = true), frame[2])

        // Detach API -> cancels active subscription
        handler.attachApi(null)
        assertTrue(sub.cancelled)

        // Re-attach and cancel via AutoCloseable handle
        handler.attachApi("reconnected_api")
        val secondSub = latestSub
        assertNotNull(secondSub)
        assertFalse(secondSub!!.cancelled)
        handle.close()
        assertTrue(secondSub.cancelled)
    }

    @Test
    fun baseSubscriptionChannelRecoversOnNewApiAfterErrorWithoutLoopingOnFailedApi() {
        var subscribeCount = 0
        var latestSub: FakeSubscription? = null
        val handler = object : BaseSubscriptionChannel<Any, String, CapabilitiesDto>(
            errorCode = "testError",
            errorMessage = "test message",
        ) {
            override fun createSubscription(api: Any): Subscription<String> {
                subscribeCount++
                return FakeSubscription().also { latestSub = it }
            }

            override fun mapEvent(event: String): CapabilitiesDto =
                CapabilitiesDto(canPlayOnDemand = event == "premium")
        }

        val messenger = FakeBinaryMessenger()
        val channel = BasicMessageChannel<Any?>(messenger, "test.stream", SpotifyHostApi.codec)
        val firstSink = SpotifySdkApiPigeonEventSink<CapabilitiesDto>(1L, channel)
        val firstApi = Any()

        val firstHandle = handler.listen(firstSink)
        firstSink.attachCloseable(firstHandle)
        handler.attachApi(firstApi)
        assertEquals(1, subscribeCount)

        // Trigger error callback -> terminates firstSink and remembers failed API.
        val firstSub = latestSub!!
        firstSub.errorCallback?.onError(RuntimeException("connection dropped"))
        assertTrue(firstSub.cancelled)
        assertEquals(1, messenger.sentMessages.size)
        val errorFrame = messenger.sentMessages.single().second as List<*>
        assertEquals("testError", errorFrame[2])

        // Dart re-attaches a fresh sink while the failed API is still referenced:
        // must NOT immediately re-subscribe to the failed API.
        val secondSink = SpotifySdkApiPigeonEventSink<CapabilitiesDto>(2L, channel)
        val secondHandle = handler.listen(secondSink)
        assertEquals(1, subscribeCount)

        // Reconnecting with a fresh API automatically subscribes using secondSink.
        handler.attachApi(Any())
        assertEquals(2, subscribeCount)
        latestSub.eventCallback?.onEvent("premium")
        assertEquals(2, messenger.sentMessages.size)
        val dataFrame = messenger.sentMessages.last().second as List<*>
        assertEquals(CapabilitiesDto(canPlayOnDemand = true), dataFrame[2])

        secondHandle.close()
    }

    @Test
    fun authHandlerBuildsCodeAuthorizationRequestWithPkceInformation() {
        val remoteManager = RemoteManager()
        val authHandler = AuthHandler(remoteManager)

        val request = PkceAuthRequestDto(
            clientId = "client_pkce",
            redirectUrl = "spotify-sdk://auth",
            codeVerifier = "verifier_0123456789abcdefghijklmnopqrstuvwxyz",
            codeChallenge = "challenge_sha256_base64url",
            state = "csrf_state_123",
            authorizationUrl = "https://accounts.spotify.com/authorize?client_id=client_pkce",
            scope = "app-remote-control, user-read-email , playlist-read-private",
            showDialog = true,
            prefersEphemeralSession = false,
        )

        val authRequest = authHandler.buildPkceAuthorizationRequest(request)

        assertEquals("client_pkce", authRequest.clientId)
        assertEquals("code", authRequest.responseType)
        assertEquals("spotify-sdk://auth", authRequest.redirectUri)
        assertEquals("csrf_state_123", authRequest.state)
        assertTrue(authRequest.showDialog)
        assertArrayEquals(
            arrayOf("app-remote-control", "user-read-email", "playlist-read-private"),
            authRequest.scopes,
        )
        assertEquals(
            PKCEInformation.sha256(request.codeVerifier, request.codeChallenge),
            authRequest.pkceInformation,
        )
        assertEquals("S256", authRequest.pkceInformation?.codeChallengeMethod)
    }

    @Test
    fun authHandlerValidatesAuthorizePkceArgumentsAndActivity() {
        val remoteManager = RemoteManager()
        val authHandler = AuthHandler(remoteManager)

        var missingActivityResult: Result<PkceAuthResultDto>? = null
        authHandler.authorizePkce(
            PkceAuthRequestDto(
                clientId = "client_123",
                redirectUrl = "spotify-sdk://auth",
                codeVerifier = "verifier",
                codeChallenge = "challenge",
                state = "state",
                authorizationUrl = "https://accounts.spotify.com/authorize",
                showDialog = false,
                prefersEphemeralSession = false,
            ),
        ) { missingActivityResult = it }
        assertEquals(
            SpotifyErrorMapper.ERROR_CONNECTING,
            (missingActivityResult?.exceptionOrNull() as? FlutterError)?.code,
        )

        assertNull(authHandler.normalizeScopeArray(null))
        assertNull(authHandler.normalizeScopeArray(" ,  "))
    }

    @Test
    fun authHandlerMapsCancelledAndResultCanceledEmptyToCancelledErrorCode() {
        val remoteManager = RemoteManager()
        val authHandler = AuthHandler(remoteManager)

        // Direct Type.CANCELLED
        var captured: Result<PkceAuthResultDto>? = null
        remoteManager.pendingOperation = PendingOperation.PkceAuth { captured = it }
        authHandler.handleAuthorizationResponse(
            AuthorizationResponse.Builder()
                .setType(AuthorizationResponse.Type.CANCELLED)
                .build(),
        )
        val err = captured?.exceptionOrNull() as? FlutterError
        assertNotNull(err)
        assertEquals(SpotifyErrorMapper.ERROR_AUTHENTICATION_CANCELLED, err?.code)
        assertEquals("User cancelled Spotify authentication", err?.message)
        assertNull(remoteManager.pendingOperation)

        // android-auth 5.0.0 getResponse(RESULT_CANCELED, data) quirk -> Type.EMPTY
        var emptyCanceled: Result<PkceAuthResultDto>? = null
        remoteManager.pendingOperation = PendingOperation.PkceAuth { emptyCanceled = it }
        authHandler.handleAuthorizationResponse(
            AuthorizationResponse.Builder()
                .setType(AuthorizationResponse.Type.EMPTY)
                .build(),
            resultCode = Activity.RESULT_CANCELED,
        )
        val emptyCanceledErr = emptyCanceled?.exceptionOrNull() as? FlutterError
        assertNotNull(emptyCanceledErr)
        assertEquals(SpotifyErrorMapper.ERROR_AUTHENTICATION_CANCELLED, emptyCanceledErr?.code)
        assertNull(remoteManager.pendingOperation)
    }

    @Test
    fun authHandlerMapsPkceCodeSwapCodeAndErrorResponses() {
        val remoteManager = RemoteManager()
        val authHandler = AuthHandler(remoteManager)

        var pkceResult: Result<PkceAuthResultDto>? = null
        remoteManager.pendingOperation = PendingOperation.PkceAuth { pkceResult = it }
        authHandler.handleAuthorizationResponse(
            AuthorizationResponse.Builder()
                .setType(AuthorizationResponse.Type.CODE)
                .setCode("pkce_code_123")
                .setState("csrf_state_123")
                .build(),
        )
        assertEquals(
            PkceAuthResultDto(code = "pkce_code_123", state = "csrf_state_123", callbackUrl = null),
            pkceResult?.getOrNull(),
        )

        var emptyCodeResult: Result<PkceAuthResultDto>? = null
        remoteManager.pendingOperation = PendingOperation.PkceAuth { emptyCodeResult = it }
        authHandler.handleAuthorizationResponse(
            AuthorizationResponse.Builder()
                .setType(AuthorizationResponse.Type.CODE)
                .setCode("")
                .build(),
        )
        assertEquals(
            SpotifyErrorMapper.ERROR_AUTHENTICATION,
            (emptyCodeResult?.exceptionOrNull() as? FlutterError)?.code,
        )

        var codeResult: Result<String>? = null
        remoteManager.pendingOperation = PendingOperation.SwapToken { codeResult = it }
        authHandler.handleAuthorizationResponse(
            AuthorizationResponse.Builder()
                .setType(AuthorizationResponse.Type.CODE)
                .setCode("code_456")
                .build(),
        )
        assertEquals("code_456", codeResult?.getOrNull())

        var errResult: Result<PkceAuthResultDto>? = null
        remoteManager.pendingOperation = PendingOperation.PkceAuth { errResult = it }
        authHandler.handleAuthorizationResponse(
            AuthorizationResponse.Builder()
                .setType(AuthorizationResponse.Type.ERROR)
                .setError("invalid_client")
                .build(),
        )
        val err = errResult?.exceptionOrNull() as? FlutterError
        assertEquals(SpotifyErrorMapper.ERROR_AUTHENTICATION, err?.code)
        assertEquals("invalid_client", err?.message)
    }

    @Test
    fun authHandlerRejectsBlankClientIdOrRedirectUrlWithAuthenticationError() {
        val remoteManager = RemoteManager()
        val authHandler = AuthHandler(remoteManager)

        var connectResult: Result<Boolean>? = null
        authHandler.connectToSpotify(
            ConnectRequestDto(
                clientId = "",
                redirectUrl = "spotify-sdk://auth",
                spotifyUri = "",
                asRadio = false,
                playerName = "Spotify SDK",
            ),
        ) { connectResult = it }
        assertEquals(
            SpotifyErrorMapper.ERROR_AUTHENTICATION,
            (connectResult?.exceptionOrNull() as? FlutterError)?.code,
        )

        var blankRedirectResult: Result<Boolean>? = null
        authHandler.connectToSpotify(
            ConnectRequestDto(
                clientId = "client_123",
                redirectUrl = "   ",
                spotifyUri = "",
                asRadio = false,
                playerName = "Spotify SDK",
            ),
        ) { blankRedirectResult = it }
        assertEquals(
            SpotifyErrorMapper.ERROR_AUTHENTICATION,
            (blankRedirectResult?.exceptionOrNull() as? FlutterError)?.code,
        )
    }

    @Test
    fun dtoMapperMapsAllImageDimensionsPodcastSpeedsAndRepeatModes() {
        assertEquals(Image.Dimension.LARGE, SpotifyDtoMapper.toSdkDimension(ImageDimensionDto.LARGE))
        assertEquals(Image.Dimension.MEDIUM, SpotifyDtoMapper.toSdkDimension(ImageDimensionDto.MEDIUM))
        assertEquals(Image.Dimension.SMALL, SpotifyDtoMapper.toSdkDimension(ImageDimensionDto.SMALL))
        assertEquals(Image.Dimension.X_SMALL, SpotifyDtoMapper.toSdkDimension(ImageDimensionDto.X_SMALL))
        assertEquals(Image.Dimension.THUMBNAIL, SpotifyDtoMapper.toSdkDimension(ImageDimensionDto.THUMBNAIL))

        assertEquals(
            PlaybackSpeed.PodcastPlaybackSpeed.PLAYBACK_SPEED_50,
            SpotifyDtoMapper.toSdkPodcastSpeed(PodcastPlaybackSpeedDto.SPEED50),
        )
        assertEquals(
            PlaybackSpeed.PodcastPlaybackSpeed.PLAYBACK_SPEED_150,
            SpotifyDtoMapper.toSdkPodcastSpeed(PodcastPlaybackSpeedDto.SPEED150),
        )
        assertEquals(
            PlaybackSpeed.PodcastPlaybackSpeed.PLAYBACK_SPEED_300,
            SpotifyDtoMapper.toSdkPodcastSpeed(PodcastPlaybackSpeedDto.SPEED300),
        )

        assertEquals(Repeat.OFF, SpotifyDtoMapper.toSdkRepeatMode(RepeatModeDto.OFF))
        assertEquals(Repeat.ONE, SpotifyDtoMapper.toSdkRepeatMode(RepeatModeDto.TRACK))
        assertEquals(Repeat.ALL, SpotifyDtoMapper.toSdkRepeatMode(RepeatModeDto.CONTEXT))
        assertEquals(RepeatModeDto.OFF, SpotifyDtoMapper.toRepeatModeDto(Repeat.OFF))
        assertEquals(RepeatModeDto.TRACK, SpotifyDtoMapper.toRepeatModeDto(Repeat.ONE))
        assertEquals(RepeatModeDto.CONTEXT, SpotifyDtoMapper.toRepeatModeDto(Repeat.ALL))
    }

    @Test
    fun remoteManagerCheckAndSetPendingOperationFailsConcurrentOperationViaPendingOperationFail() {
        val remoteManager = RemoteManager()
        var firstResult: Result<PkceAuthResultDto>? = null
        var secondResult: Result<String>? = null

        assertTrue(remoteManager.checkAndSetPendingOperation(PendingOperation.PkceAuth { firstResult = it }))
        assertFalse(remoteManager.checkAndSetPendingOperation(PendingOperation.SwapToken { secondResult = it }))

        assertNull(firstResult)
        val err = secondResult?.exceptionOrNull() as? FlutterError
        assertNotNull(err)
        assertEquals(SpotifyErrorMapper.ERROR_PENDING_OPERATION, err?.code)
        assertTrue(err?.message?.contains("getSwapToken") == true)
        assertTrue(err?.message?.contains("authorizePkce") == true)
    }

    @Test
    fun dtoMapperMapsContentTypesAndContentItems() {
        assertEquals(
            ContentApi.ContentType.DEFAULT,
            SpotifyDtoMapper.toSdkContentType(ContentTypeDto.DEFAULT_TYPE),
        )
        assertEquals(
            ContentApi.ContentType.NAVIGATION,
            SpotifyDtoMapper.toSdkContentType(ContentTypeDto.NAVIGATION),
        )
        assertEquals(
            ContentApi.ContentType.FITNESS,
            SpotifyDtoMapper.toSdkContentType(ContentTypeDto.FITNESS),
        )
        assertEquals(
            ContentApi.ContentType.AUTOMOTIVE,
            SpotifyDtoMapper.toSdkContentType(ContentTypeDto.AUTOMOTIVE),
        )
        assertEquals(
            ContentApi.ContentType.WAKE,
            SpotifyDtoMapper.toSdkContentType(ContentTypeDto.WAKE),
        )
        assertEquals(
            ContentApi.ContentType.SLEEP,
            SpotifyDtoMapper.toSdkContentType(ContentTypeDto.SLEEP),
        )
        assertEquals(
            ContentApi.ContentType.DEFAULT,
            SpotifyDtoMapper.toSdkContentType(ContentTypeDto.GAMING),
        )

        val sdkItem = ListItem(
            "id_1",
            "spotify:playlist:123",
            ImageUri("spotify:image:abc"),
            "Discover Weekly",
            "Updated Monday",
            true,
            true,
        )
        val dto = SpotifyDtoMapper.toContentItemDto(sdkItem)
        assertEquals("id_1", dto.id)
        assertEquals("spotify:playlist:123", dto.uri)
        assertEquals("spotify:image:abc", dto.imageUri)
        assertEquals("Discover Weekly", dto.title)
        assertEquals("Updated Monday", dto.subtitle)
        assertTrue(dto.playable)
        assertTrue(dto.hasChildren)

        val roundTrip = SpotifyDtoMapper.toSdkListItem(dto)
        assertEquals(sdkItem, roundTrip)
    }

    @Test
    fun contentHandlerValidatesArgumentsAndReportsDisconnectedRemote() {
        val remoteManager = RemoteManager()
        val handler = ContentHandler(remoteManager)

        var recResult: Result<List<ContentItemDto>>? = null
        handler.getRecommendedContentItems(ContentTypeDto.DEFAULT_TYPE) { recResult = it }
        assertEquals(
            SpotifyErrorMapper.ERROR_SPOTIFY_APP_REMOTE_NULL,
            (recResult?.exceptionOrNull() as? FlutterError)?.code,
        )

        val blankItem = ContentItemDto(
            id = " ",
            uri = "",
            imageUri = "",
            title = "",
            subtitle = "",
            playable = false,
            hasChildren = false,
            isAvailableOffline = false,
        )
        var childrenBlankResult: Result<List<ContentItemDto>>? = null
        handler.getChildrenOfContentItem(blankItem, 50L, 0L) { childrenBlankResult = it }
        assertEquals(
            SpotifyErrorMapper.ERROR_GET_CHILDREN_OF_CONTENT_ITEM,
            (childrenBlankResult?.exceptionOrNull() as? FlutterError)?.code,
        )

        var playBlankResult: Result<Unit>? = null
        handler.playContentItem(blankItem) { playBlankResult = it }
        assertEquals(
            SpotifyErrorMapper.ERROR_PLAY_CONTENT_ITEM,
            (playBlankResult?.exceptionOrNull() as? FlutterError)?.code,
        )

        val validItem = ContentItemDto(
            id = "id_1",
            uri = "spotify:playlist:123",
            imageUri = "",
            title = "Mix",
            subtitle = "",
            playable = true,
            hasChildren = true,
            isAvailableOffline = false,
        )
        var childrenDisconnected: Result<List<ContentItemDto>>? = null
        handler.getChildrenOfContentItem(validItem, 50L, 0L) { childrenDisconnected = it }
        assertEquals(
            SpotifyErrorMapper.ERROR_SPOTIFY_APP_REMOTE_NULL,
            (childrenDisconnected?.exceptionOrNull() as? FlutterError)?.code,
        )

        var playDisconnected: Result<Unit>? = null
        handler.playContentItem(validItem) { playDisconnected = it }
        assertEquals(
            SpotifyErrorMapper.ERROR_SPOTIFY_APP_REMOTE_NULL,
            (playDisconnected?.exceptionOrNull() as? FlutterError)?.code,
        )
    }

    @Test
    fun authHandlerConnectionGenerationInvalidatesSupersededAttempts() {
        val remoteManager = RemoteManager()
        val authHandler = AuthHandler(remoteManager)

        val gen1 = authHandler.nextConnectionGeneration()
        assertTrue(authHandler.isCurrentConnectionGeneration(gen1))

        val gen2 = authHandler.nextConnectionGeneration()
        assertFalse(authHandler.isCurrentConnectionGeneration(gen1))
        assertTrue(authHandler.isCurrentConnectionGeneration(gen2))

        // disconnectFromSpotify advances generation so late callbacks are ignored.
        var disconnectResult: Result<Boolean>? = null
        authHandler.disconnectFromSpotify { disconnectResult = it }
        assertTrue(disconnectResult?.isFailure == true)
        assertFalse(authHandler.isCurrentConnectionGeneration(gen2))
    }
}
