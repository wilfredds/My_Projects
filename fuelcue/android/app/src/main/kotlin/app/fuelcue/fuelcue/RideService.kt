package app.fuelcue.fuelcue

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat
import androidx.core.content.ContextCompat

/**
 * The ride's foreground service. It runs from the start of a ride to its
 * end, with GPS or without it, and does three things:
 *  - shows the ongoing "FuelCue is coaching your ride" notification, in the
 *    rider's language (the words come from Dart);
 *  - keeps the process alive when the window is gone, so the Dart isolate
 *    in MainActivity's cached engine keeps coaching;
 *  - holds a partial wake lock, so the ride's one-second timer keeps
 *    ticking with the screen off.
 *
 * Its type is "location" when the rider allowed location, which also keeps
 * the GPS updates allowed in the background, and "health" otherwise (a
 * fitness ride timed without GPS). Types exist from Android 10; "health"
 * from Android 14.
 *
 * Start and stop both arrive as commands, so they are handled in the order
 * they were sent: a stop never reaches the service before the start it
 * follows has called startForeground.
 *
 * Every stop names its own start id (stopSelf(startId), never a bare
 * stopSelf()). A start sent with startForegroundService obliges the
 * service to call startForeground; if the service is brought down while
 * such a start is still queued, Android kills the app ("did not then call
 * startForeground"), ending the very ride the service is there to protect.
 * stopSelf(startId) is ignored when a newer start has arrived since, so
 * "stop, then start again at once" leaves the service up for that start.
 */
class RideService : Service() {
    private var wakeLock: PowerManager.WakeLock? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent == null || intent.action != ACTION_START) {
            // A stop, or a restart Android made up on its own (none is asked
            // for: START_NOT_STICKY).
            stopRide(startId)
            return START_NOT_STICKY
        }
        val location = intent.getBooleanExtra(EXTRA_LOCATION, false) && hasLocationPermission()
        createChannel(
            intent.getStringExtra(EXTRA_CHANNEL_NAME) ?: "FuelCue",
            intent.getStringExtra(EXTRA_CHANNEL_DESCRIPTION),
        )
        val notification = buildNotification(
            intent.getStringExtra(EXTRA_TITLE) ?: "",
            intent.getStringExtra(EXTRA_BODY) ?: "",
        )
        if (!enterForeground(notification, location)) {
            // Every type was refused, which leaves nothing to keep alive.
            // stopSelf(startId) still lets a newer start through.
            stopRide(startId)
            return START_NOT_STICKY
        }
        holdWakeLock()
        return START_NOT_STICKY
    }

    /**
     * Calls startForeground, which a start sent with startForegroundService
     * must do. When the location type is refused (location revoked between
     * the check and the call, or Android's while-in-use rules), it falls
     * back to the type that needs no runtime permission, so the ride goes on
     * as a timer rather than the service being stopped with a start
     * outstanding. Returns false only when that fails too.
     */
    private fun enterForeground(notification: Notification, location: Boolean): Boolean {
        try {
            ServiceCompat.startForeground(this, NOTIFICATION_ID, notification, foregroundType(location))
            return true
        } catch (e: RuntimeException) {
            if (!location) return false
        }
        return try {
            ServiceCompat.startForeground(this, NOTIFICATION_ID, notification, foregroundType(false))
            true
        } catch (e: RuntimeException) {
            false
        }
    }

    // Swiping FuelCue out of Recents leaves the ride running on purpose:
    // the rider ends it with End ride, never by tidying the task list.
    // (android:stopWithTask is false by default.)

    override fun onDestroy() {
        releaseWakeLock()
        super.onDestroy()
    }

    /**
     * Ends the ride's command [startId]. When a newer start is already
     * queued, Android ignores stopSelf(startId) and that start puts the
     * notification and the wake lock back a moment later.
     */
    private fun stopRide(startId: Int) {
        releaseWakeLock()
        ServiceCompat.stopForeground(this, ServiceCompat.STOP_FOREGROUND_REMOVE)
        stopSelf(startId)
    }

    private fun foregroundType(location: Boolean): Int = when {
        Build.VERSION.SDK_INT < Build.VERSION_CODES.Q -> 0
        location -> ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE ->
            ServiceInfo.FOREGROUND_SERVICE_TYPE_HEALTH
        // Android 10 to 13 need no type for a service without location.
        else -> 0
    }

    private fun hasLocationPermission(): Boolean =
        ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_FINE_LOCATION) ==
            PackageManager.PERMISSION_GRANTED ||
            ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_COARSE_LOCATION) ==
            PackageManager.PERMISSION_GRANTED

    /** Created, or renamed when the rider's language has changed. */
    private fun createChannel(name: String, description: String?) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val channel = NotificationChannel(CHANNEL_ID, name, NotificationManager.IMPORTANCE_LOW)
        if (description != null) channel.description = description
        channel.setShowBadge(false)
        getSystemService(NotificationManager::class.java)?.createNotificationChannel(channel)
    }

    private fun buildNotification(title: String, body: String): Notification {
        val open = packageManager.getLaunchIntentForPackage(packageName)?.let {
            PendingIntent.getActivity(
                this,
                0,
                it,
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
        }
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(applicationInfo.icon)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setContentIntent(open)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setShowWhen(false)
            .setCategory(NotificationCompat.CATEGORY_SERVICE)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setForegroundServiceBehavior(NotificationCompat.FOREGROUND_SERVICE_IMMEDIATE)
            .build()
    }

    private fun holdWakeLock() {
        val lock = wakeLock
            ?: (getSystemService(Context.POWER_SERVICE) as PowerManager)
                .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, WAKE_LOCK_TAG)
                .also {
                    it.setReferenceCounted(false)
                    wakeLock = it
                }
        // A ceiling, so a lock that is somehow never released cannot drain
        // the battery for days. Each start renews it.
        lock.acquire(WAKE_LOCK_LIMIT_MS)
    }

    private fun releaseWakeLock() {
        wakeLock?.let { if (it.isHeld) it.release() }
        wakeLock = null
    }

    companion object {
        private const val ACTION_START = "app.fuelcue.fuelcue.ride.START"
        private const val ACTION_STOP = "app.fuelcue.fuelcue.ride.STOP"
        private const val EXTRA_TITLE = "title"
        private const val EXTRA_BODY = "body"
        private const val EXTRA_CHANNEL_NAME = "channelName"
        private const val EXTRA_CHANNEL_DESCRIPTION = "channelDescription"
        private const val EXTRA_LOCATION = "location"
        private const val CHANNEL_ID = "fuelcue.ride"
        private const val NOTIFICATION_ID = 4200
        private const val WAKE_LOCK_TAG = "FuelCue:ride"
        private const val WAKE_LOCK_LIMIT_MS = 24L * 60 * 60 * 1000

        /** Returns false when Android refused to start the service. */
        fun start(
            context: Context,
            title: String,
            body: String,
            channelName: String,
            channelDescription: String,
            location: Boolean,
        ): Boolean {
            val intent = Intent(context, RideService::class.java)
                .setAction(ACTION_START)
                .putExtra(EXTRA_TITLE, title)
                .putExtra(EXTRA_BODY, body)
                .putExtra(EXTRA_CHANNEL_NAME, channelName)
                .putExtra(EXTRA_CHANNEL_DESCRIPTION, channelDescription)
                .putExtra(EXTRA_LOCATION, location)
            return try {
                ContextCompat.startForegroundService(context, intent)
                true
            } catch (e: RuntimeException) {
                false
            }
        }

        /**
         * Sent as a command, not with stopService, so it is handled after
         * any start still on its way (see the class comment).
         */
        fun stop(context: Context) {
            try {
                context.startService(Intent(context, RideService::class.java).setAction(ACTION_STOP))
            } catch (e: RuntimeException) {
                // Not allowed from the background with no service running,
                // which means there is nothing to stop.
            }
        }
    }
}
