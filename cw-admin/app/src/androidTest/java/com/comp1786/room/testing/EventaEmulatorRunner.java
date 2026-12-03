package com.comp1786.room.testing;

import androidx.test.runner.AndroidJUnitRunner;

import com.google.firebase.FirebaseApp;
import com.google.firebase.FirebaseOptions;
import com.google.firebase.auth.FirebaseAuth;
import com.google.firebase.firestore.FirebaseFirestore;
import com.google.firebase.firestore.FirebaseFirestoreSettings;

/** Routes all instrumentation traffic away from the deployed Firebase project. */
public final class EventaEmulatorRunner extends AndroidJUnitRunner {
    @Override public void onStart() {
        var context = getTargetContext();
        var initialized = FirebaseApp.getApps(context).stream()
                .filter(app -> FirebaseApp.DEFAULT_APP_NAME.equals(app.getName()))
                .findFirst();
        initialized.ifPresent(FirebaseApp::delete);

        FirebaseApp app = FirebaseApp.initializeApp(context, new FirebaseOptions.Builder()
                .setProjectId("demo-eventa")
                .setApplicationId("1:123:android:test")
                .setApiKey("fake-emulator-api-key")
                .build());
        FirebaseAuth.getInstance(app).useEmulator("10.0.2.2", 9099);
        FirebaseFirestore cloud = FirebaseFirestore.getInstance(app);
        cloud.setFirestoreSettings(new FirebaseFirestoreSettings.Builder()
                .setPersistenceEnabled(false)
                .build());
        cloud.useEmulator("10.0.2.2", 8086);
        super.onStart();
    }
}
