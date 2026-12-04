package app.fuelcue.fuelcue

import android.content.Context
import android.os.SystemClock
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.plugin.common.MethodChannel
import java.lang.ref.WeakReference

/**
 * The app's only window.
 *
 * Its FlutterEngine, and with it the Dart isolate that runs the ride (the
 * engine, the one-second timer, voice and vibration), is kept in
 * [FlutterEngineCache] instead of belonging to this Activity. Swiping
 * FuelCue out of Recents, or anything else that destroys the Activity, no
 * longer destroys the ride: the process stays alive through [RideService],
 * and opening the app again attaches a new Activity to the same engine.
 */
class MainActivity : FlutterActivity() {

    /** Created once per process, the first time a window needs it. */
    override fun provideFlutterEngine(context: Context): FlutterEngine {
        val cache = FlutterEngineCache.getInstance()
        return cache.get(ENGINE_ID)
            ?: FlutterEngine(context.applicationContext).also { cache.put(ENGINE_ID, it) }
    }

    /** The engine outlives this Activity: see the class comment. */
    override fun shouldDestroyEngineWithHost(): Boolean = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        // Plugins were registered when the engine was built.
        super.configureFlutterEngine(flutterEngine)
        current = WeakReference(this)
        val app = applicationContext
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "startRide" -> result.success(
                        RideService.start(
                            app,
                            title = call.argument<String>("title") ?: "",
                            body = call.argument<String>("body") ?: "",
                            channelName = call.argument<String>("channelName") ?: "FuelCue",
                            channelDescription = call.argument<String>("channelDescription") ?: "",
                            location = call.argument<Boolean>("location") ?: false,
                        ),
                    )
                    "stopRide" -> {
                        RideService.stop(app)
                        result.success(null)
                    }
                    "sinceBoot" -> result.success(SystemClock.elapsedRealtime())
                    "moveTaskToBack" -> result.success(current?.get()?.moveTaskToBack(true) ?: false)
                    else -> result.notImplemented()
                }
            }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        if (current?.get() === this) current = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onDestroy() {
        val messenger = flutterEngine?.dartExecutor?.binaryMessenger
        // Detaches the plugins from this Activity. geolocator stops its
        // location updates when that happens, even though the engine lives on.
        super.onDestroy()
        // Dart asks for them again; RideService keeps location allowed
        // without a window.
        messenger?.let { MethodChannel(it, CHANNEL).invokeMethod("activityGone", null) }
    }

    companion object {
        private const val ENGINE_ID = "fuelcue"
        private const val CHANNEL = "app.fuelcue/ride"

        /** The Activity the engine is attached to now, if any. */
        private var current: WeakReference<MainActivity>? = null
    }
}
