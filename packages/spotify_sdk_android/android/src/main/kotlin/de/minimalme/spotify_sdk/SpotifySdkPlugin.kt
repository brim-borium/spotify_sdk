package de.minimalme.spotify_sdk

import android.app.Activity
import android.content.Context
import android.content.Intent
import de.minimalme.spotify_sdk.handlers.AuthHandler
import de.minimalme.spotify_sdk.handlers.ContentHandler
import de.minimalme.spotify_sdk.handlers.ImageHandler
import de.minimalme.spotify_sdk.handlers.LibraryHandler
import de.minimalme.spotify_sdk.handlers.PlayerHandler
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.PluginRegistry

class SpotifySdkPlugin internal constructor(
    val remoteManager: RemoteManager = RemoteManager(),
    authHandlerFactory: (() -> Activity?) -> AuthHandler = { AuthHandler(it) },
) : SpotifyHostApi,
    FlutterPlugin,
    ActivityAware,
    PluginRegistry.ActivityResultListener {

    constructor() : this(RemoteManager())

    private var activityBinding: ActivityPluginBinding? = null
    val authHandler: AuthHandler = authHandlerFactory { activityBinding?.activity }
    val playerHandler = PlayerHandler(remoteManager)
    val libraryHandler = LibraryHandler(remoteManager)
    val imageHandler = ImageHandler(remoteManager)
    val contentHandler = ContentHandler(remoteManager)

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        registerApi(binding.binaryMessenger, binding.applicationContext)
    }

    internal fun registerApi(binaryMessenger: BinaryMessenger, applicationContext: Context?) {
        remoteManager.applicationContext = applicationContext
        SpotifyHostApi.setUp(binaryMessenger, this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        unregisterApi(binding.binaryMessenger)
    }

    internal fun unregisterApi(binaryMessenger: BinaryMessenger) {
        SpotifyHostApi.setUp(binaryMessenger, null)
        remoteManager.teardown()
        authHandler.clearPendingOperation()
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activityBinding = binding
        binding.addActivityResultListener(this)
    }

    override fun onDetachedFromActivityForConfigChanges() {
        activityBinding?.removeActivityResultListener(this)
        activityBinding = null
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        activityBinding = binding
        binding.addActivityResultListener(this)
    }

    override fun onDetachedFromActivity() {
        activityBinding?.removeActivityResultListener(this)
        activityBinding = null
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        return authHandler.onActivityResult(requestCode, resultCode, data)
    }

    // Auth & Session
    override fun connectToSpotifyRemote(
        request: ConnectRequestDto,
        callback: (Result<Boolean>) -> Unit,
    ) = remoteManager.connect(request, callback)

    override fun authorizePkce(
        request: PkceAuthRequestDto,
        callback: (Result<PkceAuthResultDto>) -> Unit,
    ) = authHandler.authorizePkce(request, callback)

    override fun getSwapToken(
        request: SwapTokenRequestDto,
        callback: (Result<String>) -> Unit,
    ) = authHandler.getSwapToken(request, callback)

    override fun isSpotifyInstalled(): Boolean = remoteManager.isSpotifyInstalled()

    override fun disconnect(callback: (Result<Boolean>) -> Unit) =
        remoteManager.disconnect(callback)

    // Playback & Controls
    override fun getCrossFadeState(callback: (Result<CrossfadeStateDto?>) -> Unit) =
        playerHandler.getCrossfadeState(callback)

    override fun getPlayerState(callback: (Result<PlayerStateDto?>) -> Unit) =
        playerHandler.getPlayerState(callback)

    override fun queue(spotifyUri: String, callback: (Result<Unit>) -> Unit) =
        playerHandler.queue(spotifyUri, callback)

    override fun play(spotifyUri: String, asRadio: Boolean, callback: (Result<Unit>) -> Unit) =
        playerHandler.play(spotifyUri, callback)

    override fun pause(callback: (Result<Unit>) -> Unit) = playerHandler.pause(callback)

    override fun resume(callback: (Result<Unit>) -> Unit) = playerHandler.resume(callback)

    override fun setPodcastPlaybackSpeed(
        speed: PodcastPlaybackSpeedDto,
        callback: (Result<Unit>) -> Unit,
    ) = playerHandler.setPodcastPlaybackSpeed(speed, callback)

    override fun skipNext(callback: (Result<Unit>) -> Unit) = playerHandler.skipNext(callback)

    override fun skipPrevious(callback: (Result<Unit>) -> Unit) = playerHandler.skipPrevious(callback)

    override fun skipToIndex(
        spotifyUri: String,
        trackIndex: Long,
        callback: (Result<Unit>) -> Unit,
    ) = playerHandler.skipToIndex(spotifyUri, trackIndex, callback)

    override fun seekTo(positionedMilliseconds: Long, callback: (Result<Unit>) -> Unit) =
        playerHandler.seekTo(positionedMilliseconds, callback)

    override fun seekToRelativePosition(
        relativeMilliseconds: Long,
        callback: (Result<Unit>) -> Unit,
    ) = playerHandler.seekToRelativePosition(relativeMilliseconds, callback)

    override fun switchToLocalDevice(callback: (Result<Unit>) -> Unit) =
        playerHandler.switchToLocalDevice(callback)

    override fun toggleShuffle(callback: (Result<Unit>) -> Unit) =
        playerHandler.toggleShuffle(callback)

    override fun toggleRepeat(callback: (Result<Unit>) -> Unit) =
        playerHandler.toggleRepeat(callback)

    override fun setShuffle(shuffle: Boolean, callback: (Result<Unit>) -> Unit) =
        playerHandler.setShuffle(shuffle, callback)

    override fun setRepeatMode(repeatMode: RepeatModeDto, callback: (Result<Unit>) -> Unit) =
        playerHandler.setRepeatMode(repeatMode, callback)

    // Library & Cover Art
    override fun addToLibrary(spotifyUri: String, callback: (Result<Unit>) -> Unit) =
        libraryHandler.addToUserLibrary(spotifyUri, callback)

    override fun removeFromLibrary(spotifyUri: String, callback: (Result<Unit>) -> Unit) =
        libraryHandler.removeFromUserLibrary(spotifyUri, callback)

    override fun getCapabilities(callback: (Result<CapabilitiesDto?>) -> Unit) =
        libraryHandler.getCapabilities(callback)

    override fun getLibraryState(
        spotifyUri: String,
        callback: (Result<LibraryStateDto?>) -> Unit,
    ) = libraryHandler.getLibraryState(spotifyUri, callback)

    override fun getImage(
        imageUri: String,
        dimension: ImageDimensionDto,
        callback: (Result<ByteArray?>) -> Unit,
    ) = imageHandler.getImage(imageUri, dimension, callback)

    // Content API
    override fun getRecommendedContentItems(
        contentType: ContentTypeDto,
        callback: (Result<List<ContentItemDto>>) -> Unit,
    ) = contentHandler.getRecommendedContentItems(contentType, callback)

    override fun getChildrenOfContentItem(
        item: ContentItemDto,
        limit: Long,
        offset: Long,
        callback: (Result<List<ContentItemDto>>) -> Unit,
    ) = contentHandler.getChildrenOfContentItem(item, limit, offset, callback)

    override fun playContentItem(
        item: ContentItemDto,
        callback: (Result<Unit>) -> Unit,
    ) = contentHandler.playContentItem(item, callback)

    // Event Streams
    override fun subscribePlayerContext(
        sink: SpotifySdkApiPigeonEventSink<PlayerContextDto>,
    ): AutoCloseable = remoteManager.playerContextStreamHandler.listen(sink)

    override fun subscribePlayerState(
        sink: SpotifySdkApiPigeonEventSink<PlayerStateDto>,
    ): AutoCloseable = remoteManager.playerStateStreamHandler.listen(sink)

    override fun subscribeConnectionStatus(
        sink: SpotifySdkApiPigeonEventSink<ConnectionStatusDto>,
    ): AutoCloseable = remoteManager.connectionStatusStreamHandler.listen(sink)

    override fun subscribeCapabilities(
        sink: SpotifySdkApiPigeonEventSink<CapabilitiesDto>,
    ): AutoCloseable = remoteManager.capabilitiesStreamHandler.listen(sink)

    override fun subscribeUserStatus(
        sink: SpotifySdkApiPigeonEventSink<UserStatusDto>,
    ): AutoCloseable = remoteManager.userStatusStreamHandler.listen(sink)
}
