package com.comp1786.room.features.chat.ui;

import android.content.Intent;
import android.graphics.Bitmap;
import android.net.Uri;
import android.os.Bundle;

import androidx.appcompat.app.AppCompatActivity;

import com.comp1786.room.R;
import com.comp1786.room.databinding.GroupSettingsScreenBinding;
import com.comp1786.room.features.account.logic.AdminAccess;
import com.google.firebase.firestore.*;
import com.google.zxing.BarcodeFormat;
import com.google.zxing.MultiFormatWriter;

import java.util.*;

public final class GroupSettingsActivity extends AppCompatActivity {
    private GroupSettingsScreenBinding binding;
    private DocumentReference group;
    private final com.comp1786.room.features.chat.data.CommunicationRepository repository =
            new com.comp1786.room.features.chat.data.CommunicationRepository();
    private String eventId, eventName, link = "";

    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        if (!AdminAccess.require(this)) return;
        binding = GroupSettingsScreenBinding.inflate(getLayoutInflater());
        setContentView(binding.getRoot());
        eventId = getIntent().getStringExtra("eventId");
        eventName = getIntent().getStringExtra("name");
        if (eventId == null || eventId.isEmpty() || eventId.contains("/") || eventName == null) {
            finish();
            return;
        }
        group = repository.group(eventId);
        binding.title.setText(eventName);
        binding.back.setOnClickListener(v -> finish());
        binding.save.setOnClickListener(v -> save());
        binding.createLink.setOnClickListener(v -> rotateLink());
        binding.share.setOnClickListener(
                v -> {
                    if (!link.isEmpty())
                        startActivity(
                                Intent.createChooser(
                                        new Intent(Intent.ACTION_SEND)
                                                .setType("text/plain")
                                                .putExtra(Intent.EXTRA_TEXT, link),
                                        getString(R.string.group_share)));
                });
        binding.chat.setOnClickListener(
                v ->
                        startActivity(
                                new Intent(this, ChatActivity.class)
                                        .putExtra("path", "groups/" + eventId)
                                        .putExtra("title", eventName)));
        load();
    }

    private void load() {
        group.get()
                .addOnSuccessListener(
                        row -> {
                            binding.enabled.setChecked(
                                    Boolean.TRUE.equals(row.getBoolean("enabled")));
                            Object ids = row.get("managers");
                            if (ids instanceof List<?>)
                                binding.managers.setText(
                                        android.text.TextUtils.join(",", (List<?>) ids));
                        })
                .addOnFailureListener(e -> fail());
        repository
                .invitations(eventId)
                .limit(1)
                .get()
                .addOnSuccessListener(
                        rows -> {
                            if (!rows.isEmpty()) renderLink(rows.getDocuments().get(0).getId());
                        })
                .addOnFailureListener(e -> fail());
    }

    private void save() {
        List<String> managers = new ArrayList<>();
        for (String id : binding.managers.getText().toString().split(","))
            if (!id.trim().isEmpty() && !managers.contains(id.trim())) managers.add(id.trim());
        if (managers.size() > 20) {
            fail();
            return;
        }
        binding.save.setEnabled(false);
        repository
                .saveGroup(eventId, eventName, binding.enabled.isChecked(), managers)
                .addOnCompleteListener(
                        task -> {
                            binding.save.setEnabled(true);
                            binding.error.setText(
                                    task.isSuccessful()
                                            ? R.string.communication_saved
                                            : R.string.communication_failed);
                        });
    }

    private void rotateLink() {
        binding.createLink.setEnabled(false);
        repository
                .rotateInvitation(eventId)
                .addOnCompleteListener(
                        task -> {
                            binding.createLink.setEnabled(true);
                            if (task.isSuccessful()) renderLink(task.getResult());
                            else fail();
                        });
    }

    private void renderLink(String token) {
        link =
                new Uri.Builder()
                        .scheme("eventa")
                        .authority("event")
                        .appendPath(eventId)
                        .appendQueryParameter("invite", token)
                        .build()
                        .toString();
        binding.link.setText(link);
        try {
            var matrix = new MultiFormatWriter().encode(link, BarcodeFormat.QR_CODE, 600, 600);
            Bitmap image = Bitmap.createBitmap(600, 600, Bitmap.Config.ARGB_8888);
            for (int y = 0; y < 600; y++)
                for (int x = 0; x < 600; x++)
                    image.setPixel(
                            x,
                            y,
                            matrix.get(x, y)
                                    ? android.graphics.Color.BLACK
                                    : android.graphics.Color.WHITE);
            binding.qr.setImageBitmap(image);
        } catch (com.google.zxing.WriterException e) {
            fail();
        }
    }

    private void fail() {
        binding.error.setText(R.string.communication_failed);
    }
}
