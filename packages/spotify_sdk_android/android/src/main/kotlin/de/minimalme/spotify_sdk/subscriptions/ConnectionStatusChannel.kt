package de.minimalme.spotify_sdk.subscriptions

import de.minimalme.spotify_sdk.ConnectionStatusDto
import de.minimalme.spotify_sdk.SpotifySdkApiPigeonEventSink

class ConnectionStatusChannel {

    private var eventSink: SpotifySdkApiPigeonEventSink<ConnectionStatusDto>? = null

    fun emit(status: ConnectionStatusDto) {
        eventSink?.success(status)
    }

    fun clearSink() {
        eventSink = null
    }

    fun listen(sink: SpotifySdkApiPigeonEventSink<ConnectionStatusDto>): AutoCloseable {
        eventSink = sink
        return AutoCloseable {
            if (eventSink === sink) {
                eventSink = null
            }
        }
    }
}
