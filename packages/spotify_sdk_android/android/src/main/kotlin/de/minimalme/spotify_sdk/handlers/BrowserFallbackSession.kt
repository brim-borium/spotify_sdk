package de.minimalme.spotify_sdk.handlers

import android.app.Activity
import android.app.Application
import android.content.Intent
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.util.Log
import com.spotify.sdk.android.auth.AuthorizationRequest
import com.spotify.sdk.android.auth.browser.BrowserAuthHandler

/**
 * Coordinates the Android Chrome Custom Tabs / browser PKCE fallback lifecycle
 * when native Spotify app SSO returns `AUTHENTICATION_SERVICE_UNAVAILABLE`.
 *
 * Captures the redirect URI delivered to `RedirectUriReceiverActivity`, brings
 * the host [Activity] back to the foreground when `LoginActivity` completes,
 * and signals either callback completion or user cancellation cleanly.
 */
internal class BrowserFallbackSession(
    private val browserHandlerStarter: (Activity, AuthorizationRequest) -> BrowserAuthHandler? =
        { activity, request ->
            val handler = BrowserAuthHandler()
            if (handler.start(activity, request)) handler else null
        },
    private val mainLooperPoster: (Runnable) -> Unit = { runnable ->
        Handler(Looper.getMainLooper()).post(runnable)
    },
    private val returnToHostLauncher: (Activity, Activity) -> Unit = { fromActivity, hostActivity ->
        val returnIntent = Intent(fromActivity, hostActivity.javaClass).apply {
            addFlags(
                Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP,
            )
        }
        fromActivity.startActivity(returnIntent)
    },
    private val activityClassNameProvider: (Activity) -> String = { it.javaClass.name },
    private val activityIntentDataProvider: (Activity) -> String? = { it.intent?.data?.toString() },
    private val applicationProvider: (Activity) -> Application? = { it.application },
    private val onWarning: (String, Throwable?) -> Unit = { message, error ->
        if (error != null) {
            Log.w(LOGGING_TAG, message, error)
        } else {
            Log.w(LOGGING_TAG, message)
        }
    },
) {
    private var activeBrowserAuthHandler: BrowserAuthHandler? = null
    private var activeLifecycleCallbacks: Application.ActivityLifecycleCallbacks? = null
    private var registeredApplication: Application? = null

    fun start(
        hostActivity: Activity,
        authRequest: AuthorizationRequest,
        onCallbackCaptured: (String) -> Unit,
        onCancelled: () -> Unit,
    ): Boolean {
        val application = applicationProvider(hostActivity) ?: return false
        cleanup()

        val callbacks = createLifecycleCallbacks(
            hostActivity = hostActivity,
            onCallbackCaptured = onCallbackCaptured,
            onCancelled = onCancelled,
        )

        application.registerActivityLifecycleCallbacks(callbacks)
        registeredApplication = application
        activeLifecycleCallbacks = callbacks

        return try {
            val startedHandler = browserHandlerStarter(hostActivity, authRequest)
            if (startedHandler == null) {
                cleanup()
                false
            } else {
                activeBrowserAuthHandler = startedHandler
                true
            }
        } catch (e: Exception) {
            onWarning("Failed to launch browser/Custom Tabs fallback", e)
            cleanup()
            false
        }
    }

    internal fun createLifecycleCallbacks(
        hostActivity: Activity,
        onCallbackCaptured: (String) -> Unit,
        onCancelled: () -> Unit,
    ): Application.ActivityLifecycleCallbacks = object : Application.ActivityLifecycleCallbacks {
        private var hostPaused = false
        private var capturedCallbackUrl: String? = null
        private var returnLaunched = false

        private fun bringHostToFront(fromActivity: Activity) {
            if (returnLaunched) {
                return
            }
            returnLaunched = true
            returnToHostLauncher(fromActivity, hostActivity)
        }

        override fun onActivityCreated(activity: Activity, savedInstanceState: Bundle?) {
            val className = activityClassNameProvider(activity)
            if (className == AuthHandler.REDIRECT_URI_RECEIVER_ACTIVITY) {
                val callbackUri = activityIntentDataProvider(activity)
                if (callbackUri != null) {
                    capturedCallbackUrl = callbackUri
                }
            } else if (className == LOGIN_ACTIVITY && capturedCallbackUrl != null) {
                // RedirectUriReceiverActivity forwards to LoginActivity (which exits
                // immediately because callingActivity is null, leaving Custom Tabs
                // visible on top of MainActivity). Relaunch hostActivity with
                // CLEAR_TOP | SINGLE_TOP from the foreground LoginActivity so Custom
                // Tabs closes cleanly and MainActivity resumes in the foreground
                // before Dart sends the /api/token HTTPS request.
                bringHostToFront(activity)
            }
        }

        override fun onActivityStarted(activity: Activity) = Unit

        override fun onActivityResumed(activity: Activity) {
            if (activity === hostActivity) {
                val callbackUrl = capturedCallbackUrl
                if (callbackUrl != null) {
                    onCallbackCaptured(callbackUrl)
                } else if (hostPaused) {
                    mainLooperPoster(
                        Runnable {
                            val lateCallbackUrl = capturedCallbackUrl
                            if (lateCallbackUrl != null) {
                                onCallbackCaptured(lateCallbackUrl)
                            } else {
                                onCancelled()
                            }
                        },
                    )
                }
            }
        }

        override fun onActivityPaused(activity: Activity) {
            if (activity === hostActivity) {
                hostPaused = true
            }
        }

        override fun onActivityStopped(activity: Activity) = Unit
        override fun onActivitySaveInstanceState(activity: Activity, outState: Bundle) = Unit

        override fun onActivityDestroyed(activity: Activity) {
            if (activity === hostActivity) {
                onCancelled()
            }
        }
    }

    fun cleanup() {
        activeLifecycleCallbacks?.let { callbacks ->
            registeredApplication?.unregisterActivityLifecycleCallbacks(callbacks)
        }
        activeLifecycleCallbacks = null
        registeredApplication = null
        activeBrowserAuthHandler?.stop()
        activeBrowserAuthHandler = null
    }

    companion object {
        private const val LOGGING_TAG = "spotify_sdk"
        internal const val LOGIN_ACTIVITY = "com.spotify.sdk.android.auth.LoginActivity"
    }
}
