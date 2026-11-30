package com.comp1786.room.features.account.logic;

import android.app.Activity;
import android.content.Intent;

import com.comp1786.room.features.account.ui.LoginActivity;
import com.google.firebase.auth.FirebaseAuth;
import com.google.firebase.firestore.FirebaseFirestore;
import com.google.firebase.firestore.ListenerRegistration;

public final class AdminAccess {
    private static String verifiedUid = "";
    private static ListenerRegistration profileListener;

    private AdminAccess() {}

    public static boolean verified() {
        var user = FirebaseAuth.getInstance().getCurrentUser();
        return user != null && user.getUid().equals(verifiedUid);
    }

    public static void accept(String uid) {
        verifiedUid = uid;
        if (profileListener != null) profileListener.remove();
        profileListener =
                FirebaseFirestore.getInstance()
                        .document("users/" + uid)
                        .addSnapshotListener(
                                (profile, error) -> {
                                    if (error != null
                                            || profile == null
                                            || !"admin".equals(profile.getString("role")))
                                        signOut();
                                });
    }

    public static void signOut() {
        verifiedUid = "";
        if (profileListener != null) {
            profileListener.remove();
            profileListener = null;
        }
        FirebaseAuth.getInstance().signOut();
    }

    public static boolean require(Activity activity) {
        if (verified()) return true;
        activity.startActivity(
                new Intent(activity, LoginActivity.class)
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TASK));
        activity.finish();
        return false;
    }
}
