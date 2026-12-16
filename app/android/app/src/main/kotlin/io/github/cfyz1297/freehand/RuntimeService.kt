package io.github.cfyz1297.freehand

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.graphics.drawable.Icon
import android.os.Build
import android.os.IBinder

/** Keeps the app process (and therefore the Freehand child process) alive while a turn runs. */
class RuntimeService : Service() {
    companion object {
        private const val CHANNEL = "freehand_engine"
        private const val ID = 41
        const val ACTION_STOP = "io.github.cfyz1297.freehand.action.STOP_RUNTIME"

        fun start(context: Context) {
            val intent = Intent(context, RuntimeService::class.java)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
        }

        fun stop(context: Context) {
            context.stopService(Intent(context, RuntimeService::class.java))
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        createChannel()
        val open = PendingIntent.getActivity(
            this, 0, Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val stop = PendingIntent.getBroadcast(
            this,
            1,
            Intent(this, RuntimeStopReceiver::class.java).setAction(ACTION_STOP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val stopAction = Notification.Action.Builder(
            Icon.createWithResource(this, R.drawable.ic_stop),
            getString(R.string.notification_stop),
            stop,
        ).build()
        val notification: Notification = Notification.Builder(this, CHANNEL)
            .setContentTitle("Freehand is running")
            .setContentText("Your agent and its Linux files are ready on this phone")
            .setSmallIcon(android.R.drawable.stat_notify_sync)
            .setContentIntent(open)
            .setOngoing(true)
            .setCategory(Notification.CATEGORY_SERVICE)
            .addAction(stopAction)
            .build()
        startForeground(ID, notification)
        return START_NOT_STICKY
    }

    private fun createChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = getSystemService(NotificationManager::class.java)
        if (manager.getNotificationChannel(CHANNEL) == null) {
            manager.createNotificationChannel(
                NotificationChannel(CHANNEL, "Freehand engine", NotificationManager.IMPORTANCE_LOW).apply {
                    description = "Keeps the on-device agent alive"
                    setShowBadge(false)
                },
            )
        }
    }
}

/** Stops the engine from the persistent notification's Stop action. */
class RuntimeStopReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != RuntimeService.ACTION_STOP) return
        RuntimeController.get(context.applicationContext).stopAsync {}
    }
}
