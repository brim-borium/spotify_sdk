package de.minimalme.spotify_sdk.subscriptions

import de.minimalme.spotify_sdk.ConnectionStatusDto
import de.minimalme.spotify_sdk.SpotifySdkApiPigeonEventSink
import kotlinx.event.SetEvent

class ConnectionStatusChannel(connStatusStream: SetEvent<ConnectionStatusDto>) {

    private var eventSink: SpotifySdkApiPigeonEventSink<ConnectionStatusDto>? = null

    init {
        connStatusStream += { event ->
            eventSink?.success(event)
        }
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
