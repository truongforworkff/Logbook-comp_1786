package com.comp1786.room.features.notifications.data;

import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.content.pm.PackageManager;
import android.os.Build;

import androidx.core.app.NotificationCompat;
import androidx.core.app.NotificationManagerCompat;
import androidx.core.content.ContextCompat;

import com.comp1786.room.R;
import com.comp1786.room.features.account.logic.AdminAccess;
import com.google.firebase.messaging.FirebaseMessagingService;
import com.google.firebase.messaging.RemoteMessage;

public final class AdminMessageService extends FirebaseMessagingService {
    @Override
    public void onNewToken(String token) {
        AdminNotifications.save(token);
    }

    @Override
    public void onMessageReceived(RemoteMessage message) {
        if (!AdminAccess.verified()) return;
        if (Build.VERSION.SDK_INT >= 33
                && ContextCompat.checkSelfPermission(
                                this, android.Manifest.permission.POST_NOTIFICATIONS)
                        != PackageManager.PERMISSION_GRANTED) return;
        var notification = message.getNotification();
        if (notification == null) return;
        NotificationManager manager = getSystemService(NotificationManager.class);
        if (Build.VERSION.SDK_INT >= 26)
            manager.createNotificationChannel(
                    new NotificationChannel(
                            "eventa_messages",
                            getString(R.string.notification_channel),
                            NotificationManager.IMPORTANCE_HIGH));
        NotificationCompat.Builder builder =
                new NotificationCompat.Builder(this, "eventa_messages")
                        .setSmallIcon(R.mipmap.ic_launcher)
                        .setContentTitle(notification.getTitle())
                        .setContentText(notification.getBody())
                        .setAutoCancel(true);
        NotificationManagerCompat.from(this)
                .notify(java.util.Objects.hashCode(message.getMessageId()), builder.build());
    }
}
