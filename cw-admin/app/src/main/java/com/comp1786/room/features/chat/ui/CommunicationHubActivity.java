package com.comp1786.room.features.chat.ui;

import android.content.Intent;
import android.os.Bundle;
import android.widget.ArrayAdapter;

import androidx.appcompat.app.AlertDialog;
import androidx.appcompat.app.AppCompatActivity;

import com.comp1786.room.R;
import com.comp1786.room.databinding.CommunicationHubScreenBinding;
import com.comp1786.room.features.account.logic.AdminAccess;
import com.comp1786.room.features.notifications.data.AdminNotifications;
import com.google.firebase.firestore.*;

import java.util.ArrayList;
import java.util.List;

public final class CommunicationHubActivity extends AppCompatActivity {
    private CommunicationHubScreenBinding binding;
    private ListenerRegistration listener;
    private List<DocumentSnapshot> records = new ArrayList<>();
    private final com.comp1786.room.features.chat.data.CommunicationRepository repository =
            new com.comp1786.room.features.chat.data.CommunicationRepository();
    private String mode = "conversations";

    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        if (!AdminAccess.require(this)) return;
        binding = CommunicationHubScreenBinding.inflate(getLayoutInflater());
        setContentView(binding.getRoot());
        binding.back.setOnClickListener(v -> finish());
        binding.inbox.setOnClickListener(v -> load("conversations"));
        binding.accounts.setOnClickListener(v -> load("users"));
        binding.groups.setOnClickListener(v -> load("groups"));
        binding.signOut.setOnClickListener(v -> AdminNotifications.signOut(this));
        binding.notifications.setOnClickListener(
                v -> {
                    if (android.os.Build.VERSION.SDK_INT >= 33)
                        requestPermissions(
                                new String[] {android.Manifest.permission.POST_NOTIFICATIONS}, 10);
                    AdminNotifications.register();
                });
        binding.list.setOnItemClickListener(
                (parent, view, position, id) -> open(records.get(position)));
    }

    @Override
    protected void onStart() {
        super.onStart();
        if (binding != null) load(mode);
    }

    private void load(String collection) {
        mode = collection;
        if (listener != null) listener.remove();
        binding.status.setText(R.string.communication_loading);
        listener =
                repository
                        .inbox(collection)
                        .addSnapshotListener(
                                (snapshot, error) -> {
                                    if (error != null || snapshot == null) {
                                        binding.status.setText(R.string.communication_failed);
                                        return;
                                    }
                                    records = snapshot.getDocuments();
                                    var labels = new ArrayList<String>();
                                    for (var row : records)
                                        labels.add(
                                                (row.getString("name") == null
                                                                ? row.getId()
                                                                : row.getString("name"))
                                                        + (collection.equals("users")
                                                                ? " · " + row.getString("role")
                                                                : ""));
                                    binding.list.setAdapter(
                                            new ArrayAdapter<>(
                                                    this,
                                                    android.R.layout.simple_list_item_1,
                                                    labels));
                                    binding.status.setText(Integer.toString(labels.size()));
                                });
    }

    private void open(DocumentSnapshot row) {
        if (mode.equals("users")) {
            changeRole(row);
            return;
        }
        if (mode.equals("groups")) {
            startActivity(
                    new Intent(this, GroupSettingsActivity.class)
                            .putExtra("eventId", row.getId())
                            .putExtra("name", row.getString("name")));
            return;
        }
        startActivity(
                new Intent(this, ChatActivity.class)
                        .putExtra("path", "conversations/" + row.getId())
                        .putExtra("title", row.getId()));
    }

    private void changeRole(DocumentSnapshot user) {
        if ("admin".equals(user.getString("role"))) return;
        String[] roles = {"participant", "speaker", "manager"};
        new AlertDialog.Builder(this)
                .setTitle(R.string.account_roles)
                .setItems(
                        roles,
                        (dialog, index) ->
                                repository
                                        .changeRole(user, roles[index])
                                        .addOnFailureListener(
                                                error ->
                                                        binding.status.setText(
                                                                R.string.communication_failed)))
                .show();
    }

    @Override
    protected void onStop() {
        if (listener != null) listener.remove();
        super.onStop();
    }
}
