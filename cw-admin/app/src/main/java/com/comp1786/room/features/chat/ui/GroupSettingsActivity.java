package com.comp1786.room.features.chat.ui;

import android.content.Intent;
import android.graphics.Bitmap;
import android.graphics.Color;
import android.net.Uri;
import android.os.Bundle;
import android.view.View;

import androidx.appcompat.app.AlertDialog;
import androidx.appcompat.app.AppCompatActivity;

import com.comp1786.room.R;
import com.comp1786.room.databinding.GroupSettingsScreenBinding;
import com.comp1786.room.features.account.logic.AdminAccess;
import com.comp1786.room.features.chat.data.CommunicationRepository;
import com.comp1786.room.shared.ui.AppUi;
import com.google.android.gms.tasks.Tasks;
import com.google.firebase.firestore.FirebaseFirestoreException;
import com.google.firebase.firestore.Source;
import com.google.zxing.BarcodeFormat;
import com.google.zxing.MultiFormatWriter;
import com.google.zxing.WriterException;

import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.List;

public final class GroupSettingsActivity extends AppCompatActivity {
    private GroupSettingsScreenBinding binding;
    private final CommunicationRepository repository = new CommunicationRepository();
    private final LinkedHashSet<String> managers = new LinkedHashSet<>();
    private String eventId;
    private String eventName;
    private String speakerUid;
    private String link = "";
    private boolean loaded;
    private boolean busy;
    private boolean savedEnabled;

    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        if (!AdminAccess.require(this)) return;
        eventId = getIntent().getStringExtra("eventId");
        eventName = getIntent().getStringExtra("name");
        if (eventId == null || eventId.isEmpty() || eventId.contains("/")
                || eventName == null || eventName.isBlank() || eventName.length() > 120) {
            finish();
            return;
        }
        binding = GroupSettingsScreenBinding.inflate(getLayoutInflater());
        setContentView(binding.getRoot());
        AppUi.applySafeInsets(binding.getRoot());
        binding.title.setText(eventName);
        binding.back.setOnClickListener(v -> finish());
        binding.save.setOnClickListener(v -> save());
        binding.retry.setOnClickListener(v -> load());
        binding.chooseManagers.setOnClickListener(v -> chooseManagers());
        binding.chooseSpeaker.setOnClickListener(v -> chooseSpeaker());
        binding.enabled.setOnCheckedChangeListener((button, checked) -> updateControls());
        binding.createLink.setOnClickListener(v -> confirmInvitation());
        binding.share.setOnClickListener(v -> shareInvitation());
        binding.chat.setOnClickListener(v -> startActivity(new Intent(this, ChatActivity.class)
                .putExtra("path", "groups/" + eventId).putExtra("title", eventName)));
        load();
    }

    private void load() {
        loaded = false;
        busy = true;
        updateControls();
        showStatus(R.string.group_loading, false);
        var group = repository.group(eventId).get(Source.SERVER);
        var invites = repository.invitations(eventId).limit(1).get(Source.SERVER);
        var host = repository.groupHost(eventId).get(Source.SERVER);
        Tasks.whenAll(group, invites, host).addOnCompleteListener(result -> {
            if (!isActive()) return;
            busy = false;
            if (!result.isSuccessful()) {
                showFailure(result.getException(), true);
                updateControls();
                return;
            }
            var row = group.getResult();
            savedEnabled = Boolean.TRUE.equals(row.getBoolean("enabled"));
            binding.enabled.setChecked(savedEnabled);
            binding.joinFromEvent.setChecked(!row.exists() || Boolean.TRUE.equals(row.getBoolean("joinFromEvent")));
            showSpeaker(host.getResult().getString("speakerUid"));
            managers.clear();
            if (row.get("managers") instanceof List<?> ids) {
                for (Object id : ids) if (id instanceof String value) managers.add(value);
            }
            updateManagerSummary();
            loaded = true;
            showStatus(0, false);
            if (!invites.getResult().isEmpty()) setInvitation(invites.getResult().getDocuments().get(0).getId());
            updateControls();
        });
    }

    private void showSpeaker(String uid) {
        speakerUid = uid;
        binding.speakerSummary.setText(uid == null
                ? R.string.group_no_speaker : R.string.group_speaker_assigned);
        if (uid == null) return;
        repository.user(uid).get().addOnSuccessListener(this, user -> {
            if (!uid.equals(speakerUid)) return;
            String name = user.getString("name");
            if (name == null) name = user.getString("displayName");
            if (name != null) binding.speakerSummary.setText(getString(R.string.group_speaker_name, name));
        });
    }

    private void chooseSpeaker() {
        busy = true;
        updateControls();
        repository.speakers().get(Source.SERVER).addOnCompleteListener(task -> {
            if (!isActive()) return;
            busy = false;
            updateControls();
            if (!task.isSuccessful()) {
                showFailure(task.getException(), false);
                return;
            }
            var accounts = task.getResult().getDocuments();
            var labels = new ArrayList<String>();
            labels.add(getString(R.string.group_no_speaker));
            int selected = 0;
            for (var account : accounts) {
                String name = account.getString("name");
                if (name == null) name = account.getString("displayName");
                labels.add(name == null ? account.getId() : name);
                if (account.getId().equals(speakerUid)) selected = labels.size() - 1;
            }
            new AlertDialog.Builder(this).setTitle(R.string.group_choose_speaker)
                    .setSingleChoiceItems(labels.toArray(new String[0]), selected, (dialog, which) -> {
                        dialog.dismiss();
                        assignSpeaker(which == 0 ? null : accounts.get(which - 1).getId());
                    })
                    .setNegativeButton(android.R.string.cancel, null).show();
        });
    }

    private void assignSpeaker(String uid) {
        busy = true;
        updateControls();
        repository.assignSpeaker(eventId, uid).addOnCompleteListener(task -> {
            if (!isActive()) return;
            busy = false;
            if (task.isSuccessful()) {
                showSpeaker(uid);
                showStatus(R.string.group_saved, false);
            } else showFailure(task.getException(), false);
            updateControls();
        });
    }

    private void chooseManagers() {
        busy = true;
        updateControls();
        showStatus(R.string.communication_loading, false);
        repository.managers().get(Source.SERVER).addOnCompleteListener(task -> {
            if (!isActive()) return;
            busy = false;
            updateControls();
            if (!task.isSuccessful()) {
                showFailure(task.getException(), false);
                return;
            }
            showStatus(0, false);
            var accounts = task.getResult().getDocuments();
            // Include previously assigned accounts so they can still be removed after a role change.
            var ids = new ArrayList<>(managers);
            var names = new ArrayList<>(managers);
            for (var account : accounts) {
                String name = account.getString("name");
                int previous = ids.indexOf(account.getId());
                if (previous >= 0) {
                    if (name != null) names.set(previous, name);
                } else {
                    ids.add(account.getId());
                    names.add(name == null ? account.getId() : name);
                }
            }
            if (ids.isEmpty()) {
                showStatus(R.string.group_no_manager_accounts, false);
                return;
            }
            boolean[] selected = new boolean[ids.size()];
            for (int i = 0; i < ids.size(); i++) selected[i] = managers.contains(ids.get(i));
            new AlertDialog.Builder(this).setTitle(R.string.group_choose_managers)
                    .setMultiChoiceItems(names.toArray(new String[0]), selected,
                            (dialog, index, checked) -> selected[index] = checked)
                    .setNegativeButton(android.R.string.cancel, null)
                    .setPositiveButton(R.string.group_confirm, (dialog, which) -> applyManagers(ids, selected))
                    .show();
        });
    }

    private void applyManagers(List<String> ids, boolean[] selected) {
        var chosen = new ArrayList<String>();
        for (int i = 0; i < ids.size(); i++) if (selected[i]) chosen.add(ids.get(i));
        if (chosen.size() > 20) {
            showStatus(R.string.group_manager_limit, false);
            return;
        }
        managers.clear();
        managers.addAll(chosen);
        updateManagerSummary();
    }

    private void updateManagerSummary() {
        binding.managerSummary.setText(managers.isEmpty() ? getString(R.string.group_no_managers)
                : getString(R.string.group_manager_count, managers.size()));
    }

    private void save() {
        boolean enabled = binding.enabled.isChecked();
        busy = true;
        updateControls();
        showStatus(R.string.communication_loading, false);
        repository.saveGroup(eventId, eventName, enabled, binding.joinFromEvent.isChecked(), new ArrayList<>(managers)).addOnCompleteListener(task -> {
            if (!isActive()) return;
            busy = false;
            if (task.isSuccessful()) {
                savedEnabled = enabled;
                showStatus(R.string.group_saved, false);
            } else showFailure(task.getException(), false);
            updateControls();
        });
    }

    private void confirmInvitation() {
        if (link.isEmpty()) rotateInvitation();
        else new AlertDialog.Builder(this).setTitle(R.string.group_invitation_replace)
                .setMessage(R.string.group_replace_prompt)
                .setNegativeButton(android.R.string.cancel, null)
                .setPositiveButton(R.string.group_invitation_replace, (dialog, which) -> rotateInvitation())
                .show();
    }

    private void rotateInvitation() {
        busy = true;
        updateControls();
        showStatus(R.string.communication_loading, false);
        repository.rotateInvitation(eventId).addOnCompleteListener(task -> {
            if (!isActive()) return;
            busy = false;
            if (task.isSuccessful()) {
                showStatus(0, false);
                setInvitation(task.getResult());
            } else showFailure(task.getException(), false);
            updateControls();
        });
    }

    private void setInvitation(String token) {
        link = new Uri.Builder().scheme("eventa").authority("event").appendPath(eventId)
                .appendQueryParameter("invite", token).build().toString();
        binding.link.setText(link);
        try {
            int size = 360;
            var matrix = new MultiFormatWriter().encode(link, BarcodeFormat.QR_CODE, size, size);
            int[] pixels = new int[size * size];
            for (int y = 0; y < size; y++) {
                for (int x = 0; x < size; x++) {
                    pixels[y * size + x] = matrix.get(x, y) ? Color.BLACK : Color.WHITE;
                }
            }
            binding.qr.setImageBitmap(Bitmap.createBitmap(pixels, size, size, Bitmap.Config.ARGB_8888));
            binding.qr.setVisibility(View.VISIBLE);
        } catch (WriterException error) {
            binding.qr.setVisibility(View.GONE);
        }
    }

    private void shareInvitation() {
        startActivity(Intent.createChooser(new Intent(Intent.ACTION_SEND)
                .setType("text/plain").putExtra(Intent.EXTRA_TEXT, link), getString(R.string.group_share)));
    }

    private void updateControls() {
        boolean editable = loaded && !busy;
        boolean active = loaded && savedEnabled && binding.enabled.isChecked();
        binding.enabled.setEnabled(editable);
        binding.chooseManagers.setEnabled(editable);
        binding.chooseSpeaker.setEnabled(editable);
        binding.joinFromEvent.setEnabled(editable);
        binding.save.setEnabled(editable);
        binding.createLink.setEnabled(editable && active);
        binding.chat.setEnabled(editable && active);
        binding.share.setEnabled(editable && active);
        binding.invitation.setVisibility(active && !link.isEmpty() ? View.VISIBLE : View.GONE);
        binding.createLink.setText(link.isEmpty() ? R.string.group_invitation_create : R.string.group_invitation_replace);
        binding.invitationHint.setText(active ? R.string.group_invitation_help : R.string.group_invitation_empty);
    }

    private void showStatus(int message, boolean retry) {
        binding.error.setVisibility(message == 0 ? View.GONE : View.VISIBLE);
        if (message != 0) binding.error.setText(message);
        binding.retry.setVisibility(retry ? View.VISIBLE : View.GONE);
    }

    private void showFailure(Exception error, boolean retry) {
        showStatus(error instanceof FirebaseFirestoreException firebase
                && firebase.getCode() == FirebaseFirestoreException.Code.PERMISSION_DENIED
                ? R.string.communication_permission : R.string.communication_failed, retry);
    }

    private boolean isActive() {
        return !isFinishing() && !isDestroyed();
    }
}
