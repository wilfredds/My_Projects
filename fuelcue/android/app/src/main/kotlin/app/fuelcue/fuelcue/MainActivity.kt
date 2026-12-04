package app.fuelcue.fuelcue

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.BatteryManager
import android.os.PowerManager
import android.os.SystemClock
import android.provider.Settings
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
                    "batteryUnrestricted" -> result.success(batteryUnrestricted(app))
                    "openBatterySettings" -> result.success(openBatterySettings(app))
                    "batteryLevel" -> result.success(batteryLevel(app))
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

        /**
         * True when Android leaves FuelCue out of battery optimisation (Doze
         * and app standby), or cannot say.
         */
        private fun batteryUnrestricted(context: Context): Boolean {
            val power = context.getSystemService(Context.POWER_SERVICE) as? PowerManager
                ?: return true
            return power.isIgnoringBatteryOptimizations(context.packageName)
        }

        /** The battery's charge in percent, or null when it cannot say. */
        private fun batteryLevel(context: Context): Int? {
            val battery = context.getSystemService(Context.BATTERY_SERVICE) as? BatteryManager
                ?: return null
            val level = battery.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY)
            return if (level in 0..100) level else null
        }

        /**
         * Opens the phone's list of apps under battery optimisation, where the
         * rider can choose "Don't optimise" (or "Unrestricted") for FuelCue.
         *
         * Deliberately not ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS: that
         * one-tap prompt needs the REQUEST_IGNORE_BATTERY_OPTIMIZATIONS
         * permission, which Play only allows for a few kinds of app. This list
         * needs no permission. Some phones lack it; FuelCue's own page in
         * Settings (which has a Battery entry) is the fallback.
         */
        private fun openBatterySettings(app: Context): Boolean {
            val context: Context = current?.get() ?: app
            val list = Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
            val details = Intent(
                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                Uri.fromParts("package", app.packageName, null),
            )
            for (intent in listOf(list, details)) {
                if (context !is Activity) intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                try {
                    context.startActivity(intent)
                    return true
                } catch (e: ActivityNotFoundException) {
                    // Try the next one.
                } catch (e: SecurityException) {
                    // Try the next one.
                }
            }
            return false
        }
    }
}
