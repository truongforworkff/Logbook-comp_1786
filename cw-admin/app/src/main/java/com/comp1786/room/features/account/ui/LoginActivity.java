package com.comp1786.room.features.account.ui;

import android.content.Intent;
import android.os.Bundle;

import androidx.appcompat.app.AppCompatActivity;

import com.comp1786.room.R;
import com.comp1786.room.databinding.AccountLoginScreenBinding;
import com.comp1786.room.features.account.logic.AdminAccess;
import com.comp1786.room.features.cloud.logic.CloudSync;
import com.comp1786.room.features.events.ui.list.MainActivity;
import com.google.firebase.auth.FirebaseAuth;
import com.google.firebase.firestore.FirebaseFirestore;
import com.google.firebase.firestore.Source;

public final class LoginActivity extends AppCompatActivity {
    private AccountLoginScreenBinding binding;

    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        binding = AccountLoginScreenBinding.inflate(getLayoutInflater());
        setContentView(binding.getRoot());
        binding.signIn.setOnClickListener(v -> signIn());
        if (FirebaseAuth.getInstance().getCurrentUser() != null) verifyRole();
    }

    private void signIn() {
        String email = binding.email.getText().toString().trim();
        String password = binding.password.getText().toString();
        if (!android.util.Patterns.EMAIL_ADDRESS.matcher(email).matches() || password.isEmpty()) {
            fail();
            return;
        }
        binding.signIn.setEnabled(false);
        FirebaseAuth.getInstance()
                .signInWithEmailAndPassword(email, password)
                .addOnCompleteListener(
                        task -> {
                            if (!task.isSuccessful()) {
                                fail();
                                return;
                            }
                            verifyRole();
                        });
    }

    private void verifyRole() {
        binding.signIn.setEnabled(false);
        var user = FirebaseAuth.getInstance().getCurrentUser();
        if (user == null) {
            fail();
            return;
        }
        FirebaseFirestore.getInstance()
                .document("users/" + user.getUid())
                .get(Source.SERVER)
                .addOnCompleteListener(
                        task -> {
                            if (isFinishing() || isDestroyed()) return;
                            if (!task.isSuccessful()
                                    || !"admin".equals(task.getResult().getString("role"))) {
                                AdminAccess.signOut();
                                fail();
                                return;
                            }
                            AdminAccess.accept(user.getUid());
                            com.comp1786.room.features.notifications.data.AdminNotifications
                                    .resume();
                            CloudSync.start(getApplicationContext());
                            startActivity(new Intent(this, MainActivity.class));
                            finish();
                        });
    }

    private void fail() {
        binding.error.setText(R.string.account_login_error);
        binding.signIn.setEnabled(true);
    }
}
