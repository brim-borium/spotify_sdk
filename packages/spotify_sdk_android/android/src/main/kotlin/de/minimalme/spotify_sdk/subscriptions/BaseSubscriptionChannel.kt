package de.minimalme.spotify_sdk.subscriptions

import com.spotify.protocol.client.Subscription
import de.minimalme.spotify_sdk.SpotifySdkApiPigeonEventSink

abstract class BaseSubscriptionChannel<Api : Any, SdkEvent : Any, Dto : Any>(
    private var api: Api? = null,
    private val errorCode: String,
    private val errorMessage: String,
) {

    private var eventSink: SpotifySdkApiPigeonEventSink<Dto>? = null
    private var subscription: Subscription<SdkEvent>? = null
    private var failedApi: Api? = null

    protected abstract fun createSubscription(api: Api): Subscription<SdkEvent>
    protected abstract fun mapEvent(event: SdkEvent): Dto

    fun attachApi(newApi: Api?) {
        api = newApi
        if (newApi == null || newApi !== failedApi) {
            failedApi = null
        }
        if (newApi == null) {
            cancelSubscription()
        } else {
            val sink = eventSink
            if (sink != null && newApi !== failedApi) {
                subscribe(newApi, sink)
            }
        }
    }

    fun listen(sink: SpotifySdkApiPigeonEventSink<Dto>): AutoCloseable {
        eventSink = sink
        val currentApi = api
        if (currentApi != null && currentApi !== failedApi) {
            subscribe(currentApi, sink)
        }
        return AutoCloseable {
            if (eventSink === sink) {
                cancelSubscription()
                eventSink = null
            }
        }
    }

    private fun subscribe(currentApi: Api, sink: SpotifySdkApiPigeonEventSink<Dto>) {
        cancelSubscription()
        val sub = createSubscription(currentApi)
        sub.setEventCallback { event ->
            sink.success(mapEvent(event))
        }
        sub.setErrorCallback { throwable ->
            failedApi = currentApi
            cancelSubscription()
            sink.error(errorCode, errorMessage, throwable.toString())
        }
        subscription = sub
    }

    private fun cancelSubscription() {
        subscription?.cancel()
        subscription = null
    }
}
