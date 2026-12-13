package com.maccam912.wherewintergoes;

import android.app.Activity;
import android.os.Build;
import android.os.Bundle;
import android.view.WindowInsets;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.widget.FrameLayout;
import android.window.OnBackInvokedDispatcher;
import java.io.BufferedReader;
import java.io.IOException;
import java.io.InputStreamReader;
import java.nio.charset.StandardCharsets;

public final class WinterActivity extends Activity {
    private WebView game;

    @Override protected void onCreate(Bundle state) {
        super.onCreate(state);
        FrameLayout frame = new FrameLayout(this);
        if (Build.VERSION.SDK_INT >= 30) {
            getWindow().setDecorFitsSystemWindows(false);
            frame.setOnApplyWindowInsetsListener((view, insets) -> {
                android.graphics.Insets safe = insets.getInsets(
                        WindowInsets.Type.systemBars() | WindowInsets.Type.displayCutout());
                view.setPadding(safe.left, safe.top, safe.right, safe.bottom);
                return WindowInsets.CONSUMED;
            });
        }
        game = new WebView(this);
        game.setBackgroundColor(0xff0b1d26);
        frame.addView(game);
        setContentView(frame);

        WebSettings settings = game.getSettings();
        settings.setAllowFileAccess(false);
        settings.setAllowContentAccess(false);
        settings.setBlockNetworkLoads(true);
        settings.setDomStorageEnabled(true);
        settings.setJavaScriptEnabled(true);

        // A stable origin keeps localStorage across app updates. All content is in the APK.
        game.loadDataWithBaseURL("https://appassets.androidplatform.net/", readStudy(),
                "text/html", "UTF-8", null);
        if (Build.VERSION.SDK_INT >= 33) {
            getOnBackInvokedDispatcher().registerOnBackInvokedCallback(
                    OnBackInvokedDispatcher.PRIORITY_DEFAULT, this::back);
        }
    }

    private String readStudy() {
        try (BufferedReader reader = new BufferedReader(new InputStreamReader(
                getAssets().open("the-last-ferry.html"), StandardCharsets.UTF_8))) {
            StringBuilder html = new StringBuilder();
            String line;
            while ((line = reader.readLine()) != null) html.append(line).append('\n');
            return html.toString();
        } catch (IOException error) {
            throw new IllegalStateException("Missing bundled game", error);
        }
    }

    private void back() {
        // Never undo a committed move on the way out.
        game.evaluateJavascript("(() => {"
                + "const open = document.querySelector('dialog[open]');"
                + "if (open) { open.close(); return true; }"
                + "if (document.querySelector('#field:not([hidden]) button:not([hidden])[aria-pressed=true]')) {"
                + "  document.getElementById('undo').click(); return true;"
                + "} return false; })()", handled -> {
            if (!"true".equals(handled) && !isDestroyed()) moveTaskToBack(true);
        });
    }

    @Override public void onBackPressed() {
        back();
    }

    @Override protected void onPause() {
        game.onPause();
        super.onPause();
    }

    @Override protected void onResume() {
        super.onResume();
        game.onResume();
    }

    @Override protected void onDestroy() {
        ((FrameLayout) game.getParent()).removeView(game);
        game.destroy();
        super.onDestroy();
    }
}
