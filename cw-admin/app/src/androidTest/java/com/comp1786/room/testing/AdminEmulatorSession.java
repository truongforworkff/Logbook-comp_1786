package com.comp1786.room.testing;

import androidx.test.platform.app.InstrumentationRegistry;

import com.comp1786.room.features.account.logic.AdminAccess;
import com.google.android.gms.tasks.Tasks;
import com.google.firebase.FirebaseApp;
import com.google.firebase.auth.FirebaseAuth;
import com.google.firebase.firestore.FirebaseFirestore;
import com.google.firebase.firestore.Source;

import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.util.UUID;
import java.util.concurrent.TimeUnit;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertNotNull;
import static org.junit.Assert.assertTrue;

/** Sets up an actual Admin account in the disposable Firebase emulators for UI tests. */
public final class AdminEmulatorSession {
    private static final String DOCUMENTS =
            "http://10.0.2.2:8086/v1/projects/demo-eventa/databases/(default)/documents";

    private AdminEmulatorSession() {}

    public static void signIn() throws Exception {
        assertEquals("demo-eventa", FirebaseApp.getInstance().getOptions().getProjectId());
        var auth = FirebaseAuth.getInstance();
        var result = Tasks.await(auth.createUserWithEmailAndPassword(
                "ui-" + UUID.randomUUID() + "@eventa.test", "emulator-password"),
                20, TimeUnit.SECONDS);
        var user = result.getUser();
        assertNotNull(user);
        String uid = user.getUid();
        createProfile(uid);

        var profile = Tasks.await(FirebaseFirestore.getInstance()
                .document("users/" + uid).get(Source.SERVER), 20, TimeUnit.SECONDS);
        assertEquals("admin", profile.getString("role"));
        InstrumentationRegistry.getInstrumentation()
                .runOnMainSync(() -> AdminAccess.accept(uid));
    }

    public static void signOut() {
        InstrumentationRegistry.getInstrumentation().runOnMainSync(AdminAccess::signOut);
    }

    private static void createProfile(String uid) throws Exception {
        HttpURLConnection connection = (HttpURLConnection)
                new URL(DOCUMENTS + "/users/" + uid).openConnection();
        connection.setRequestMethod("PATCH");
        connection.setRequestProperty("Authorization", "Bearer owner");
        connection.setRequestProperty("Content-Type", "application/json");
        connection.setConnectTimeout(10000);
        connection.setReadTimeout(10000);
        connection.setDoOutput(true);
        try {
            String profile = "{\"fields\":{\"name\":{\"stringValue\":\"UI Test\"},"
                    + "\"role\":{\"stringValue\":\"admin\"}}}";
            try (var stream = connection.getOutputStream()) {
                stream.write(profile.getBytes(StandardCharsets.UTF_8));
            }
            int status = connection.getResponseCode();
            assertTrue("Could not create emulator profile: " + status, status >= 200 && status < 300);
        } finally {
            connection.disconnect();
        }
    }
}
