package com.comp1786.room.features.waitlist.data;

import com.google.android.gms.tasks.Task;
import com.google.firebase.firestore.DocumentReference;
import com.google.firebase.firestore.FieldValue;
import com.google.firebase.firestore.FirebaseFirestore;
import com.google.firebase.firestore.Query;
import java.util.Map;

public final class WaitlistRepository {
    private final FirebaseFirestore db = FirebaseFirestore.getInstance();
    private final DocumentReference queue;

    public WaitlistRepository(String eventId) {
        queue = db.collection("waitlists").document(eventId);
    }

    public DocumentReference queue() {
        return queue;
    }

    public Query waiting() {
        return queue.collection("entries")
                .whereEqualTo("status", "waiting")
                .orderBy("queuedAt")
                .limit(50);
    }

    public Task<Void> setOpen(boolean open) {
        return queue.set(Map.of("open", open));
    }

    public Task<Boolean> approve(String uid) {
        DocumentReference entry = queue.collection("entries").document(uid);
        return db.runTransaction(transaction -> {
            if (!"waiting".equals(transaction.get(entry).getString("status"))) return false;
            transaction.update(entry, Map.of(
                    "status", "approved",
                    "approvedAt", FieldValue.serverTimestamp()));
            return true;
        });
    }
}
