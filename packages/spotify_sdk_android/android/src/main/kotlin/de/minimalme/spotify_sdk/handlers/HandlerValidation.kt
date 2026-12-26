package de.minimalme.spotify_sdk.handlers

import de.minimalme.spotify_sdk.FlutterError

internal fun <T> requireNonBlank(
    value: String,
    errorCode: String,
    errorMessage: String,
    callback: (Result<T>) -> Unit,
): Boolean {
    if (value.isBlank()) {
        callback(Result.failure(FlutterError(errorCode, errorMessage, "")))
        return false
    }
    return true
}
