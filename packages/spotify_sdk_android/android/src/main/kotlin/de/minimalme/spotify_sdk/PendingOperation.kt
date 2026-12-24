package de.minimalme.spotify_sdk

sealed class PendingOperation(val methodName: String) {
    class SwapToken(
        val callback: (Result<String>) -> Unit,
    ) : PendingOperation("getSwapToken")

    class PkceAuth(
        val callback: (Result<PkceAuthResultDto>) -> Unit,
    ) : PendingOperation("authorizePkce")
}
