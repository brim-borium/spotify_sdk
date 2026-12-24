package de.minimalme.spotify_sdk

sealed class PendingOperation(val methodName: String) {
    abstract fun fail(error: FlutterError)

    class SwapToken(
        val callback: (Result<String>) -> Unit,
    ) : PendingOperation("getSwapToken") {
        override fun fail(error: FlutterError) {
            callback(Result.failure(error))
        }
    }

    class PkceAuth(
        val callback: (Result<PkceAuthResultDto>) -> Unit,
    ) : PendingOperation("authorizePkce") {
        override fun fail(error: FlutterError) {
            callback(Result.failure(error))
        }
    }
}
