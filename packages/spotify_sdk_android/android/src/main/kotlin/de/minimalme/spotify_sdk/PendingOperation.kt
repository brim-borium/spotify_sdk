package de.minimalme.spotify_sdk

data class PendingOperation(
    val methodName: String,
    val callback: (Result<String>) -> Unit,
)
