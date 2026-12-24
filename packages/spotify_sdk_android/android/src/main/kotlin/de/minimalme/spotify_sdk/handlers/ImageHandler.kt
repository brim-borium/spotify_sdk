package de.minimalme.spotify_sdk.handlers

import android.graphics.Bitmap
import com.spotify.protocol.types.ImageUri
import de.minimalme.spotify_sdk.FlutterError
import de.minimalme.spotify_sdk.ImageDimensionDto
import de.minimalme.spotify_sdk.RemoteManager
import de.minimalme.spotify_sdk.SpotifyDtoMapper
import de.minimalme.spotify_sdk.SpotifyErrorMapper
import java.io.ByteArrayOutputStream

class ImageHandler(private val remoteManager: RemoteManager) {

    fun getImage(
        imageUri: String,
        dimension: ImageDimensionDto,
        callback: (Result<ByteArray?>) -> Unit,
    ) {
        if (imageUri.isBlank()) {
            callback(
                Result.failure(
                    FlutterError(
                        SpotifyErrorMapper.ERROR_GET_IMAGE,
                        "imageUri is not set",
                        "",
                    ),
                ),
            )
            return
        }
        val sdkDimension = SpotifyDtoMapper.toSdkDimension(dimension)
        remoteManager.withAppRemote(callback) { remote ->
            remote.imagesApi.getImage(ImageUri(imageUri), sdkDimension)
                .setResultCallback { bitmap ->
                    if (bitmap == null) {
                        callback(Result.success(null))
                        return@setResultCallback
                    }
                    val stream = ByteArrayOutputStream()
                    bitmap.compress(Bitmap.CompressFormat.PNG, 100, stream)
                    callback(Result.success(stream.toByteArray()))
                }
                .setErrorCallback { throwable ->
                    callback(
                        Result.failure(
                            FlutterError(
                                SpotifyErrorMapper.ERROR_GET_IMAGE,
                                "error when getting image: $imageUri",
                                throwable.toString(),
                            ),
                        ),
                    )
                }
        }
    }
}
