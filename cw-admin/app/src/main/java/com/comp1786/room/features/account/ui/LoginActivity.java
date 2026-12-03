package com.comp1786.room.features.account.ui;

import android.content.Intent;
import android.os.Bundle;
import android.view.View;
import android.view.inputmethod.EditorInfo;

import androidx.appcompat.app.AppCompatActivity;
import androidx.core.view.ViewCompat;
import androidx.core.view.WindowInsetsCompat;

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
        ViewCompat.setOnApplyWindowInsetsListener(binding.getRoot(), (view, insets) -> {
            var bars = insets.getInsets(WindowInsetsCompat.Type.systemBars()
                    | WindowInsetsCompat.Type.ime());
            view.setPadding(bars.left, bars.top, bars.right, bars.bottom);
            return insets;
        });
        binding.signIn.setOnClickListener(v -> signIn());
        binding.password.setOnEditorActionListener((view, action, event) -> {
            if (action != EditorInfo.IME_ACTION_DONE) return false;
            signIn();
            return true;
        });
        if (FirebaseAuth.getInstance().getCurrentUser() != null) verifyRole();
    }

    private void signIn() {
        if (!binding.signIn.isEnabled()) return;
        String email = binding.email.getText().toString().trim();
        String password = binding.password.getText().toString();
        clearErrors();
        if (!android.util.Patterns.EMAIL_ADDRESS.matcher(email).matches()) {
            binding.email.setError(getString(R.string.account_invalid_email));
            binding.email.requestFocus();
            return;
        }
        if (password.isEmpty()) {
            binding.password.setError(getString(R.string.account_password_required));
            binding.password.requestFocus();
            return;
        }
        setLoading(true);
        FirebaseAuth.getInstance()
                .signInWithEmailAndPassword(email, password)
                .addOnCompleteListener(
                        task -> {
                            if (isFinishing() || isDestroyed()) return;
                            if (!task.isSuccessful()) {
                                fail();
                                return;
                            }
                            verifyRole();
                        });
    }

    private void verifyRole() {
        setLoading(true);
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

    private void setLoading(boolean loading) {
        binding.signIn.setEnabled(!loading);
        binding.signIn.setText(loading ? R.string.account_signing_in : R.string.admin_sign_in);
        binding.progress.setVisibility(loading ? View.VISIBLE : View.GONE);
    }

    private void clearErrors() {
        binding.email.setError(null);
        binding.password.setError(null);
        binding.error.setVisibility(View.GONE);
    }

    private void fail() {
        setLoading(false);
        binding.error.setText(R.string.account_login_error);
        binding.error.setVisibility(View.VISIBLE);
    }
}
