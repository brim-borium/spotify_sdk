package de.minimalme.spotify_sdk.handlers

import android.graphics.Bitmap
import com.spotify.protocol.types.ImageUri
import de.minimalme.spotify_sdk.ImageDimensionDto
import de.minimalme.spotify_sdk.RemoteManager
import de.minimalme.spotify_sdk.SpotifyDtoMapper
import de.minimalme.spotify_sdk.SpotifyErrorMapper
import java.io.ByteArrayOutputStream

class ImageHandler internal constructor(
    private val remoteManager: RemoteManager,
    private val encodeBitmap: (Bitmap) -> ByteArray = defaultEncodeBitmap,
) {
    constructor(remoteManager: RemoteManager) : this(remoteManager, defaultEncodeBitmap)

    fun getImage(
        imageUri: String,
        dimension: ImageDimensionDto,
        callback: (Result<ByteArray?>) -> Unit,
    ) {
        if (!remoteManager.requireNonBlank(
                imageUri,
                SpotifyErrorMapper.ERROR_GET_IMAGE,
                "imageUri is not set",
                callback,
            )
        ) {
            return
        }
        val sdkDimension = SpotifyDtoMapper.toSdkDimension(dimension)
        remoteManager.executeQuery(
            SpotifyErrorMapper.ERROR_GET_IMAGE,
            "error when getting image: $imageUri",
            callback,
            { it.imagesApi.getImage(ImageUri(imageUri), sdkDimension) },
        ) { bitmap -> bitmap?.let(encodeBitmap) }
    }

    private companion object {
        val defaultEncodeBitmap: (Bitmap) -> ByteArray = { bitmap ->
            val stream = ByteArrayOutputStream()
            bitmap.compress(Bitmap.CompressFormat.PNG, 100, stream)
            stream.toByteArray()
        }
    }
}
