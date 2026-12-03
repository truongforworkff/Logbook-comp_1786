package com.comp1786.room.features.chat.ui;

import android.Manifest;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.os.Build;
import android.os.Bundle;
import android.provider.Settings;
import android.text.Editable;
import android.text.TextWatcher;
import android.view.View;
import android.view.ViewGroup;
import android.widget.ArrayAdapter;

import androidx.activity.OnBackPressedCallback;
import androidx.activity.result.contract.ActivityResultContracts;
import androidx.appcompat.app.AlertDialog;
import androidx.appcompat.app.AppCompatActivity;
import androidx.core.content.ContextCompat;
import androidx.core.app.NotificationManagerCompat;

import com.comp1786.room.R;
import com.comp1786.room.databinding.CommunicationHubScreenBinding;
import com.comp1786.room.databinding.CommunicationRowBinding;
import com.comp1786.room.features.account.logic.AdminAccess;
import com.comp1786.room.features.chat.data.CommunicationRepository;
import com.comp1786.room.features.notifications.data.AdminNotifications;
import com.comp1786.room.shared.ui.AppUi;
import com.google.firebase.auth.FirebaseAuth;
import com.google.firebase.firestore.DocumentSnapshot;
import com.google.firebase.firestore.FirebaseFirestoreException;
import com.google.firebase.firestore.ListenerRegistration;
import com.google.firebase.firestore.MetadataChanges;

import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Locale;

public final class CommunicationHubActivity extends AppCompatActivity {
    private enum Section {
        HOME(R.string.communication_title, 0, 0, null),
        INBOX(R.string.private_inbox, R.string.inbox_description, R.string.inbox_empty, "conversations"),
        GROUPS(R.string.event_groups, R.string.group_directory_help, R.string.groups_empty, "groups"),
        ROLES(R.string.account_roles, R.string.roles_description, R.string.roles_empty, "users"),
        SETTINGS(R.string.communication_settings, 0, 0, null);

        final int title;
        final int description;
        final int empty;
        final String collection;

        Section(int title, int description, int empty, String collection) {
            this.title = title;
            this.description = description;
            this.empty = empty;
            this.collection = collection;
        }
    }

    private CommunicationHubScreenBinding binding;
    private ListenerRegistration listener;
    private List<DocumentSnapshot> records = List.of();
    private ArrayAdapter<DocumentSnapshot> adapter;
    private final CommunicationRepository repository = new CommunicationRepository();
    private Section section = Section.HOME;
    private final Map<String, String> participantNames = new HashMap<>();
    private boolean loaded;
    private boolean cached;

    private final androidx.activity.result.ActivityResultLauncher<String> permission =
            registerForActivityResult(new ActivityResultContracts.RequestPermission(), granted -> {
                if (granted) registerNotifications();
                else renderNotifications();
            });

    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        if (!AdminAccess.require(this)) return;
        binding = CommunicationHubScreenBinding.inflate(getLayoutInflater());
        setContentView(binding.getRoot());
        AppUi.applySafeInsets(binding.getRoot());
        bindNavigation();
        bindDirectory();
        binding.notifications.setOnClickListener(v -> notificationAction());
        binding.signOut.setOnClickListener(v -> confirmSignOut());
        if (state != null) section = Section.valueOf(state.getString("section", Section.HOME.name()));
        renderSection();
    }

    private void bindNavigation() {
        var back = new OnBackPressedCallback(true) {
            @Override public void handleOnBackPressed() {
                if (section == Section.HOME) finish();
                else openSection(Section.HOME);
            }
        };
        getOnBackPressedDispatcher().addCallback(this, back);
        binding.back.setOnClickListener(v -> back.handleOnBackPressed());
        binding.inbox.setOnClickListener(v -> openSection(Section.INBOX));
        binding.groups.setOnClickListener(v -> openSection(Section.GROUPS));
        binding.accounts.setOnClickListener(v -> openSection(Section.ROLES));
        binding.settings.setOnClickListener(v -> openSection(Section.SETTINGS));
        var user = FirebaseAuth.getInstance().getCurrentUser();
        binding.signedInAs.setText(user == null ? "" : user.getEmail());
    }

    private void bindDirectory() {
        adapter = new ArrayAdapter<>(this, 0) {
            @Override public View getView(int position, View recycled, ViewGroup parent) {
                var row = recycled == null
                        ? CommunicationRowBinding.inflate(getLayoutInflater(), parent, false)
                        : CommunicationRowBinding.bind(recycled);
                var record = getItem(position);
                row.rowTitle.setText(recordName(record));
                row.rowDetail.setText(detail(record));
                return row.getRoot();
            }
        };
        binding.list.setAdapter(adapter);
        binding.list.setOnItemClickListener((parent, view, position, id) -> openRecord(adapter.getItem(position)));
        binding.retry.setOnClickListener(v -> loadDirectory());
        binding.search.addTextChangedListener(new TextWatcher() {
            @Override public void beforeTextChanged(CharSequence s, int start, int count, int after) {}
            @Override public void onTextChanged(CharSequence s, int start, int before, int count) {
                if (loaded) renderRecords();
            }
            @Override public void afterTextChanged(Editable s) {}
        });
    }

    private void openSection(Section target) {
        stopListening();
        loaded = false;
        section = target;
        binding.search.setText("");
        binding.getRoot().requestFocus();
        renderSection();
        if (target.collection != null) loadDirectory();
    }

    private void renderSection() {
        binding.title.setText(section.title);
        binding.dashboard.setVisibility(section == Section.HOME ? View.VISIBLE : View.GONE);
        binding.directory.setVisibility(section.collection != null ? View.VISIBLE : View.GONE);
        binding.preferences.setVisibility(section == Section.SETTINGS ? View.VISIBLE : View.GONE);
        if (section.collection != null) binding.description.setText(section.description);
        if (section == Section.SETTINGS) renderNotifications();
    }

    @Override protected void onStart() {
        super.onStart();
        if (binding != null && section.collection != null) loadDirectory();
    }

    @Override protected void onResume() {
        super.onResume();
        if (binding != null && section == Section.SETTINGS && binding.notifications.isEnabled()) {
            renderNotifications();
        }
    }

    private void loadDirectory() {
        stopListening();
        loaded = false;
        records = List.of();
        adapter.clear();
        binding.retry.setVisibility(View.GONE);
        binding.search.setEnabled(false);
        showStatus(R.string.communication_loading);
        if (section == Section.INBOX) loadParticipantNames();
        listener = repository.inbox(section.collection).addSnapshotListener(MetadataChanges.INCLUDE,
                (snapshot, error) -> {
                    if (error != null || snapshot == null) {
                        loaded = false;
                        records = List.of();
                        adapter.clear();
                        binding.search.setEnabled(false);
                        binding.retry.setVisibility(View.VISIBLE);
                        showStatus(error != null && error.getCode() == FirebaseFirestoreException.Code.PERMISSION_DENIED
                                ? R.string.communication_permission : R.string.communication_load_error);
                        return;
                    }
                    records = snapshot.getDocuments();
                    loaded = true;
                    cached = snapshot.getMetadata().isFromCache();
                    binding.search.setEnabled(true);
                    renderRecords();
                });
    }

    private void renderRecords() {
        String query = binding.search.getText().toString().trim().toLowerCase(Locale.ROOT);
        var matching = records.stream()
                .filter(row -> (recordName(row) + " " + detail(row) + " " + row.getId())
                        .toLowerCase(Locale.ROOT).contains(query))
                .sorted((first, second) -> recordName(first).compareToIgnoreCase(recordName(second)))
                .collect(java.util.stream.Collectors.toList());
        adapter.setNotifyOnChange(false);
        adapter.clear();
        adapter.addAll(matching);
        adapter.notifyDataSetChanged();
        if (cached) showStatus(R.string.communication_cached);
        else if (matching.isEmpty()) showStatus(query.isEmpty() ? section.empty : R.string.communication_no_results);
        else binding.status.setVisibility(View.GONE);
    }

    private void showStatus(int message) {
        binding.status.setVisibility(View.VISIBLE);
        binding.status.setText(message);
    }

    private void loadParticipantNames() {
        repository.inbox("users").get().addOnSuccessListener(this, snapshot -> {
            if (section != Section.INBOX) return;
            participantNames.clear();
            for (var user : snapshot) participantNames.put(user.getId(), profileName(user));
            if (loaded) renderRecords();
        });
    }

    private String recordName(DocumentSnapshot row) {
        if (section == Section.INBOX) {
            return participantNames.getOrDefault(row.getId(),
                    getString(R.string.inbox_attendee_id, row.getId().substring(0, Math.min(8, row.getId().length()))));
        }
        return profileName(row);
    }

    private String profileName(DocumentSnapshot row) {
        String name = row.getString("name");
        if (name == null || name.isBlank()) name = row.getString("displayName");
        return name == null || name.isBlank()
                ? row.getId() : name;
    }

    private String detail(DocumentSnapshot row) {
        return switch (section) {
            case ROLES -> getString(roleLabel(row.getString("role")));
            case GROUPS -> getString(Boolean.TRUE.equals(row.getBoolean("enabled")) ? R.string.group_on : R.string.group_off);
            default -> getString(R.string.chat_private);
        };
    }

    private void openRecord(DocumentSnapshot row) {
        switch (section) {
            case GROUPS -> startActivity(new Intent(this, GroupSettingsActivity.class)
                    .putExtra("eventId", row.getId()).putExtra("name", recordName(row)));
            case ROLES -> changeRole(row);
            case INBOX -> startActivity(new Intent(this, ChatActivity.class)
                    .putExtra("path", "conversations/" + row.getId()).putExtra("title", recordName(row)));
            default -> { }
        }
    }

    private int roleLabel(String role) {
        if (role == null) return R.string.role_unknown;
        return switch (role) {
            case "admin" -> R.string.role_admin;
            case "manager" -> R.string.role_manager;
            case "speaker" -> R.string.role_speaker;
            case "participant" -> R.string.role_participant;
            default -> R.string.role_unknown;
        };
    }

    private void changeRole(DocumentSnapshot user) {
        String current = user.getString("role");
        if ("admin".equals(current)) {
            new AlertDialog.Builder(this).setTitle(recordName(user)).setMessage(R.string.role_admin)
                    .setPositiveButton(android.R.string.ok, null).show();
            return;
        }
        List<String> roles = List.of("participant", "speaker", "manager");
        int[] selected = {current == null ? -1 : roles.indexOf(current)};
        String[] labels = roles.stream().map(role -> getString(roleLabel(role))).toArray(String[]::new);
        new AlertDialog.Builder(this)
                .setTitle(recordName(user))
                .setSingleChoiceItems(labels, selected[0], (dialog, index) -> selected[0] = index)
                .setNegativeButton(android.R.string.cancel, null)
                .setPositiveButton(R.string.group_confirm, (dialog, which) -> {
                    if (selected[0] < 0 || roles.get(selected[0]).equals(current)) return;
                    repository.changeRole(user, roles.get(selected[0]))
                            .addOnCompleteListener(this, task -> android.widget.Toast.makeText(this,
                                    task.isSuccessful() ? R.string.role_updated : R.string.role_change_failed,
                                    android.widget.Toast.LENGTH_SHORT).show());
                })
                .show();
    }

    private boolean notificationsAllowed() {
        return NotificationManagerCompat.from(this).areNotificationsEnabled();
    }

    private void renderNotifications() {
        boolean allowed = notificationsAllowed();
        binding.notificationStatus.setText(!allowed ? R.string.notification_blocked
                : AdminNotifications.enabled() ? R.string.notification_on : R.string.notification_off);
        binding.notifications.setText(allowed && !AdminNotifications.enabled()
                ? R.string.enable_notifications : R.string.notification_settings);
    }

    private void notificationAction() {
        if (Build.VERSION.SDK_INT >= 33
                && ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS)
                        != PackageManager.PERMISSION_GRANTED
                && !getPreferences(MODE_PRIVATE).getBoolean("notification_requested", false)) {
            getPreferences(MODE_PRIVATE).edit().putBoolean("notification_requested", true).apply();
            permission.launch(Manifest.permission.POST_NOTIFICATIONS);
        } else if (!notificationsAllowed() || AdminNotifications.enabled()) {
            startActivity(new Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                    .putExtra(Settings.EXTRA_APP_PACKAGE, getPackageName()));
        } else {
            registerNotifications();
        }
    }

    private void registerNotifications() {
        binding.notifications.setEnabled(false);
        binding.signOut.setEnabled(false);
        binding.notificationStatus.setText(R.string.notification_registering);
        AdminNotifications.register().addOnCompleteListener(task -> {
            if (isDestroyed() || isFinishing()) return;
            binding.notifications.setEnabled(true);
            binding.signOut.setEnabled(true);
            renderNotifications();
            if (!task.isSuccessful()) binding.notificationStatus.setText(R.string.notification_failed);
        });
    }

    private void confirmSignOut() {
        new AlertDialog.Builder(this).setTitle(R.string.sign_out_title)
                .setMessage(R.string.sign_out_description)
                .setNegativeButton(android.R.string.cancel, null)
                .setPositiveButton(R.string.account_sign_out,
                        (dialog, which) -> AdminNotifications.signOut(this))
                .show();
    }

    private void stopListening() {
        if (listener != null) listener.remove();
        listener = null;
    }

    @Override protected void onStop() {
        stopListening();
        super.onStop();
    }

    @Override protected void onSaveInstanceState(Bundle out) {
        out.putString("section", section.name());
        super.onSaveInstanceState(out);
    }
}
