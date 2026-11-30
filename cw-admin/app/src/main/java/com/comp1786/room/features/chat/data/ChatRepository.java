package com.comp1786.room.features.chat.data;

import com.google.android.gms.tasks.Task;
import com.google.firebase.auth.FirebaseAuth;
import com.google.firebase.firestore.*;

import java.util.Map;

public final class ChatRepository {
    private final CollectionReference messages;

    public ChatRepository(String path) {
        if (!path.matches("(groups|conversations)/[^/]+"))
            throw new IllegalArgumentException("Invalid conversation");
        messages = FirebaseFirestore.getInstance().collection(path + "/messages");
    }

    public Query recent() {
        return messages.orderBy("sentAt", Query.Direction.DESCENDING).limit(100);
    }

    public Task<DocumentReference> send(String text, boolean announcement) {
        var user = FirebaseAuth.getInstance().getCurrentUser();
        String trimmed = text.trim();
        if (user == null || trimmed.isEmpty() || trimmed.length() > 2000)
            throw new IllegalArgumentException("Invalid message");
        return messages.add(
                Map.of(
                        "senderId",
                        user.getUid(),
                        "text",
                        trimmed,
                        "kind",
                        announcement ? "announcement" : "message",
                        "sentAt",
                        FieldValue.serverTimestamp()));
    }
}
