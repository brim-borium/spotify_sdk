package de.minimalme.spotify_sdk

import android.app.Activity
import android.content.Context
import android.content.ContextWrapper
import android.content.pm.ActivityInfo
import android.content.pm.ResolveInfo
import android.graphics.Bitmap
import com.spotify.android.appremote.api.AppRemote
import com.spotify.android.appremote.api.ConnectApi
import com.spotify.android.appremote.api.ConnectionParams
import com.spotify.android.appremote.api.ContentApi
import com.spotify.android.appremote.api.ImagesApi
import com.spotify.android.appremote.api.PlayerApi
import com.spotify.android.appremote.api.UserApi
import com.spotify.android.appremote.api.error.CouldNotFindSpotifyApp
import com.spotify.android.appremote.api.error.OfflineModeException
import com.spotify.android.appremote.api.error.SpotifyDisconnectedException
import com.spotify.protocol.client.CallResult
import com.spotify.protocol.client.ErrorCallback
import com.spotify.protocol.client.PendingResult
import com.spotify.protocol.client.Subscription
import com.spotify.protocol.types.Album
import com.spotify.protocol.types.Artist
import com.spotify.protocol.types.Capabilities
import com.spotify.protocol.types.CrossfadeState
import com.spotify.protocol.types.Empty
import com.spotify.protocol.types.Image
import com.spotify.protocol.types.ImageUri
import com.spotify.protocol.types.Item
import com.spotify.protocol.types.LibraryState
import com.spotify.protocol.types.ListItem
import com.spotify.protocol.types.ListItems
import com.spotify.protocol.types.PlaybackSpeed
import com.spotify.protocol.types.PlayerContext
import com.spotify.protocol.types.PlayerOptions
import com.spotify.protocol.types.PlayerRestrictions
import com.spotify.protocol.types.PlayerState
import com.spotify.protocol.types.Repeat
import com.spotify.protocol.types.Track
import com.spotify.protocol.types.UserStatus
import com.spotify.sdk.android.auth.AuthorizationRequest
import com.spotify.sdk.android.auth.AuthorizationResponse
import com.spotify.sdk.android.auth.PKCEInformation
import de.minimalme.spotify_sdk.handlers.AuthHandler
import de.minimalme.spotify_sdk.handlers.BrowserFallbackSession
import de.minimalme.spotify_sdk.handlers.ContentHandler
import de.minimalme.spotify_sdk.handlers.ImageHandler
import de.minimalme.spotify_sdk.handlers.LibraryHandler
import de.minimalme.spotify_sdk.handlers.PlayerHandler
import de.minimalme.spotify_sdk.subscriptions.AppRemoteSubscriptionChannel
import de.minimalme.spotify_sdk.subscriptions.ConnectionStatusChannel
import io.flutter.plugin.common.BasicMessageChannel
import io.flutter.plugin.common.BinaryMessenger
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertSame
import org.junit.Assert.assertTrue
import org.junit.Test
import java.lang.reflect.Proxy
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

    private class FakeSubscription<T> : Subscription<T>(null, null) {
        var cancelled = false
        var eventCallback: EventCallback<T>? = null
        var errorCallback: ErrorCallback? = null

        override fun cancel() {
            cancelled = true
        }

        override fun setEventCallback(callback: EventCallback<T>?): Subscription<T> {
            eventCallback = callback
            return this
        }

        override fun setErrorCallback(callback: ErrorCallback?): PendingResult<T> {
            errorCallback = callback
            return this
        }
    }

    private class FakeCallResult<T> : CallResult<T>(null) {
        var resultCallback: ResultCallback<T>? = null
        var errorCallback: ErrorCallback? = null

        override fun setResultCallback(callback: ResultCallback<T>?): CallResult<T> {
            resultCallback = callback
            return this
        }

        override fun setErrorCallback(callback: ErrorCallback?): PendingResult<T> {
            errorCallback = callback
            return this
        }

        fun complete(value: T) {
            resultCallback?.onResult(value)
        }

        fun fail(error: Throwable) {
            errorCallback?.onError(error)
        }
    }

    private class FakeAppRemote(var connected: Boolean = true) : AppRemote {
        val createdPlayerContextSubs = mutableListOf<FakeSubscription<PlayerContext>>()
        val createdPlayerStateSubs = mutableListOf<FakeSubscription<PlayerState>>()
        val createdCapabilitiesSubs = mutableListOf<FakeSubscription<Capabilities>>()
        val createdUserStatusSubs = mutableListOf<FakeSubscription<UserStatus>>()
        val recordedCalls = mutableListOf<Pair<String, List<Any?>>>()
        var latestCallResult: FakeCallResult<Any?>? = null

        private fun recordCall(methodName: String, args: Array<out Any?>?): FakeCallResult<Any?> {
            val call = FakeCallResult<Any?>()
            recordedCalls.add(methodName to (args?.toList() ?: emptyList()))
            latestCallResult = call
            return call
        }

        @Suppress("UNCHECKED_CAST")
        fun <T> lastCall(): FakeCallResult<T> = latestCallResult as FakeCallResult<T>

        private inline fun <reified T> callResultProxy(): T = Proxy.newProxyInstance(
            T::class.java.classLoader,
            arrayOf(T::class.java),
        ) { _, method, args ->
            recordCall(method.name, args)
        } as T

        private val fakePlayerApi: PlayerApi = Proxy.newProxyInstance(
            PlayerApi::class.java.classLoader,
            arrayOf(PlayerApi::class.java),
        ) { _, method, args ->
            when (method.name) {
                "subscribeToPlayerContext" -> FakeSubscription<PlayerContext>().also {
                    createdPlayerContextSubs.add(it)
                }
                "subscribeToPlayerState" -> FakeSubscription<PlayerState>().also {
                    createdPlayerStateSubs.add(it)
                }
                else -> recordCall(method.name, args)
            }
        } as PlayerApi

        private val fakeUserApi: UserApi = Proxy.newProxyInstance(
            UserApi::class.java.classLoader,
            arrayOf(UserApi::class.java),
        ) { _, method, args ->
            when (method.name) {
                "subscribeToCapabilities" -> FakeSubscription<Capabilities>().also {
                    createdCapabilitiesSubs.add(it)
                }
                "subscribeToUserStatus" -> FakeSubscription<UserStatus>().also {
                    createdUserStatusSubs.add(it)
                }
                else -> recordCall(method.name, args)
            }
        } as UserApi

        private val fakeImagesApi: ImagesApi = callResultProxy()
        private val fakeContentApi: ContentApi = callResultProxy()
        private val fakeConnectApi: ConnectApi = callResultProxy()

        override fun getImagesApi(): ImagesApi = fakeImagesApi
        override fun getPlayerApi(): PlayerApi = fakePlayerApi
        override fun getUserApi(): UserApi = fakeUserApi
        override fun getContentApi(): ContentApi = fakeContentApi
        override fun getConnectApi(): ConnectApi = fakeConnectApi
        override fun isConnected(): Boolean = connected

        override fun <T : Item?, S : Item?> call(
            uri: String?,
            payload: S?,
            responseType: Class<T>?,
        ): CallResult<T> = throw UnsupportedOperationException()

        override fun <T : Item?> subscribe(
            uri: String?,
            eventType: Class<T>?,
        ): Subscription<T> = throw UnsupportedOperationException()
    }

    private class FakeConnector : AppRemoteConnector {
        data class ConnectCall(
            val context: Context?,
            val params: ConnectionParams,
            val onConnected: (AppRemote) -> Unit,
            val onFailure: (Throwable) -> Unit,
        )

        val connectCalls = mutableListOf<ConnectCall>()
        val disconnectedRemotes = mutableListOf<AppRemote?>()
        var spotifyInstalled: Boolean = true

        override fun connect(
            context: Context?,
            params: ConnectionParams,
            onConnected: (AppRemote) -> Unit,
            onFailure: (Throwable) -> Unit,
        ) {
            connectCalls.add(ConnectCall(context, params, onConnected, onFailure))
        }

        override fun disconnect(appRemote: AppRemote?) {
            disconnectedRemotes.add(appRemote)
            if (appRemote is FakeAppRemote) {
                appRemote.connected = false
            }
        }

        override fun isSpotifyInstalled(context: Context): Boolean = spotifyInstalled
    }

    private fun sampleConnectRequest(
        clientId: String = "client_123",
        redirectUrl: String = "spotify-sdk://auth",
    ) = ConnectRequestDto(
        clientId = clientId,
        redirectUrl = redirectUrl,
        spotifyUri = "",
        asRadio = false,
        playerName = "Spotify SDK",
    )

    private fun samplePkceRequest(
        clientId: String = "client_pkce",
        redirectUrl: String = "spotify-sdk://auth",
        scope: String? = "app-remote-control, user-read-email , playlist-read-private",
    ) = PkceAuthRequestDto(
        clientId = clientId,
        redirectUrl = redirectUrl,
        codeVerifier = "verifier_0123456789abcdefghijklmnopqrstuvwxyz",
        codeChallenge = "challenge_sha256_base64url",
        state = "csrf_state_123",
        authorizationUrl = "https://accounts.spotify.com/authorize?client_id=$clientId",
        scope = scope,
        showDialog = true,
        prefersEphemeralSession = false,
    )

    private fun createConnectionStatusSink(
        messenger: FakeBinaryMessenger,
        id: Long = 1L,
    ): SpotifySdkApiPigeonEventSink<ConnectionStatusDto> {
        val channel = BasicMessageChannel<Any?>(messenger, "test.connectionStatus", SpotifyHostApi.codec)
        return SpotifySdkApiPigeonEventSink(id, channel)
    }

    private fun sentConnectionStatuses(messenger: FakeBinaryMessenger): List<ConnectionStatusDto> =
        messenger.sentMessages.mapNotNull { (_, payload) ->
            val frame = payload as? List<*> ?: return@mapNotNull null
            frame.getOrNull(2) as? ConnectionStatusDto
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

    @Test
    fun appRemoteSubscriptionChannelSubscribesOnAttachAndCancelsOnDetachAndClose() {
        var latestSub: FakeSubscription<String>? = null
        val handler = AppRemoteSubscriptionChannel<String, String, CapabilitiesDto>(
            errorCode = "testError",
            errorMessage = "test message",
            createSubscription = { FakeSubscription<String>().also { latestSub = it } },
            mapEvent = { event -> CapabilitiesDto(canPlayOnDemand = event == "premium") },
        )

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
    fun appRemoteSubscriptionChannelRecoversOnNewApiAfterErrorWithoutLoopingOnFailedApi() {
        var subscribeCount = 0
        var latestSub: FakeSubscription<String>? = null
        val handler = AppRemoteSubscriptionChannel<Any, String, CapabilitiesDto>(
            errorCode = "testError",
            errorMessage = "test message",
            createSubscription = {
                subscribeCount++
                FakeSubscription<String>().also { latestSub = it }
            },
            mapEvent = { event -> CapabilitiesDto(canPlayOnDemand = event == "premium") },
        )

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
        latestSub!!.eventCallback?.onEvent("premium")
        assertEquals(2, messenger.sentMessages.size)
        val dataFrame = messenger.sentMessages.last().second as List<*>
        assertEquals(CapabilitiesDto(canPlayOnDemand = true), dataFrame[2])

        secondHandle.close()
    }

    @Test
    fun connectionStatusChannelEmitsDirectlyAndPreservesNewerListenerOnOldClose() {
        val channel = ConnectionStatusChannel()
        val messenger = FakeBinaryMessenger()

        val firstHandle = channel.listen(createConnectionStatusSink(messenger, 1L))
        val secondHandle = channel.listen(createConnectionStatusSink(messenger, 2L))

        // Closing the superseded handle must not clear the active second sink.
        firstHandle.close()

        val connectedDto = ConnectionStatusDto(
            connected = true,
            message = "Connected",
            errorCode = null,
            errorDetails = null,
        )
        channel.emit(connectedDto)
        assertEquals(listOf(connectedDto), sentConnectionStatuses(messenger))

        secondHandle.close()
        channel.emit(connectedDto)
        assertEquals(1, sentConnectionStatuses(messenger).size)
    }

    @Test
    fun remoteManagerConnectOnConnectedAttachesRemoteStreamsAndEmitsConnectedStatus() {
        val connector = FakeConnector()
        val remoteManager = RemoteManager(connector)
        val messenger = FakeBinaryMessenger()
        val statusHandle = remoteManager.connectionStatusStreamHandler.listen(
            createConnectionStatusSink(messenger, 1L),
        )
        val capChannel = BasicMessageChannel<Any?>(messenger, "test.capabilities", SpotifyHostApi.codec)
        val capHandle = remoteManager.capabilitiesStreamHandler.listen(
            SpotifySdkApiPigeonEventSink(2L, capChannel),
        )

        var connectResult: Result<Boolean>? = null
        remoteManager.connect(sampleConnectRequest()) { connectResult = it }
        assertEquals(1, connector.connectCalls.size)
        assertNull(connectResult)

        val fakeRemote = FakeAppRemote(connected = true)
        connector.connectCalls.single().onConnected(fakeRemote)

        assertEquals(true, connectResult?.getOrNull())
        assertSame(fakeRemote, remoteManager.spotifyAppRemote)
        assertEquals(1, fakeRemote.createdCapabilitiesSubs.size)
        assertFalse(fakeRemote.createdCapabilitiesSubs.single().cancelled)

        // Stream event flows through attached AppRemoteSubscriptionChannel
        fakeRemote.createdCapabilitiesSubs.single().eventCallback?.onEvent(Capabilities(true))
        val capabilityFrames = messenger.sentMessages.filter { it.first == "test.capabilities" }
        assertEquals(1, capabilityFrames.size)
        val capabilityFrame = capabilityFrames.single().second as List<*>
        assertEquals(CapabilitiesDto(canPlayOnDemand = true), capabilityFrame[2])

        val statuses = sentConnectionStatuses(messenger)
        assertEquals(1, statuses.size)
        assertTrue(statuses.single().connected)
        assertEquals("Successfully connected to Spotify.", statuses.single().message)
        assertNull(statuses.single().errorCode)

        statusHandle.close()
        capHandle.close()
    }

    @Test
    fun remoteManagerConnectOnFailureBeforeConnectionReturnsMappedFlutterErrorWithoutStatusEvent() {
        val connector = FakeConnector()
        val remoteManager = RemoteManager(connector)
        val messenger = FakeBinaryMessenger()
        val statusHandle = remoteManager.connectionStatusStreamHandler.listen(
            createConnectionStatusSink(messenger, 1L),
        )

        var connectResult: Result<Boolean>? = null
        remoteManager.connect(sampleConnectRequest()) { connectResult = it }
        connector.connectCalls.single().onFailure(CouldNotFindSpotifyApp())

        val err = connectResult?.exceptionOrNull() as? FlutterError
        assertNotNull(err)
        assertEquals("CouldNotFindSpotifyApp", err?.code)
        assertNull(remoteManager.spotifyAppRemote)
        assertTrue(sentConnectionStatuses(messenger).isEmpty())

        statusHandle.close()
    }

    @Test
    fun remoteManagerConnectOnFailureAfterConnectionDetachesOnlyWhenDisconnected() {
        val connector = FakeConnector()
        val remoteManager = RemoteManager(connector)
        val messenger = FakeBinaryMessenger()
        val statusHandle = remoteManager.connectionStatusStreamHandler.listen(
            createConnectionStatusSink(messenger, 1L),
        )
        val capChannel = BasicMessageChannel<Any?>(messenger, "test.capabilities", SpotifyHostApi.codec)
        val capHandle = remoteManager.capabilitiesStreamHandler.listen(
            SpotifySdkApiPigeonEventSink(2L, capChannel),
        )

        var connectCallbackCount = 0
        remoteManager.connect(sampleConnectRequest()) { connectCallbackCount++ }
        val fakeRemote = FakeAppRemote(connected = true)
        val call = connector.connectCalls.single()
        call.onConnected(fakeRemote)
        assertEquals(1, connectCallbackCount)

        // Non-disconnecting warning (isConnected = true) keeps remote attached and emits status.
        call.onFailure(OfflineModeException("offline", null))
        assertEquals(1, connectCallbackCount)
        assertSame(fakeRemote, remoteManager.spotifyAppRemote)
        assertFalse(fakeRemote.createdCapabilitiesSubs.single().cancelled)
        val afterOffline = sentConnectionStatuses(messenger).last()
        assertTrue(afterOffline.connected)
        assertEquals("OfflineModeException", afterOffline.errorCode)

        // Disconnecting failure (isConnected = false) detaches remote, cancels subs, emits status.
        call.onFailure(SpotifyDisconnectedException())
        assertEquals(1, connectCallbackCount)
        assertNull(remoteManager.spotifyAppRemote)
        assertTrue(fakeRemote.createdCapabilitiesSubs.single().cancelled)
        val afterDisconnect = sentConnectionStatuses(messenger).last()
        assertFalse(afterDisconnect.connected)
        assertEquals("SpotifyDisconnectedException", afterDisconnect.errorCode)

        statusHandle.close()
        capHandle.close()
    }

    @Test
    fun remoteManagerStaleGenerationCallbacksAreDisconnectedAndIgnored() {
        val connector = FakeConnector()
        val remoteManager = RemoteManager(connector)
        val messenger = FakeBinaryMessenger()
        val statusHandle = remoteManager.connectionStatusStreamHandler.listen(
            createConnectionStatusSink(messenger, 1L),
        )

        var firstResult: Result<Boolean>? = null
        var secondResult: Result<Boolean>? = null
        remoteManager.connect(sampleConnectRequest(clientId = "first")) { firstResult = it }
        remoteManager.connect(sampleConnectRequest(clientId = "second")) { secondResult = it }
        assertEquals(2, connector.connectCalls.size)

        val firstCall = connector.connectCalls[0]
        val secondCall = connector.connectCalls[1]

        // Late onConnected from superseded attempt must disconnect immediately and be ignored.
        val staleRemote = FakeAppRemote(connected = true)
        firstCall.onConnected(staleRemote)
        assertNull(firstResult)
        assertNull(remoteManager.spotifyAppRemote)
        assertEquals(listOf<AppRemote?>(staleRemote), connector.disconnectedRemotes)
        assertTrue(sentConnectionStatuses(messenger).isEmpty())

        // Late onFailure from superseded attempt must also be ignored.
        firstCall.onFailure(CouldNotFindSpotifyApp())
        assertNull(firstResult)
        assertTrue(sentConnectionStatuses(messenger).isEmpty())

        // Current attempt succeeds normally.
        val activeRemote = FakeAppRemote(connected = true)
        secondCall.onConnected(activeRemote)
        assertEquals(true, secondResult?.getOrNull())
        assertSame(activeRemote, remoteManager.spotifyAppRemote)
        assertEquals(1, sentConnectionStatuses(messenger).size)

        statusHandle.close()
    }

    @Test
    fun remoteManagerDisconnectHandlesConnectedDisconnectedAndNullStates() {
        val connector = FakeConnector()
        val remoteManager = RemoteManager(connector)
        val messenger = FakeBinaryMessenger()
        val statusHandle = remoteManager.connectionStatusStreamHandler.listen(
            createConnectionStatusSink(messenger, 1L),
        )

        // 1. Null remote -> ERROR_DISCONNECTING
        var nullResult: Result<Boolean>? = null
        remoteManager.disconnect { nullResult = it }
        val nullErr = nullResult?.exceptionOrNull() as? FlutterError
        assertEquals(SpotifyErrorMapper.ERROR_DISCONNECTING, nullErr?.code)
        assertEquals("spotifyAppRemote is not set", nullErr?.details)

        // 2. Connect, then disconnect -> disconnects remote, detaches, emits false status, succeeds.
        remoteManager.connect(sampleConnectRequest()) {}
        val activeRemote = FakeAppRemote(connected = true)
        connector.connectCalls.single().onConnected(activeRemote)

        var connectedDisconnectResult: Result<Boolean>? = null
        remoteManager.disconnect { connectedDisconnectResult = it }
        assertEquals(true, connectedDisconnectResult?.getOrNull())
        assertNull(remoteManager.spotifyAppRemote)
        assertEquals(listOf<AppRemote?>(activeRemote), connector.disconnectedRemotes)
        val lastStatus = sentConnectionStatuses(messenger).last()
        assertFalse(lastStatus.connected)
        assertEquals("Successfully disconnected from Spotify.", lastStatus.message)

        // 3. Attached but already disconnected remote -> ERROR_DISCONNECTING
        val alreadyDisconnected = FakeAppRemote(connected = false)
        remoteManager.attachAppRemote(alreadyDisconnected)
        var alreadyDisconnectedResult: Result<Boolean>? = null
        remoteManager.disconnect { alreadyDisconnectedResult = it }
        val alreadyErr = alreadyDisconnectedResult?.exceptionOrNull() as? FlutterError
        assertEquals(SpotifyErrorMapper.ERROR_DISCONNECTING, alreadyErr?.code)
        assertEquals("you are not connected, no need to disconnect", alreadyErr?.details)

        statusHandle.close()
    }

    @Test
    fun pluginUnregisterApiAndTeardownDisconnectActiveRemoteAndIgnoreInFlightConnect() {
        val connector = FakeConnector()
        val remoteManager = RemoteManager(connector)
        val plugin = SpotifySdkPlugin(remoteManager)
        val messenger = FakeBinaryMessenger()
        val context = ContextWrapper(null)

        plugin.registerApi(messenger, context)
        assertTrue(messenger.handlers.isNotEmpty())
        assertTrue(plugin.isSpotifyInstalled())

        // Subscribe to capabilities before connecting.
        val capChannel = BasicMessageChannel<Any?>(messenger, "test.capabilities", SpotifyHostApi.codec)
        plugin.subscribeCapabilities(SpotifySdkApiPigeonEventSink(1L, capChannel))

        // Connect an active remote.
        plugin.connectToSpotifyRemote(sampleConnectRequest()) {}
        val activeRemote = FakeAppRemote(connected = true)
        connector.connectCalls[0].onConnected(activeRemote)
        assertSame(activeRemote, remoteManager.spotifyAppRemote)
        val activeCapSub = activeRemote.createdCapabilitiesSubs.single()
        assertFalse(activeCapSub.cancelled)

        // Start a second in-flight connect attempt, which disconnects activeRemote.
        var inFlightResult: Result<Boolean>? = null
        plugin.connectToSpotifyRemote(sampleConnectRequest()) { inFlightResult = it }
        assertEquals(listOf<AppRemote?>(activeRemote), connector.disconnectedRemotes)
        assertTrue(activeCapSub.cancelled)

        // Simulate a connected remote right before engine detach to verify teardown disconnects it.
        val connectedBeforeDetach = FakeAppRemote(connected = true)
        connector.connectCalls[1].onConnected(connectedBeforeDetach)
        assertEquals(true, inFlightResult?.getOrNull())

        // Start one more in-flight connect attempt without completing it, then detach engine.
        var postDetachResult: Result<Boolean>? = null
        plugin.connectToSpotifyRemote(sampleConnectRequest()) { postDetachResult = it }
        assertEquals(2, connector.disconnectedRemotes.size)

        // Re-attach another remote and detach engine (mimics onDetachedFromEngine).
        val detachedTarget = FakeAppRemote(connected = true)
        remoteManager.attachAppRemote(detachedTarget)
        val detachedSub = detachedTarget.createdCapabilitiesSubs.single()
        plugin.authHandler.pendingOperation = AuthHandler.PendingOperation.SwapToken {}

        plugin.unregisterApi(messenger)

        assertTrue(messenger.handlers.isEmpty())
        assertNull(remoteManager.spotifyAppRemote)
        assertNull(remoteManager.applicationContext)
        assertFalse(plugin.isSpotifyInstalled())
        assertTrue(detachedSub.cancelled)
        assertTrue(connector.disconnectedRemotes.contains(detachedTarget))
        assertNull(plugin.authHandler.pendingOperation)

        // Late onConnected from the pre-detach in-flight attempt must disconnect immediately and not attach.
        val lateRemote = FakeAppRemote(connected = true)
        connector.connectCalls[2].onConnected(lateRemote)
        assertNull(postDetachResult)
        assertNull(remoteManager.spotifyAppRemote)
        assertTrue(connector.disconnectedRemotes.contains(lateRemote))
    }

    @Test
    fun remoteManagerIsSpotifyInstalledUsesContextAndConnector() {
        val connector = FakeConnector()
        val remoteManager = RemoteManager(connector)

        assertFalse(remoteManager.isSpotifyInstalled())

        remoteManager.applicationContext = ContextWrapper(null)
        connector.spotifyInstalled = true
        assertTrue(remoteManager.isSpotifyInstalled())

        connector.spotifyInstalled = false
        assertFalse(remoteManager.isSpotifyInstalled())
    }

    @Test
    fun remoteManagerRejectsBlankClientIdOrRedirectUrlWithAuthenticationError() {
        val connector = FakeConnector()
        val remoteManager = RemoteManager(connector)

        var connectResult: Result<Boolean>? = null
        remoteManager.connect(sampleConnectRequest(clientId = "")) { connectResult = it }
        assertEquals(
            SpotifyErrorMapper.ERROR_AUTHENTICATION,
            (connectResult?.exceptionOrNull() as? FlutterError)?.code,
        )
        assertTrue(connector.connectCalls.isEmpty())

        var blankRedirectResult: Result<Boolean>? = null
        remoteManager.connect(sampleConnectRequest(redirectUrl = "   ")) { blankRedirectResult = it }
        assertEquals(
            SpotifyErrorMapper.ERROR_AUTHENTICATION,
            (blankRedirectResult?.exceptionOrNull() as? FlutterError)?.code,
        )
        assertTrue(connector.connectCalls.isEmpty())
    }

    @Test
    fun remoteManagerConnectionGenerationInvalidatesSupersededAttempts() {
        val connector = FakeConnector()
        val remoteManager = RemoteManager(connector)

        val gen1 = remoteManager.nextConnectionGeneration()
        assertTrue(remoteManager.isCurrentConnectionGeneration(gen1))

        val gen2 = remoteManager.nextConnectionGeneration()
        assertFalse(remoteManager.isCurrentConnectionGeneration(gen1))
        assertTrue(remoteManager.isCurrentConnectionGeneration(gen2))

        // disconnect advances generation so late callbacks are ignored.
        var disconnectResult: Result<Boolean>? = null
        remoteManager.disconnect { disconnectResult = it }
        assertTrue(disconnectResult?.isFailure == true)
        assertFalse(remoteManager.isCurrentConnectionGeneration(gen2))

        // teardown also advances generation.
        val gen3 = remoteManager.nextConnectionGeneration()
        assertTrue(remoteManager.isCurrentConnectionGeneration(gen3))
        remoteManager.teardown()
        assertFalse(remoteManager.isCurrentConnectionGeneration(gen3))
    }

    @Test
    fun authHandlerBuildsCodeAuthorizationRequestWithPkceInformation() {
        val authHandler = AuthHandler(activityProvider = { null })
        val request = samplePkceRequest()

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
        val authHandler = AuthHandler(activityProvider = { null })

        var missingActivityResult: Result<PkceAuthResultDto>? = null
        authHandler.authorizePkce(samplePkceRequest()) { missingActivityResult = it }
        assertEquals(
            SpotifyErrorMapper.ERROR_CONNECTING,
            (missingActivityResult?.exceptionOrNull() as? FlutterError)?.code,
        )

        assertNull(authHandler.normalizeScopeArray(null))
        assertNull(authHandler.normalizeScopeArray(" ,  "))
    }

    @Test
    fun authHandlerRecoversFromIllegalStateExceptionManifestError() {
        val dummyActivity = Activity()
        var shouldThrow = true
        val launchedRequests = mutableListOf<AuthorizationRequest>()

        val authHandler = AuthHandler(
            activityProvider = { dummyActivity },
            loginActivityLauncher = { _, requestCode, request ->
                assertEquals(1337, requestCode)
                if (shouldThrow) {
                    throw IllegalStateException("RedirectUriReceiverActivity missing in manifest")
                }
                launchedRequests.add(request)
            },
        )

        // First call fails with IllegalStateException -> returns actionable ERROR_INVALID_REDIRECT_URI
        // and clears pendingOperation so caller can retry without ERROR_PENDING_OPERATION.
        var firstResult: Result<PkceAuthResultDto>? = null
        authHandler.authorizePkce(samplePkceRequest()) { firstResult = it }
        val err = firstResult?.exceptionOrNull() as? FlutterError
        assertNotNull(err)
        assertEquals(SpotifyErrorMapper.ERROR_INVALID_REDIRECT_URI, err?.code)
        assertEquals("RedirectUriReceiverActivity missing in manifest", err?.message)
        assertTrue(err?.details.toString().contains("RedirectUriReceiverActivity"))
        assertNull(authHandler.pendingOperation)

        // Subsequent call succeeds after manifest error recovery.
        shouldThrow = false
        var secondResult: Result<PkceAuthResultDto>? = null
        authHandler.authorizePkce(samplePkceRequest()) { secondResult = it }
        assertEquals(1, launchedRequests.size)
        assertNotNull(authHandler.pendingOperation)

        authHandler.handleAuthorizationResponse(
            AuthorizationResponse.Builder()
                .setType(AuthorizationResponse.Type.CODE)
                .setCode("recovered_code")
                .setState("csrf_state_123")
                .build(),
        )
        assertEquals(
            PkceAuthResultDto(code = "recovered_code", state = "csrf_state_123", callbackUrl = null),
            secondResult?.getOrNull(),
        )
        assertNull(authHandler.pendingOperation)
    }

    @Test
    fun authHandlerPreValidatesRedirectUriBeforeLaunchingLoginActivity() {
        val dummyActivity = Activity()
        var allowRedirect = false
        val launchedRequests = mutableListOf<AuthorizationRequest>()

        val authHandler = AuthHandler(
            activityProvider = { dummyActivity },
            loginActivityLauncher = { _, _, req -> launchedRequests.add(req) },
            redirectUriValidator = { _, redirectUri ->
                assertEquals("http://127.0.0.1:8080/", redirectUri)
                allowRedirect
            },
        )

        // authorizePkce fails cleanly before launching LoginActivity when manifest filter is missing
        var pkceResult: Result<PkceAuthResultDto>? = null
        authHandler.authorizePkce(samplePkceRequest(redirectUrl = "http://127.0.0.1:8080/")) {
            pkceResult = it
        }
        val pkceErr = pkceResult?.exceptionOrNull() as? FlutterError
        assertNotNull(pkceErr)
        assertEquals(SpotifyErrorMapper.ERROR_INVALID_REDIRECT_URI, pkceErr?.code)
        assertTrue(pkceErr?.message?.contains("http://127.0.0.1:8080/") == true)
        assertTrue(pkceErr?.details.toString().contains("RedirectUriReceiverActivity"))
        assertTrue(launchedRequests.isEmpty())
        assertNull(authHandler.pendingOperation)

        // getSwapToken also fails cleanly before launching LoginActivity
        var swapResult: Result<String>? = null
        authHandler.getSwapToken(
            SwapTokenRequestDto(
                clientId = "client_123",
                redirectUrl = "http://127.0.0.1:8080/",
                scope = "app-remote-control",
            ),
        ) { swapResult = it }
        val swapErr = swapResult?.exceptionOrNull() as? FlutterError
        assertNotNull(swapErr)
        assertEquals(SpotifyErrorMapper.ERROR_INVALID_REDIRECT_URI, swapErr?.code)
        assertTrue(launchedRequests.isEmpty())
        assertNull(authHandler.pendingOperation)

        // Once redirect URI matches manifest, launcher executes normally
        allowRedirect = true
        authHandler.authorizePkce(samplePkceRequest(redirectUrl = "http://127.0.0.1:8080/")) {}
        assertEquals(1, launchedRequests.size)
        assertNotNull(authHandler.pendingOperation)
    }

    @Test
    fun authHandlerMatchesRedirectUriReceiverMatchesOwnPackageAndClassName() {
        fun resolveInfo(pkg: String, name: String) = ResolveInfo().apply {
            activityInfo = ActivityInfo().apply {
                packageName = pkg
                this.name = name
            }
        }

        val browserOnly = listOf(resolveInfo("com.android.chrome", "com.google.android.apps.chrome.Main"))
        assertFalse(AuthHandler.matchesRedirectUriReceiver(browserOnly, "de.minimalme.spotify_sdk_example"))

        val otherAppReceiver = listOf(
            resolveInfo("com.other.app", AuthHandler.REDIRECT_URI_RECEIVER_ACTIVITY),
        )
        assertFalse(AuthHandler.matchesRedirectUriReceiver(otherAppReceiver, "de.minimalme.spotify_sdk_example"))

        val matchingReceiver = listOf(
            resolveInfo("de.minimalme.spotify_sdk_example", AuthHandler.REDIRECT_URI_RECEIVER_ACTIVITY),
        )
        assertTrue(AuthHandler.matchesRedirectUriReceiver(matchingReceiver, "de.minimalme.spotify_sdk_example"))
        assertTrue(AuthHandler.matchesRedirectUriReceiver(matchingReceiver, null))
        assertFalse(AuthHandler.matchesRedirectUriReceiver(emptyList(), "de.minimalme.spotify_sdk_example"))
    }

    @Test
    fun authHandlerRoutesOnActivityResultAndGuardsConcurrentOperations() {
        val dummyActivity = Activity()
        val launched = mutableListOf<AuthorizationRequest>()
        val authHandler = AuthHandler(
            activityProvider = { dummyActivity },
            loginActivityLauncher = { _, _, req -> launched.add(req) },
            responseParser = { _, _ ->
                AuthorizationResponse.Builder()
                    .setType(AuthorizationResponse.Type.CODE)
                    .setCode("swap_code_789")
                    .build()
            },
        )

        var firstResult: Result<String>? = null
        authHandler.getSwapToken(
            SwapTokenRequestDto(
                clientId = "client_123",
                redirectUrl = "spotify-sdk://auth",
                scope = "app-remote-control",
            ),
        ) { firstResult = it }
        assertEquals(1, launched.size)

        // Concurrent auth call fails immediately with ERROR_PENDING_OPERATION.
        var concurrentResult: Result<PkceAuthResultDto>? = null
        authHandler.authorizePkce(samplePkceRequest()) { concurrentResult = it }
        val concurrentErr = concurrentResult?.exceptionOrNull() as? FlutterError
        assertNotNull(concurrentErr)
        assertEquals(SpotifyErrorMapper.ERROR_PENDING_OPERATION, concurrentErr?.code)
        assertTrue(concurrentErr?.message?.contains("authorizePkce") == true)
        assertTrue(concurrentErr?.message?.contains("getSwapToken") == true)

        // Unrelated request code is ignored.
        assertFalse(authHandler.onActivityResult(9999, Activity.RESULT_OK, null))
        assertNull(firstResult)

        // Matching request code resolves pending operation.
        assertTrue(authHandler.onActivityResult(authHandler.requestCodeAuthentication, Activity.RESULT_OK, null))
        assertEquals("swap_code_789", firstResult?.getOrNull())
        assertNull(authHandler.pendingOperation)
    }

    @Test
    fun authHandlerMapsCancelledAndResultCanceledEmptyToCancelledErrorCode() {
        val authHandler = AuthHandler(activityProvider = { null })

        // Direct Type.CANCELLED
        var captured: Result<PkceAuthResultDto>? = null
        authHandler.pendingOperation = AuthHandler.PendingOperation.PkceAuth { captured = it }
        authHandler.handleAuthorizationResponse(
            AuthorizationResponse.Builder()
                .setType(AuthorizationResponse.Type.CANCELLED)
                .build(),
        )
        val err = captured?.exceptionOrNull() as? FlutterError
        assertNotNull(err)
        assertEquals(SpotifyErrorMapper.ERROR_AUTHENTICATION_CANCELLED, err?.code)
        assertEquals("User cancelled Spotify authentication", err?.message)
        assertNull(authHandler.pendingOperation)

        // android-auth 5.0.0 getResponse(RESULT_CANCELED, data) quirk -> Type.EMPTY
        var emptyCanceled: Result<PkceAuthResultDto>? = null
        authHandler.pendingOperation = AuthHandler.PendingOperation.PkceAuth { emptyCanceled = it }
        authHandler.handleAuthorizationResponse(
            AuthorizationResponse.Builder()
                .setType(AuthorizationResponse.Type.EMPTY)
                .build(),
            resultCode = Activity.RESULT_CANCELED,
        )
        val emptyCanceledErr = emptyCanceled?.exceptionOrNull() as? FlutterError
        assertNotNull(emptyCanceledErr)
        assertEquals(SpotifyErrorMapper.ERROR_AUTHENTICATION_CANCELLED, emptyCanceledErr?.code)
        assertNull(authHandler.pendingOperation)
    }

    @Test
    fun authHandlerMapsPkceCodeSwapCodeAndErrorResponses() {
        val authHandler = AuthHandler(activityProvider = { null })

        var pkceResult: Result<PkceAuthResultDto>? = null
        authHandler.pendingOperation = AuthHandler.PendingOperation.PkceAuth { pkceResult = it }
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
        authHandler.pendingOperation = AuthHandler.PendingOperation.PkceAuth { emptyCodeResult = it }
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
        authHandler.pendingOperation = AuthHandler.PendingOperation.SwapToken { codeResult = it }
        authHandler.handleAuthorizationResponse(
            AuthorizationResponse.Builder()
                .setType(AuthorizationResponse.Type.CODE)
                .setCode("code_456")
                .build(),
        )
        assertEquals("code_456", codeResult?.getOrNull())

        var errResult: Result<PkceAuthResultDto>? = null
        authHandler.pendingOperation = AuthHandler.PendingOperation.PkceAuth { errResult = it }
        authHandler.handleAuthorizationResponse(
            AuthorizationResponse.Builder()
                .setType(AuthorizationResponse.Type.ERROR)
                .setError("invalid_client")
                .build(),
        )
        val err = errResult?.exceptionOrNull() as? FlutterError
        assertEquals(SpotifyErrorMapper.ERROR_AUTHENTICATION, err?.code)
        assertEquals("invalid_client", err?.message)
        assertNull(err?.details)

        var unavailableResult: Result<PkceAuthResultDto>? = null
        authHandler.pendingOperation = AuthHandler.PendingOperation.PkceAuth { unavailableResult = it }
        authHandler.handleAuthorizationResponse(
            AuthorizationResponse.Builder()
                .setType(AuthorizationResponse.Type.ERROR)
                .setError("AUTHENTICATION_SERVICE_UNAVAILABLE")
                .build(),
        )
        val unavailableErr = unavailableResult?.exceptionOrNull() as? FlutterError
        assertEquals(SpotifyErrorMapper.ERROR_AUTHENTICATION, unavailableErr?.code)
        assertEquals("AUTHENTICATION_SERVICE_UNAVAILABLE", unavailableErr?.message)
        assertTrue(unavailableErr?.details.toString().contains("SHA-1"))
    }

    @Test
    fun authHandlerFallsBackToBrowserOnAuthenticationServiceUnavailableForPkce() {
        val dummyActivity = Activity()
        val browserLaunched = mutableListOf<AuthorizationRequest>()
        var shouldStartBrowser = true

        val authHandler = AuthHandler(
            activityProvider = { dummyActivity },
            loginActivityLauncher = { _, _, _ -> },
            redirectUriValidator = { _, _ -> true },
            browserFallbackLauncher = { _, req ->
                browserLaunched.add(req)
                shouldStartBrowser
            },
        )

        // 1. Native SSO returns AUTHENTICATION_SERVICE_UNAVAILABLE -> launches browser fallback
        var pkceResult: Result<PkceAuthResultDto>? = null
        authHandler.authorizePkce(samplePkceRequest()) { pkceResult = it }
        assertNull(pkceResult)

        authHandler.handleAuthorizationResponse(
            AuthorizationResponse.Builder()
                .setType(AuthorizationResponse.Type.ERROR)
                .setError(AuthHandler.ERROR_AUTHENTICATION_SERVICE_UNAVAILABLE)
                .build(),
        )
        assertEquals(1, browserLaunched.size)
        assertNull(pkceResult)
        assertNotNull(authHandler.pendingOperation)

        // Browser redirect completes with full callbackUrl for Dart PKCE validation/exchange
        authHandler.completeBrowserFallback("spotify-sdk://auth?code=browser_code_99&state=csrf_state_123")
        assertEquals(
            PkceAuthResultDto(
                code = null,
                state = null,
                callbackUrl = "spotify-sdk://auth?code=browser_code_99&state=csrf_state_123",
            ),
            pkceResult?.getOrNull(),
        )
        assertNull(authHandler.pendingOperation)

        // 2. Dismissing browser fallback cancels cleanly with ERROR_AUTHENTICATION_CANCELLED
        var cancelledResult: Result<PkceAuthResultDto>? = null
        authHandler.authorizePkce(samplePkceRequest()) { cancelledResult = it }
        authHandler.handleAuthorizationResponse(
            AuthorizationResponse.Builder()
                .setType(AuthorizationResponse.Type.ERROR)
                .setError(AuthHandler.ERROR_AUTHENTICATION_SERVICE_UNAVAILABLE)
                .build(),
        )
        assertEquals(2, browserLaunched.size)
        authHandler.cancelBrowserFallbackIfPending()
        val cancelledErr = cancelledResult?.exceptionOrNull() as? FlutterError
        assertEquals(SpotifyErrorMapper.ERROR_AUTHENTICATION_CANCELLED, cancelledErr?.code)
        assertNull(authHandler.pendingOperation)

        // 3. When browser fallback cannot start, surfaces original AUTHENTICATION_SERVICE_UNAVAILABLE
        shouldStartBrowser = false
        var failedFallbackResult: Result<PkceAuthResultDto>? = null
        authHandler.authorizePkce(samplePkceRequest()) { failedFallbackResult = it }
        authHandler.handleAuthorizationResponse(
            AuthorizationResponse.Builder()
                .setType(AuthorizationResponse.Type.ERROR)
                .setError(AuthHandler.ERROR_AUTHENTICATION_SERVICE_UNAVAILABLE)
                .build(),
        )
        val fallbackErr = failedFallbackResult?.exceptionOrNull() as? FlutterError
        assertEquals(SpotifyErrorMapper.ERROR_AUTHENTICATION, fallbackErr?.code)
        assertEquals(AuthHandler.ERROR_AUTHENTICATION_SERVICE_UNAVAILABLE, fallbackErr?.message)
        assertNull(authHandler.pendingOperation)
    }

    @Test
    fun browserFallbackSessionLifecycleCapturesCallbackReturnsHostAndCancelsCleanly() {
        val hostActivity = Activity()
        val receiverActivity = Activity()
        val loginActivity = Activity()
        val returnCalls = mutableListOf<Pair<Activity, Activity>>()
        val postedRunnables = mutableListOf<Runnable>()

        val session = BrowserFallbackSession(
            mainLooperPoster = { postedRunnables.add(it) },
            returnToHostLauncher = { from, host -> returnCalls.add(from to host) },
            activityClassNameProvider = { activity ->
                when (activity) {
                    receiverActivity -> AuthHandler.REDIRECT_URI_RECEIVER_ACTIVITY
                    loginActivity -> BrowserFallbackSession.LOGIN_ACTIVITY
                    else -> "com.example.MainActivity"
                }
            },
            activityIntentDataProvider = { activity ->
                if (activity === receiverActivity) {
                    "spotify-sdk://auth?code=cb_123&state=st_456"
                } else {
                    null
                }
            },
        )

        // 1. Happy path: host pauses -> RedirectUriReceiverActivity captures URI ->
        //    LoginActivity relaunches host -> host resumes -> callback delivered.
        var capturedUrl: String? = null
        var cancelCount = 0
        val callbacks = session.createLifecycleCallbacks(
            hostActivity = hostActivity,
            onCallbackCaptured = { capturedUrl = it },
            onCancelled = { cancelCount++ },
        )
        callbacks.onActivityPaused(hostActivity)
        callbacks.onActivityCreated(receiverActivity, null)
        callbacks.onActivityCreated(loginActivity, null)
        assertEquals(1, returnCalls.size)
        assertSame(loginActivity, returnCalls.single().first)
        assertSame(hostActivity, returnCalls.single().second)

        callbacks.onActivityResumed(hostActivity)
        assertEquals("spotify-sdk://auth?code=cb_123&state=st_456", capturedUrl)
        assertEquals(0, cancelCount)

        // 2. Cancellation path: host pauses and resumes with no redirect captured.
        var cancelPathCount = 0
        val cancelCallbacks = session.createLifecycleCallbacks(
            hostActivity = hostActivity,
            onCallbackCaptured = { throw AssertionError("Should not capture callback") },
            onCancelled = { cancelPathCount++ },
        )
        cancelCallbacks.onActivityPaused(hostActivity)
        cancelCallbacks.onActivityResumed(hostActivity)
        assertEquals(1, postedRunnables.size)
        postedRunnables.removeAt(0).run()
        assertEquals(1, cancelPathCount)
    }

    @Test
    fun browserFallbackSessionLogsWarningWhenStarterThrows() {
        val warnings = mutableListOf<Pair<String, Throwable?>>()
        val fakeApp = object : android.app.Application() {
            val registered = mutableListOf<ActivityLifecycleCallbacks>()
            override fun registerActivityLifecycleCallbacks(callback: ActivityLifecycleCallbacks) {
                registered.add(callback)
            }

            override fun unregisterActivityLifecycleCallbacks(callback: ActivityLifecycleCallbacks) {
                registered.remove(callback)
            }
        }
        val hostActivity = Activity()

        val boom = IllegalStateException("Custom Tabs unavailable")
        val session = BrowserFallbackSession(
            browserHandlerStarter = { _, _ -> throw boom },
            applicationProvider = { fakeApp },
            onWarning = { message, error -> warnings.add(message to error) },
        )
        val authRequest = AuthHandler(activityProvider = { null })
            .buildPkceAuthorizationRequest(samplePkceRequest())

        assertFalse(
            session.start(
                hostActivity = hostActivity,
                authRequest = authRequest,
                onCallbackCaptured = {},
                onCancelled = {},
            ),
        )
        assertEquals(1, warnings.size)
        assertSame(boom, warnings.single().second)
        assertTrue(fakeApp.registered.isEmpty())
    }

    @Test
    fun authHandlerCheckAndSetPendingOperationFailsConcurrentOperationViaPendingOperationFail() {
        val authHandler = AuthHandler(activityProvider = { null })
        var firstResult: Result<PkceAuthResultDto>? = null
        var secondResult: Result<String>? = null

        assertTrue(authHandler.checkAndSetPendingOperation(AuthHandler.PendingOperation.PkceAuth { firstResult = it }))
        assertFalse(authHandler.checkAndSetPendingOperation(AuthHandler.PendingOperation.SwapToken { secondResult = it }))

        assertNull(firstResult)
        val err = secondResult?.exceptionOrNull() as? FlutterError
        assertNotNull(err)
        assertEquals(SpotifyErrorMapper.ERROR_PENDING_OPERATION, err?.code)
        assertTrue(err?.message?.contains("getSwapToken") == true)
        assertTrue(err?.message?.contains("authorizePkce") == true)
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
    fun playerHandlerExecutesCommandsQueriesValidationErrorsAndDisconnectedPaths() {
        val remoteManager = RemoteManager()
        val handler = PlayerHandler(remoteManager)

        // Disconnected remote fails with ERROR_SPOTIFY_APP_REMOTE_NULL.
        var disconnectedPause: Result<Unit>? = null
        handler.pause { disconnectedPause = it }
        assertEquals(
            SpotifyErrorMapper.ERROR_SPOTIFY_APP_REMOTE_NULL,
            (disconnectedPause?.exceptionOrNull() as? FlutterError)?.code,
        )

        // Blank-URI validation fails before checking connection.
        var blankPlay: Result<Unit>? = null
        handler.play("  ") { blankPlay = it }
        assertEquals(
            SpotifyErrorMapper.ERROR_PLAY,
            (blankPlay?.exceptionOrNull() as? FlutterError)?.code,
        )
        var blankQueue: Result<Unit>? = null
        handler.queue("") { blankQueue = it }
        assertEquals(
            SpotifyErrorMapper.ERROR_QUEUE,
            (blankQueue?.exceptionOrNull() as? FlutterError)?.code,
        )
        var blankSkip: Result<Unit>? = null
        handler.skipToIndex(" ", 2L) { blankSkip = it }
        assertEquals(
            SpotifyErrorMapper.ERROR_SKIP_TO_INDEX,
            (blankSkip?.exceptionOrNull() as? FlutterError)?.code,
        )

        // Connected remote: verify command success & error paths.
        val fakeRemote = FakeAppRemote(connected = true)
        remoteManager.attachAppRemote(fakeRemote)

        val commandCases = listOf<Triple<String, String, ((Result<Unit>) -> Unit) -> Unit>>(
            Triple("connectSwitchToLocalDevice", SpotifyErrorMapper.ERROR_CONNECT_SWITCH_TO_LOCAL_DEVICE) { cb ->
                handler.switchToLocalDevice(cb)
            },
            Triple("play", SpotifyErrorMapper.ERROR_PLAY) { cb -> handler.play("spotify:track:1", cb) },
            Triple("pause", SpotifyErrorMapper.ERROR_PAUSE) { cb -> handler.pause(cb) },
            Triple("queue", SpotifyErrorMapper.ERROR_QUEUE) { cb -> handler.queue("spotify:track:2", cb) },
            Triple("resume", SpotifyErrorMapper.ERROR_RESUME) { cb -> handler.resume(cb) },
            Triple("seekTo", SpotifyErrorMapper.ERROR_SEEK_TO) { cb -> handler.seekTo(12_000L, cb) },
            Triple("seekToRelativePosition", SpotifyErrorMapper.ERROR_SEEK_TO_RELATIVE_POSITION) { cb ->
                handler.seekToRelativePosition(-5_000L, cb)
            },
            Triple("setPodcastPlaybackSpeed", SpotifyErrorMapper.ERROR_SET_PODCAST_PLAYBACK_SPEED) { cb ->
                handler.setPodcastPlaybackSpeed(PodcastPlaybackSpeedDto.SPEED150, cb)
            },
            Triple("skipNext", SpotifyErrorMapper.ERROR_SKIP_NEXT) { cb -> handler.skipNext(cb) },
            Triple("skipPrevious", SpotifyErrorMapper.ERROR_SKIP_PREVIOUS) { cb -> handler.skipPrevious(cb) },
            Triple("skipToIndex", SpotifyErrorMapper.ERROR_SKIP_TO_INDEX) { cb ->
                handler.skipToIndex("spotify:playlist:1", 3L, cb)
            },
            Triple("toggleShuffle", SpotifyErrorMapper.ERROR_TOGGLE_SHUFFLE) { cb -> handler.toggleShuffle(cb) },
            Triple("setShuffle", SpotifyErrorMapper.ERROR_SET_SHUFFLE) { cb -> handler.setShuffle(true, cb) },
            Triple("toggleRepeat", SpotifyErrorMapper.ERROR_TOGGLE_REPEAT) { cb -> handler.toggleRepeat(cb) },
            Triple("setRepeat", SpotifyErrorMapper.ERROR_SET_REPEAT_MODE) { cb ->
                handler.setRepeatMode(RepeatModeDto.CONTEXT, cb)
            },
        )

        for ((expectedMethod, expectedErrorCode, invoke) in commandCases) {
            var okResult: Result<Unit>? = null
            invoke { okResult = it }
            assertEquals(expectedMethod, fakeRemote.recordedCalls.last().first)
            fakeRemote.lastCall<Empty>().complete(Empty())
            assertTrue("Expected success for $expectedMethod", okResult?.isSuccess == true)

            var errResult: Result<Unit>? = null
            invoke { errResult = it }
            fakeRemote.lastCall<Empty>().fail(RuntimeException("boom-$expectedMethod"))
            val flutterError = errResult?.exceptionOrNull() as? FlutterError
            assertEquals(expectedErrorCode, flutterError?.code)
            assertTrue(flutterError?.details.toString().contains("boom-$expectedMethod"))
        }

        // getCrossfadeState success & error
        var crossfadeResult: Result<CrossfadeStateDto?>? = null
        handler.getCrossfadeState { crossfadeResult = it }
        fakeRemote.lastCall<CrossfadeState>().complete(CrossfadeState(true, 3500))
        assertEquals(CrossfadeStateDto(isEnabled = true, duration = 3500L), crossfadeResult?.getOrNull())

        var crossfadeErr: Result<CrossfadeStateDto?>? = null
        handler.getCrossfadeState { crossfadeErr = it }
        fakeRemote.lastCall<CrossfadeState>().fail(RuntimeException("cf-err"))
        assertEquals(
            SpotifyErrorMapper.ERROR_CROSSFADE_STATE,
            (crossfadeErr?.exceptionOrNull() as? FlutterError)?.code,
        )

        // getPlayerState success & error
        val artist = Artist("Artist", "spotify:artist:1")
        val album = Album("Album", "spotify:album:1")
        val track = Track(
            artist,
            listOf(artist),
            album,
            180_000L,
            "Song",
            "spotify:track:1",
            ImageUri("spotify:image:1"),
            false,
            false,
        )
        val sdkPlayerState = PlayerState(
            track,
            false,
            1.0f,
            42_000L,
            PlayerOptions(true, Repeat.ALL),
            PlayerRestrictions(true, true, true, true, true, true),
        )
        var playerStateResult: Result<PlayerStateDto?>? = null
        handler.getPlayerState { playerStateResult = it }
        fakeRemote.lastCall<PlayerState>().complete(sdkPlayerState)
        val dto = playerStateResult?.getOrNull()
        assertNotNull(dto)
        assertEquals("Song", dto?.track?.name)
        assertEquals(42_000L, dto?.playbackPosition)
        assertEquals(RepeatModeDto.CONTEXT, dto?.playbackOptions?.repeatMode)

        var playerStateErr: Result<PlayerStateDto?>? = null
        handler.getPlayerState { playerStateErr = it }
        fakeRemote.lastCall<PlayerState>().fail(RuntimeException("ps-err"))
        assertEquals(
            SpotifyErrorMapper.ERROR_PLAYER_STATE,
            (playerStateErr?.exceptionOrNull() as? FlutterError)?.code,
        )
    }

    @Test
    fun libraryHandlerExecutesSuccessErrorValidationAndDisconnectedPaths() {
        val remoteManager = RemoteManager()
        val handler = LibraryHandler(remoteManager)

        // Disconnected
        var disconnectedCaps: Result<CapabilitiesDto?>? = null
        handler.getCapabilities { disconnectedCaps = it }
        assertEquals(
            SpotifyErrorMapper.ERROR_SPOTIFY_APP_REMOTE_NULL,
            (disconnectedCaps?.exceptionOrNull() as? FlutterError)?.code,
        )

        // Blank-URI validation
        var blankAdd: Result<Unit>? = null
        handler.addToUserLibrary("") { blankAdd = it }
        assertEquals(
            SpotifyErrorMapper.ERROR_ADD_TO_LIBRARY,
            (blankAdd?.exceptionOrNull() as? FlutterError)?.code,
        )
        var blankRemove: Result<Unit>? = null
        handler.removeFromUserLibrary("   ") { blankRemove = it }
        assertEquals(
            SpotifyErrorMapper.ERROR_REMOVE_FROM_LIBRARY,
            (blankRemove?.exceptionOrNull() as? FlutterError)?.code,
        )
        var blankState: Result<LibraryStateDto?>? = null
        handler.getLibraryState("") { blankState = it }
        assertEquals(
            SpotifyErrorMapper.ERROR_GET_LIBRARY_STATE,
            (blankState?.exceptionOrNull() as? FlutterError)?.code,
        )

        val fakeRemote = FakeAppRemote(connected = true)
        remoteManager.attachAppRemote(fakeRemote)

        // addToUserLibrary success & error
        var addOk: Result<Unit>? = null
        handler.addToUserLibrary("spotify:track:1") { addOk = it }
        fakeRemote.lastCall<Empty>().complete(Empty())
        assertTrue(addOk?.isSuccess == true)

        var addErr: Result<Unit>? = null
        handler.addToUserLibrary("spotify:track:1") { addErr = it }
        fakeRemote.lastCall<Empty>().fail(RuntimeException("add-fail"))
        assertEquals(
            SpotifyErrorMapper.ERROR_ADD_TO_LIBRARY,
            (addErr?.exceptionOrNull() as? FlutterError)?.code,
        )

        // removeFromUserLibrary success & error
        var remOk: Result<Unit>? = null
        handler.removeFromUserLibrary("spotify:track:1") { remOk = it }
        fakeRemote.lastCall<Empty>().complete(Empty())
        assertTrue(remOk?.isSuccess == true)

        var remErr: Result<Unit>? = null
        handler.removeFromUserLibrary("spotify:track:1") { remErr = it }
        fakeRemote.lastCall<Empty>().fail(RuntimeException("rem-fail"))
        assertEquals(
            SpotifyErrorMapper.ERROR_REMOVE_FROM_LIBRARY,
            (remErr?.exceptionOrNull() as? FlutterError)?.code,
        )

        // getCapabilities success & error
        var capsOk: Result<CapabilitiesDto?>? = null
        handler.getCapabilities { capsOk = it }
        fakeRemote.lastCall<Capabilities>().complete(Capabilities(true))
        assertEquals(CapabilitiesDto(canPlayOnDemand = true), capsOk?.getOrNull())

        var capsErr: Result<CapabilitiesDto?>? = null
        handler.getCapabilities { capsErr = it }
        fakeRemote.lastCall<Capabilities>().fail(RuntimeException("caps-fail"))
        assertEquals(
            SpotifyErrorMapper.ERROR_GET_CAPABILITIES,
            (capsErr?.exceptionOrNull() as? FlutterError)?.code,
        )

        // getLibraryState success & error
        var stateOk: Result<LibraryStateDto?>? = null
        handler.getLibraryState("spotify:track:1") { stateOk = it }
        fakeRemote.lastCall<LibraryState>().complete(LibraryState("spotify:track:1", true, true))
        assertEquals(
            LibraryStateDto(uri = "spotify:track:1", isSaved = true, canSave = true),
            stateOk?.getOrNull(),
        )

        var stateErr: Result<LibraryStateDto?>? = null
        handler.getLibraryState("spotify:track:1") { stateErr = it }
        fakeRemote.lastCall<LibraryState>().fail(RuntimeException("lib-fail"))
        assertEquals(
            SpotifyErrorMapper.ERROR_GET_LIBRARY_STATE,
            (stateErr?.exceptionOrNull() as? FlutterError)?.code,
        )
    }

    @Test
    fun imageHandlerExecutesSuccessNullBitmapErrorValidationAndDisconnectedPaths() {
        val remoteManager = RemoteManager()
        val encodedPng = byteArrayOf(0x89.toByte(), 0x50, 0x4E, 0x47)
        val handler = ImageHandler(remoteManager) { encodedPng }

        // Blank-URI validation
        var blankResult: Result<ByteArray?>? = null
        handler.getImage("  ", ImageDimensionDto.MEDIUM) { blankResult = it }
        assertEquals(
            SpotifyErrorMapper.ERROR_GET_IMAGE,
            (blankResult?.exceptionOrNull() as? FlutterError)?.code,
        )

        // Disconnected
        var disconnectedResult: Result<ByteArray?>? = null
        handler.getImage("spotify:image:1", ImageDimensionDto.LARGE) { disconnectedResult = it }
        assertEquals(
            SpotifyErrorMapper.ERROR_SPOTIFY_APP_REMOTE_NULL,
            (disconnectedResult?.exceptionOrNull() as? FlutterError)?.code,
        )

        val fakeRemote = FakeAppRemote(connected = true)
        remoteManager.attachAppRemote(fakeRemote)

        // Null bitmap -> Result.success(null)
        var nullBitmapResult: Result<ByteArray?>? = null
        handler.getImage("spotify:image:null", ImageDimensionDto.SMALL) { nullBitmapResult = it }
        assertEquals("getImage", fakeRemote.recordedCalls.last().first)
        assertEquals(ImageUri("spotify:image:null"), fakeRemote.recordedCalls.last().second[0])
        assertEquals(Image.Dimension.SMALL, fakeRemote.recordedCalls.last().second[1])
        fakeRemote.lastCall<Bitmap?>().complete(null)
        assertTrue(nullBitmapResult?.isSuccess == true)
        assertNull(nullBitmapResult?.getOrNull())

        // Non-null bitmap -> encoded byte array
        val unsafeField = Class.forName("sun.misc.Unsafe").getDeclaredField("theUnsafe")
        unsafeField.isAccessible = true
        val unsafe = unsafeField.get(null)
        val stubBitmap = unsafe.javaClass
            .getMethod("allocateInstance", Class::class.java)
            .invoke(unsafe, Bitmap::class.java) as Bitmap
        var bitmapResult: Result<ByteArray?>? = null
        handler.getImage("spotify:image:ok", ImageDimensionDto.THUMBNAIL) { bitmapResult = it }
        fakeRemote.lastCall<Bitmap?>().complete(stubBitmap)
        assertArrayEquals(encodedPng, bitmapResult?.getOrNull())

        // SDK error -> ERROR_GET_IMAGE
        var errResult: Result<ByteArray?>? = null
        handler.getImage("spotify:image:err", ImageDimensionDto.MEDIUM) { errResult = it }
        fakeRemote.lastCall<Bitmap?>().fail(RuntimeException("img-fail"))
        assertEquals(
            SpotifyErrorMapper.ERROR_GET_IMAGE,
            (errResult?.exceptionOrNull() as? FlutterError)?.code,
        )
    }

    @Test
    fun contentHandlerExecutesSuccessAndErrorPathsWithFakeCallResults() {
        val remoteManager = RemoteManager()
        val fakeRemote = FakeAppRemote(connected = true)
        remoteManager.attachAppRemote(fakeRemote)
        val handler = ContentHandler(remoteManager)

        val sdkItem = ListItem(
            "id_1",
            "spotify:playlist:123",
            ImageUri("spotify:image:abc"),
            "Discover Weekly",
            "Updated Monday",
            true,
            true,
        )
        val sdkListItems = ListItems(20, 0, 1, arrayOf(sdkItem))

        // getRecommendedContentItems success & error
        var recOk: Result<List<ContentItemDto>>? = null
        handler.getRecommendedContentItems(ContentTypeDto.FITNESS) { recOk = it }
        assertEquals(ContentApi.ContentType.FITNESS, fakeRemote.recordedCalls.last().second[0])
        fakeRemote.lastCall<ListItems>().complete(sdkListItems)
        assertEquals(1, recOk?.getOrNull()?.size)
        assertEquals("Discover Weekly", recOk?.getOrNull()?.single()?.title)

        var recErr: Result<List<ContentItemDto>>? = null
        handler.getRecommendedContentItems(ContentTypeDto.DEFAULT_TYPE) { recErr = it }
        fakeRemote.lastCall<ListItems>().fail(RuntimeException("rec-fail"))
        assertEquals(
            SpotifyErrorMapper.ERROR_GET_RECOMMENDED_CONTENT_ITEMS,
            (recErr?.exceptionOrNull() as? FlutterError)?.code,
        )

        // getChildrenOfContentItem clamps limit/offset and handles success & error
        val itemDto = SpotifyDtoMapper.toContentItemDto(sdkItem)
        var childrenOk: Result<List<ContentItemDto>>? = null
        handler.getChildrenOfContentItem(itemDto, 0L, -5L) { childrenOk = it }
        assertEquals(1, fakeRemote.recordedCalls.last().second[1])
        assertEquals(0, fakeRemote.recordedCalls.last().second[2])
        fakeRemote.lastCall<ListItems>().complete(sdkListItems)
        assertEquals(1, childrenOk?.getOrNull()?.size)

        var childrenErr: Result<List<ContentItemDto>>? = null
        handler.getChildrenOfContentItem(itemDto, 10L, 0L) { childrenErr = it }
        fakeRemote.lastCall<ListItems>().fail(RuntimeException("children-fail"))
        assertEquals(
            SpotifyErrorMapper.ERROR_GET_CHILDREN_OF_CONTENT_ITEM,
            (childrenErr?.exceptionOrNull() as? FlutterError)?.code,
        )

        // playContentItem success & error
        var playOk: Result<Unit>? = null
        handler.playContentItem(itemDto) { playOk = it }
        fakeRemote.lastCall<Empty>().complete(Empty())
        assertTrue(playOk?.isSuccess == true)

        var playErr: Result<Unit>? = null
        handler.playContentItem(itemDto) { playErr = it }
        fakeRemote.lastCall<Empty>().fail(RuntimeException("play-content-fail"))
        assertEquals(
            SpotifyErrorMapper.ERROR_PLAY_CONTENT_ITEM,
            (playErr?.exceptionOrNull() as? FlutterError)?.code,
        )
    }
}
