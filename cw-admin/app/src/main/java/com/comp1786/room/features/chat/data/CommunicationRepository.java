package com.comp1786.room.features.chat.data;

import com.google.android.gms.tasks.Task;
import com.google.firebase.firestore.*;

import java.util.*;

public final class CommunicationRepository {
    private final FirebaseFirestore db = FirebaseFirestore.getInstance();

    public DocumentReference group(String eventId) {
        return db.collection("groups").document(eventId);
    }

    public Query invitations(String eventId) {
        return db.collection("invites").whereEqualTo("groupId", eventId);
    }

    public DocumentReference groupHost(String eventId) {
        return db.collection("group_hosts").document(eventId);
    }

    public DocumentReference user(String userId) {
        return db.collection("users").document(userId);
    }

    public Query speakers() {
        return db.collection("users").whereEqualTo("role", "speaker").limit(100);
    }

    public Task<Void> assignSpeaker(String eventId, String userId) {
        var host = groupHost(eventId);
        return userId == null ? host.delete() : host.set(Map.of("speakerUid", userId));
    }

    public Query managers() {
        return db.collection("users").whereEqualTo("role", "manager").limit(100);
    }

    public Query inbox(String collection) {
        if (!Arrays.asList("users", "conversations", "groups").contains(collection))
            throw new IllegalArgumentException("Invalid section");
        return db.collection(collection).limit(100);
    }

    public Task<Void> changeRole(DocumentSnapshot user, String role) {
        if (!Arrays.asList("participant", "speaker", "manager").contains(role))
            throw new IllegalArgumentException("Invalid role");
        return user.getReference().update("role", role);
    }

    public Task<Void> saveGroup(String id, String name, boolean enabled, boolean joinFromEvent, List<String> managers) {
        if (managers.size() > 20 || name.isEmpty() || name.length() > 120)
            throw new IllegalArgumentException("Invalid group");
        return group(id).set(Map.of("name", name, "enabled", enabled, "managers", managers, "joinFromEvent", joinFromEvent));
    }

    public Task<String> rotateInvitation(String id) {
        return invitations(id)
                .get()
                .continueWithTask(
                        found -> {
                            if (!found.isSuccessful())
                                throw Objects.requireNonNull(found.getException());
                            if (found.getResult().size() > 400)
                                throw new IllegalStateException("Too many invitation records");
                            String token =
                                    UUID.randomUUID().toString().replace("-", "")
                                            + UUID.randomUUID().toString().replace("-", "");
                            WriteBatch batch = db.batch();
                            for (var row : found.getResult()) batch.delete(row.getReference());
                            batch.set(
                                    db.collection("invites").document(token),
                                    Map.of("groupId", id));
                            return batch.commit()
                                    .continueWith(
                                            done -> {
                                                if (!done.isSuccessful())
                                                    throw Objects.requireNonNull(
                                                            done.getException());
                                                return token;
                                            });
                        });
    }
}
