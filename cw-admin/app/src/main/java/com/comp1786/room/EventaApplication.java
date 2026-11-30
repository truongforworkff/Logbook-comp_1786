package com.comp1786.room;

import android.app.Application;
import android.app.LocaleManager;
import android.os.Build;
import android.os.LocaleList;
import androidx.appcompat.app.AppCompatDelegate;
import androidx.core.os.LocaleListCompat;


public final class EventaApplication extends Application {
    @Override public void onCreate() {
        super.onCreate();
        if (Build.VERSION.SDK_INT >= 33) {
            LocaleManager locales = getSystemService(LocaleManager.class);
            LocaleList english = LocaleList.forLanguageTags("en-GB");
            if (!english.equals(locales.getApplicationLocales())) locales.setApplicationLocales(english);
        } else {
            AppCompatDelegate.setApplicationLocales(LocaleListCompat.forLanguageTags("en-GB"));
        }
        registerActivityLifecycleCallbacks(new ActivityLifecycleCallbacks() {
            @Override public void onActivityResumed(android.app.Activity activity) {
                if (!(activity instanceof com.comp1786.room.features.account.ui.LoginActivity)) com.comp1786.room.features.account.logic.AdminAccess.require(activity);
            }
            @Override public void onActivityCreated(android.app.Activity activity, android.os.Bundle state) {}
            @Override public void onActivityStarted(android.app.Activity activity) {}
            @Override public void onActivityPaused(android.app.Activity activity) {}
            @Override public void onActivityStopped(android.app.Activity activity) {}
            @Override public void onActivitySaveInstanceState(android.app.Activity activity, android.os.Bundle state) {}
            @Override public void onActivityDestroyed(android.app.Activity activity) {}
        });
    }
}
