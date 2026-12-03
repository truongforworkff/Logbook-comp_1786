package com.comp1786.room.features.waitlist.ui;

import android.os.Bundle;
import android.view.View;
import android.widget.ArrayAdapter;
import androidx.appcompat.app.AlertDialog;
import androidx.appcompat.app.AppCompatActivity;
import androidx.core.view.ViewCompat;
import androidx.core.view.WindowInsetsCompat;
import com.comp1786.room.R;
import com.comp1786.room.databinding.WaitlistScreenBinding;
import com.comp1786.room.features.waitlist.data.WaitlistRepository;
import com.google.firebase.firestore.DocumentSnapshot;
import com.google.firebase.firestore.MetadataChanges;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;

public final class WaitlistActivity extends AppCompatActivity {
    private WaitlistScreenBinding binding;
    private WaitlistRepository repository;
    private ArrayAdapter<String> adapter;
    private List<DocumentSnapshot> waiting = Collections.emptyList();
    private boolean open, available, queueLoaded, busy;
    private boolean configError, entriesError;

    @Override protected void onCreate(Bundle state) {
        super.onCreate(state);
        String eventId = getIntent().getStringExtra("eventId");
        if (eventId == null || eventId.isBlank()) {
            finish();
            return;
        }
        binding = WaitlistScreenBinding.inflate(getLayoutInflater());
        setContentView(binding.getRoot());
        ViewCompat.setOnApplyWindowInsetsListener(binding.getRoot(), (view, insets) -> {
            var bars = insets.getInsets(WindowInsetsCompat.Type.systemBars());
            view.setPadding(bars.left, bars.top, bars.right, bars.bottom);
            return insets;
        });
        repository = new WaitlistRepository(eventId);
        binding.eventName.setText(getIntent().getStringExtra("name"));
        binding.back.setOnClickListener(view -> finish());
        binding.toggle.setOnClickListener(view -> toggle());
        binding.approve.setOnClickListener(view -> confirmNext());
        adapter = new ArrayAdapter<>(this, android.R.layout.simple_list_item_1, new ArrayList<>());
        binding.entries.setAdapter(adapter);
        render();
    }

    @Override protected void onStart() {
        super.onStart();
        if (repository == null) return;
        repository.queue().addSnapshotListener(this, MetadataChanges.INCLUDE, (snapshot, error) -> {
            configError = error != null;
            available = snapshot != null && !snapshot.getMetadata().isFromCache();
            if (available) open = Boolean.TRUE.equals(snapshot.getBoolean("open"));
            render();
        });
        repository.waiting().addSnapshotListener(this, MetadataChanges.INCLUDE, (snapshot, error) -> {
            entriesError = error != null;
            queueLoaded = snapshot != null && !snapshot.getMetadata().isFromCache();
            waiting = queueLoaded ? snapshot.getDocuments() : Collections.emptyList();
            adapter.clear();
            for (int index = 0; index < waiting.size(); index++) {
                adapter.add(getString(R.string.waitlist_entry_number, index + 1,
                        waiting.get(index).getString("name")));
            }
            render();
        });
    }

    private void render() {
        binding.toggle.setText(open ? R.string.waitlist_close : R.string.waitlist_open);
        binding.toggle.setEnabled(available && !busy);
        binding.approve.setEnabled(queueLoaded && !waiting.isEmpty() && !busy);
        binding.state.setText(configError || entriesError ? R.string.waitlist_error
                : !available || !queueLoaded ? R.string.waitlist_loading
                : open ? R.string.waitlist_accepting : R.string.waitlist_closed);
        binding.empty.setVisibility(queueLoaded && waiting.isEmpty() ? View.VISIBLE : View.GONE);
    }

    private void toggle() {
        if (busy || !available) return;
        busy = true;
        render();
        repository.setOpen(!open).addOnCompleteListener(task -> {
            if (isFinishing() || isDestroyed()) return;
            busy = false;
            if (!task.isSuccessful()) {
                new AlertDialog.Builder(this).setMessage(R.string.waitlist_error)
                        .setPositiveButton(android.R.string.ok, null).show();
            }
            render();
        });
    }

    private void confirmNext() {
        if (busy || waiting.isEmpty()) return;
        DocumentSnapshot first = waiting.get(0);
        new AlertDialog.Builder(this)
                .setTitle(R.string.waitlist_approve_next)
                .setMessage(getString(R.string.waitlist_approve_confirm, first.getString("name")))
                .setNegativeButton(android.R.string.cancel, null)
                .setPositiveButton(R.string.waitlist_approve, (dialog, which) -> approve(first))
                .show();
    }

    private void approve(DocumentSnapshot first) {
        if (busy || waiting.isEmpty() || !waiting.get(0).getId().equals(first.getId())) return;
        busy = true;
        render();
        repository.approve(first.getId()).addOnCompleteListener(task -> {
            if (isFinishing() || isDestroyed()) return;
            busy = false;
            if (!task.isSuccessful() || !Boolean.TRUE.equals(task.getResult())) {
                new AlertDialog.Builder(this).setMessage(R.string.waitlist_approval_changed)
                        .setPositiveButton(android.R.string.ok, null).show();
            }
            render();
        });
    }
}
