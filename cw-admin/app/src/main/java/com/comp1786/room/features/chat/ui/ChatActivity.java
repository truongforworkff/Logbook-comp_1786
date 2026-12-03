package com.comp1786.room.features.chat.ui;

import android.os.Bundle;
import android.text.format.DateFormat;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.ArrayAdapter;
import android.widget.FrameLayout;

import androidx.appcompat.app.AppCompatActivity;

import com.comp1786.room.R;
import com.comp1786.room.databinding.ChatMessageRowBinding;
import com.comp1786.room.databinding.ChatScreenBinding;
import com.comp1786.room.features.account.logic.AdminAccess;
import com.comp1786.room.features.chat.data.ChatRepository;
import com.comp1786.room.shared.ui.AppUi;
import com.google.firebase.auth.FirebaseAuth;
import com.google.firebase.firestore.DocumentSnapshot;
import com.google.firebase.firestore.FirebaseFirestoreException;
import com.google.firebase.firestore.ListenerRegistration;
import com.google.firebase.firestore.MetadataChanges;

import java.util.ArrayList;
import java.util.Collections;

public final class ChatActivity extends AppCompatActivity {
    private ChatScreenBinding binding;
    private ChatRepository repository;
    private ListenerRegistration listener;
    private ArrayAdapter<DocumentSnapshot> messages;
    private boolean group;
    private boolean ready;
    private boolean sending;
    private String uid;

    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        if (!AdminAccess.require(this)) return;
        String path = getIntent().getStringExtra("path");
        var user = FirebaseAuth.getInstance().getCurrentUser();
        if (user == null || path == null || !path.matches("(groups|conversations)/[^/]+")) {
            finish();
            return;
        }
        uid = user.getUid();
        group = path.startsWith("groups/");
        repository = new ChatRepository(path);
        binding = ChatScreenBinding.inflate(getLayoutInflater());
        setContentView(binding.getRoot());
        AppUi.applySafeInsets(binding.getRoot());
        binding.title.setText(getIntent().getStringExtra("title"));
        binding.subtitle.setText(group ? R.string.chat_group : R.string.chat_private);
        binding.back.setOnClickListener(v -> finish());
        binding.announcement.setVisibility(group ? View.VISIBLE : View.GONE);
        binding.send.setOnClickListener(v -> send());
        binding.retry.setOnClickListener(v -> listen());
        bindMessages();
    }

    private void bindMessages() {
        messages = new ArrayAdapter<>(this, 0) {
            @Override public View getView(int position, View recycled, ViewGroup parent) {
                var row = recycled == null
                        ? ChatMessageRowBinding.inflate(getLayoutInflater(), parent, false)
                        : ChatMessageRowBinding.bind(recycled);
                var message = getItem(position);
                bindMessage(row, message);
                return row.getRoot();
            }
        };
        binding.messages.setAdapter(messages);
    }

    private void bindMessage(ChatMessageRowBinding row, DocumentSnapshot message) {
        boolean mine = uid.equals(message.getString("senderId"));
        boolean announcement = "announcement".equals(message.getString("kind"));
        var params = (FrameLayout.LayoutParams) row.bubble.getLayoutParams();
        params.gravity = mine ? Gravity.END : Gravity.START;
        row.bubble.setLayoutParams(params);
        row.bubble.setBackgroundResource(mine || announcement ? R.drawable.soft_surface : R.drawable.event_card);
        int maxWidth = (int) (binding.messages.getWidth() * 0.75);
        if (maxWidth > 0) {
            row.sender.setMaxWidth(maxWidth);
            row.text.setMaxWidth(maxWidth);
        }
        row.sender.setText(announcement ? R.string.chat_announcement
                : mine ? R.string.chat_mine : group ? R.string.chat_member : R.string.chat_attendee);
        row.text.setText(message.getString("text"));
        var time = message.getDate("sentAt");
        if (message.getMetadata().hasPendingWrites()) row.time.setText(R.string.chat_sending);
        else if (time != null) row.time.setText(getString(R.string.chat_timestamp,
                DateFormat.getDateFormat(this).format(time), DateFormat.getTimeFormat(this).format(time)));
        row.time.setVisibility(time != null || message.getMetadata().hasPendingWrites() ? View.VISIBLE : View.GONE);
    }

    @Override
    protected void onStart() {
        super.onStart();
        if (repository != null) listen();
    }

    private void listen() {
        if (listener != null) listener.remove();
        showState(R.string.communication_loading, false);
        setReady(false);
        listener = repository.recent().addSnapshotListener(MetadataChanges.INCLUDE, (snapshot, error) -> {
            if (error != null || snapshot == null) {
                messages.clear();
                showState(error != null && error.getCode() == FirebaseFirestoreException.Code.PERMISSION_DENIED
                        ? R.string.communication_permission : R.string.communication_load_error, true);
                setReady(false);
                return;
            }
            var rows = new ArrayList<>(snapshot.getDocuments());
            Collections.reverse(rows);
            messages.setNotifyOnChange(false);
            messages.clear();
            messages.addAll(rows);
            messages.notifyDataSetChanged();
            if (rows.isEmpty()) showState(snapshot.getMetadata().isFromCache()
                    ? R.string.communication_cached : R.string.chat_empty, false);
            else binding.messageState.setVisibility(View.GONE);
            setReady(!snapshot.getMetadata().isFromCache());
        });
    }

    private void showState(int text, boolean retry) {
        binding.messageState.setVisibility(View.VISIBLE);
        binding.status.setText(text);
        binding.retry.setVisibility(retry ? View.VISIBLE : View.GONE);
    }

    private void setReady(boolean value) {
        ready = value;
        binding.send.setEnabled(ready && !sending);
        binding.message.setEnabled(ready && !sending);
        binding.announcement.setEnabled(ready && !sending);
    }

    private void send() {
        String text = binding.message.getText().toString().trim();
        if (text.isEmpty() || sending || !ready) return;
        sending = true;
        setReady(ready);
        binding.error.setVisibility(View.GONE);
        repository.send(text, group && binding.announcement.isChecked())
                .addOnCompleteListener(task -> {
                    if (isFinishing() || isDestroyed()) return;
                    sending = false;
                    setReady(ready);
                    if (task.isSuccessful()) {
                        binding.message.setText("");
                        binding.announcement.setChecked(false);
                    } else {
                        binding.error.setText(R.string.chat_send_failed);
                        binding.error.setVisibility(View.VISIBLE);
                    }
                });
    }

    @Override
    protected void onStop() {
        if (listener != null) listener.remove();
        listener = null;
        super.onStop();
    }
}
