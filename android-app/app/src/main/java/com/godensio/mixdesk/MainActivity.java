package com.godensio.mixdesk;

import android.app.Activity;
import android.os.Build;
import android.os.Bundle;
import android.view.KeyEvent;
import android.view.View;
import android.view.ViewGroup;
import android.widget.FrameLayout;
import android.widget.ImageView;
import android.webkit.WebChromeClient;
import android.webkit.WebResourceError;
import android.webkit.WebResourceRequest;
import android.webkit.WebResourceResponse;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import android.webkit.PermissionRequest;

import androidx.webkit.WebViewAssetLoader;

public class MainActivity extends Activity {
    private WebView web;
    private ImageView splash;
    private boolean splashGone = false;
    private boolean usedFallback = false;

    // Online-first: always loads the latest published desk (auto-update).
    private static final String HOME_ONLINE =
            "https://s3v3n-jg.github.io/Godensio-Desk-Releases/mixdesk/index.html";
    // Offline fallback: the full desk bundled inside the APK, served over a real https origin.
    private static final String HOME_OFFLINE =
            "https://appassets.androidplatform.net/assets/mixdesk/index.html";

    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        if (Build.VERSION.SDK_INT >= 28) {
            getWindow().getAttributes().layoutInDisplayCutoutMode =
                android.view.WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES;
        }

        final WebViewAssetLoader loader = new WebViewAssetLoader.Builder()
                .addPathHandler("/assets/", new WebViewAssetLoader.AssetsPathHandler(this))
                .build();

        web = new WebView(this);
        WebSettings s = web.getSettings();
        s.setJavaScriptEnabled(true);
        s.setDomStorageEnabled(true);
        s.setDatabaseEnabled(true);
        s.setMediaPlaybackRequiresUserGesture(false);
        // Tag the user agent so the desk knows it runs inside the app
        // (full two-deck layout; Google sign-in hidden since WebViews block it).
        // The /<versionCode> suffix lets the desk flag when a newer APK is available.
        int vc = 0;
        try { vc = getPackageManager().getPackageInfo(getPackageName(), 0).versionCode; } catch (Exception e) {}
        s.setUserAgentString(s.getUserAgentString() + " GodensioMixDeskApp/" + vc);
        s.setLoadWithOverviewMode(true);
        s.setUseWideViewPort(true);
        s.setSupportMultipleWindows(false);
        s.setCacheMode(WebSettings.LOAD_DEFAULT); // validate with network when online -> always latest
        WebView.setWebContentsDebuggingEnabled(true);

        web.setWebChromeClient(new WebChromeClient() {
            @Override public void onPermissionRequest(final PermissionRequest request) {
                request.grant(request.getResources());
            }
        });
        web.setWebViewClient(new WebViewClient() {
            @Override
            public WebResourceResponse shouldInterceptRequest(WebView v, WebResourceRequest req) {
                // Only the bundled (appassets) origin is served locally; online requests pass through.
                if (req.getUrl().getHost() != null
                        && req.getUrl().getHost().equals("appassets.androidplatform.net")) {
                    return loader.shouldInterceptRequest(req.getUrl());
                }
                return null;
            }
            @Override
            public void onReceivedError(WebView v, WebResourceRequest req, WebResourceError err) {
                // No connection (or Pages unreachable): fall back to the bundled full version.
                if (req.isForMainFrame() && !usedFallback) {
                    usedFallback = true;
                    v.loadUrl(HOME_OFFLINE);
                }
            }
            @Override public void onPageFinished(WebView v, String url) { hideSplash(); }
        });

        FrameLayout root = new FrameLayout(this);
        root.addView(web, new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));

        splash = new ImageView(this);
        splash.setBackgroundColor(0xFF110F1C);
        splash.setImageResource(R.drawable.splash_logo);
        splash.setScaleType(ImageView.ScaleType.CENTER_INSIDE);
        int pad = (int) (getResources().getDisplayMetrics().density * 56);
        splash.setPadding(pad, pad, pad, pad);
        root.addView(splash, new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));

        setContentView(root);
        splash.postDelayed(new Runnable() { public void run() { hideSplash(); } }, 8000);

        if (state != null) web.restoreState(state);
        else web.loadUrl(HOME_ONLINE);
    }

    private void hideSplash() {
        if (splashGone || splash == null) return;
        splashGone = true;
        splash.animate().alpha(0f).setDuration(450).withEndAction(new Runnable() {
            public void run() { if (splash != null) splash.setVisibility(View.GONE); }
        });
    }

    @Override public boolean onKeyDown(int code, KeyEvent e) {
        if (code == KeyEvent.KEYCODE_BACK && web.canGoBack()) { web.goBack(); return true; }
        return super.onKeyDown(code, e);
    }
    @Override protected void onSaveInstanceState(Bundle out) { super.onSaveInstanceState(out); web.saveState(out); }
    @Override protected void onResume() { super.onResume(); web.onResume(); }
    @Override protected void onPause() { web.onPause(); super.onPause(); }
}
