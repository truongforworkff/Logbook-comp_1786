package com.comp1786.room.features.notifications.data;

import android.app.Activity;
import android.content.Context;
import android.content.Intent;

import com.comp1786.room.features.account.logic.AdminAccess;
import com.comp1786.room.features.account.ui.LoginActivity;
import com.google.firebase.auth.FirebaseAuth;
import com.google.firebase.firestore.FirebaseFirestore;
import com.google.firebase.messaging.FirebaseMessaging;

import java.util.Map;
import java.util.UUID;

public final class AdminNotifications {
    private AdminNotifications() {}

    private static String device() {
        Context context = com.google.firebase.FirebaseApp.getInstance().getApplicationContext();
        var prefs = context.getSharedPreferences("eventa_push", Context.MODE_PRIVATE);
        String id = prefs.getString("device", "");
        if (id.isEmpty()) {
            id = UUID.randomUUID().toString();
            prefs.edit().putString("device", id).apply();
        }
        return id;
    }

    public static void resume() {
        Context context = com.google.firebase.FirebaseApp.getInstance().getApplicationContext();
        if (context.getSharedPreferences("eventa_push", Context.MODE_PRIVATE)
                .getBoolean("enabled", false)) register();
    }

    public static void register() {
        if (!AdminAccess.verified()) return;
        Context context = com.google.firebase.FirebaseApp.getInstance().getApplicationContext();
        if (android.os.Build.VERSION.SDK_INT >= 26)
            context.getSystemService(android.app.NotificationManager.class)
                    .createNotificationChannel(
                            new android.app.NotificationChannel(
                                    "eventa_messages",
                                    context.getString(
                                            com.comp1786.room.R.string.notification_channel),
                                    android.app.NotificationManager.IMPORTANCE_HIGH));
        context.getSharedPreferences("eventa_push", Context.MODE_PRIVATE)
                .edit()
                .putBoolean("enabled", true)
                .apply();
        FirebaseMessaging.getInstance().getToken().addOnSuccessListener(AdminNotifications::save);
    }

    public static void save(String token) {
        var user = FirebaseAuth.getInstance().getCurrentUser();
        if (user == null || !AdminAccess.verified()) return;
        FirebaseFirestore.getInstance()
                .document("users/" + user.getUid() + "/devices/" + device())
                .set(Map.of("token", token));
    }

    public static void signOut(Activity activity) {
        var user = FirebaseAuth.getInstance().getCurrentUser();
        if (user == null) {
            exit(activity);
            return;
        }
        FirebaseFirestore.getInstance()
                .document("users/" + user.getUid() + "/devices/" + device())
                .delete()
                .addOnCompleteListener(
                        task -> {
                            if (!task.isSuccessful()) {
                                android.widget.Toast.makeText(
                                                activity,
                                                com.comp1786.room.R.string.communication_failed,
                                                android.widget.Toast.LENGTH_LONG)
                                        .show();
                                return;
                            }
                            FirebaseMessaging.getInstance()
                                    .deleteToken()
                                    .addOnCompleteListener(
                                            deleted -> {
                                                if (deleted.isSuccessful()) exit(activity);
                                                else
                                                    android.widget.Toast.makeText(
                                                                    activity,
                                                                    com.comp1786.room.R.string
                                                                            .communication_failed,
                                                                    android.widget.Toast
                                                                            .LENGTH_LONG)
                                                            .show();
                                            });
                        });
    }

    private static void exit(Activity activity) {
        AdminAccess.signOut();
        activity.startActivity(
                new Intent(activity, LoginActivity.class)
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TASK));
        activity.finish();
    }
}
