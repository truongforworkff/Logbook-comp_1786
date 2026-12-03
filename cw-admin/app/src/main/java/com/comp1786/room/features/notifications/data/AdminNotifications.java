package com.comp1786.room.features.notifications.data;

import android.app.Activity;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.os.Build;
import android.widget.Toast;

import androidx.core.app.NotificationManagerCompat;

import com.comp1786.room.R;
import com.comp1786.room.features.account.logic.AdminAccess;
import com.comp1786.room.features.account.ui.LoginActivity;
import com.google.android.gms.tasks.Task;
import com.google.android.gms.tasks.Tasks;
import com.google.firebase.FirebaseApp;
import com.google.firebase.auth.FirebaseAuth;
import com.google.firebase.firestore.DocumentReference;
import com.google.firebase.firestore.FirebaseFirestore;
import com.google.firebase.messaging.FirebaseMessaging;

import java.util.Map;
import java.util.UUID;

public final class AdminNotifications {
    private AdminNotifications() {}

    private static Context context() {
        return FirebaseApp.getInstance().getApplicationContext();
    }

    private static SharedPreferences preferences() {
        return context().getSharedPreferences("eventa_push", Context.MODE_PRIVATE);
    }

    private static DocumentReference device(String uid) {
        var prefs = preferences();
        String id = prefs.getString("device", "");
        if (id.isEmpty()) {
            id = UUID.randomUUID().toString();
            prefs.edit().putString("device", id).apply();
        }
        return FirebaseFirestore.getInstance().document("users/" + uid + "/devices/" + id);
    }

    public static boolean enabled() {
        return preferences().getBoolean("enabled", false);
    }

    public static void resume() {
        if (enabled() && NotificationManagerCompat.from(context()).areNotificationsEnabled()) register();
    }

    public static Task<Void> register() {
        var user = FirebaseAuth.getInstance().getCurrentUser();
        if (user == null || !AdminAccess.verified()
                || !NotificationManagerCompat.from(context()).areNotificationsEnabled()) {
            return Tasks.forException(new IllegalStateException("Notifications not available"));
        }
        if (Build.VERSION.SDK_INT >= 26) {
            context().getSystemService(NotificationManager.class).createNotificationChannel(
                    new NotificationChannel("eventa_messages", context().getString(R.string.notification_channel),
                            NotificationManager.IMPORTANCE_HIGH));
        }
        String uid = user.getUid();
        return FirebaseMessaging.getInstance().getToken().onSuccessTask(token -> {
            var active = FirebaseAuth.getInstance().getCurrentUser();
            if (active == null || !uid.equals(active.getUid()) || !AdminAccess.verified()) {
                return Tasks.forException(new IllegalStateException("Admin session changed"));
            }
            return device(uid).set(Map.of("token", token));
        }).onSuccessTask(result -> {
            preferences().edit().putBoolean("enabled", true).apply();
            return Tasks.forResult(null);
        });
    }

    public static void save(String token) {
        var user = FirebaseAuth.getInstance().getCurrentUser();
        if (enabled() && user != null && AdminAccess.verified()) {
            device(user.getUid()).set(Map.of("token", token));
        }
    }

    public static void signOut(Activity activity) {
        var user = FirebaseAuth.getInstance().getCurrentUser();
        if (user == null || !enabled()) {
            exit(activity);
            return;
        }
        device(user.getUid()).delete()
                .onSuccessTask(result -> FirebaseMessaging.getInstance().deleteToken())
                .addOnCompleteListener(task -> {
                    if (task.isSuccessful()) exit(activity);
                    else Toast.makeText(activity, R.string.communication_failed, Toast.LENGTH_LONG).show();
                });
    }

    private static void exit(Activity activity) {
        preferences().edit().remove("enabled").apply();
        AdminAccess.signOut();
        activity.startActivity(new Intent(activity, LoginActivity.class)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TASK));
        activity.finish();
    }
}
