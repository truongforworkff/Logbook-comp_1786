package com.comp1786.room.features.chat.ui;

import android.os.Bundle;
import android.view.View;
import android.widget.ArrayAdapter;

import androidx.appcompat.app.AppCompatActivity;

import com.comp1786.room.R;
import com.comp1786.room.databinding.ChatScreenBinding;
import com.comp1786.room.features.account.logic.AdminAccess;
import com.comp1786.room.features.chat.data.ChatRepository;
import com.google.firebase.firestore.ListenerRegistration;

import java.util.ArrayList;
import java.util.Collections;

public final class ChatActivity extends AppCompatActivity {
    private ChatScreenBinding binding;
    private ChatRepository repository;
    private ListenerRegistration listener;

    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        if (!AdminAccess.require(this)) return;
        binding = ChatScreenBinding.inflate(getLayoutInflater());
        setContentView(binding.getRoot());
        String path = getIntent().getStringExtra("path");
        if (path == null || !path.matches("(groups|conversations)/[^/]+")) {
            finish();
            return;
        }
        repository = new ChatRepository(path);
        binding.title.setText(getIntent().getStringExtra("title"));
        binding.back.setOnClickListener(v -> finish());
        binding.announcement.setVisibility(path.startsWith("groups/") ? View.VISIBLE : View.GONE);
        binding.send.setOnClickListener(v -> send());
    }

    @Override
    protected void onStart() {
        super.onStart();
        if (repository == null) return;
        listener =
                repository
                        .recent()
                        .addSnapshotListener(
                                (snapshot, error) -> {
                                    if (error != null || snapshot == null) {
                                        binding.error.setText(R.string.communication_failed);
                                        return;
                                    }
                                    var rows = new ArrayList<String>();
                                    for (var message : snapshot)
                                        rows.add(
                                                message.getString("kind")
                                                        + " · "
                                                        + message.getString("senderId")
                                                        + "\n"
                                                        + message.getString("text"));
                                    Collections.reverse(rows);
                                    binding.messages.setAdapter(
                                            new ArrayAdapter<>(
                                                    this,
                                                    android.R.layout.simple_list_item_1,
                                                    rows));
                                    if (!rows.isEmpty())
                                        binding.messages.setSelection(rows.size() - 1);
                                });
    }

    private void send() {
        String text = binding.message.getText().toString().trim();
        if (text.isEmpty()) return;
        binding.send.setEnabled(false);
        try {
            repository
                    .send(text, binding.announcement.isChecked())
                    .addOnCompleteListener(
                            task -> {
                                binding.send.setEnabled(true);
                                if (task.isSuccessful()) binding.message.setText("");
                                else binding.error.setText(R.string.communication_failed);
                            });
        } catch (IllegalArgumentException error) {
            binding.send.setEnabled(true);
            binding.error.setText(R.string.communication_failed);
        }
    }

    @Override
    protected void onStop() {
        if (listener != null) listener.remove();
        super.onStop();
    }
}
