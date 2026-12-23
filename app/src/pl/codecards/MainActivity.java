package pl.codecards;

import android.app.Activity;
import android.content.Intent;
import android.net.Uri;
import android.os.Bundle;
import android.util.Log;
import android.view.WindowInsets;
import android.webkit.JavascriptInterface;
import android.webkit.WebResourceRequest;
import android.webkit.WebResourceResponse;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import android.widget.FrameLayout;
import java.io.ByteArrayInputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.nio.charset.StandardCharsets;
import java.util.HashMap;
import org.json.JSONObject;

/** One WebView on the pages inside the APK, plus the bridge named Android. The app has no internet permission. */
public class MainActivity extends Activity {
    private static final String TAG = "CodeCards";
    private static final int SAVE = 1, OPEN = 2;
    private WebView web;
    private Store store;
    private volatile String pending; // the backup's text while the "save file" screen is open

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        store = new Store(getFilesDir());
        if (b != null) pending = b.getString("pending");
        web = new WebView(this);
        web.setBackgroundColor(0);
        WebSettings s = web.getSettings();
        s.setJavaScriptEnabled(true);
        s.setAllowFileAccess(false);
        s.setAllowContentAccess(false);
        web.setWebViewClient(new Client());
        web.addJavascriptInterface(new Bridge(), "Android");
        FrameLayout root = new FrameLayout(this);
        root.addView(web, new FrameLayout.LayoutParams(FrameLayout.LayoutParams.MATCH_PARENT, FrameLayout.LayoutParams.MATCH_PARENT));
        root.setOnApplyWindowInsetsListener((v, i) -> {
            if (android.os.Build.VERSION.SDK_INT >= 30) {
                android.graphics.Insets p = i.getInsets(WindowInsets.Type.systemBars() | WindowInsets.Type.displayCutout());
                v.setPadding(p.left, p.top, p.right, p.bottom);
            } else v.setPadding(i.getSystemWindowInsetLeft(), i.getSystemWindowInsetTop(), i.getSystemWindowInsetRight(), i.getSystemWindowInsetBottom());
            return i.consumeSystemWindowInsets();
        });
        setContentView(root);
        web.loadUrl("https://" + Serve.HOST + "/index.html");
    }

    @Override protected void onSaveInstanceState(Bundle b) { super.onSaveInstanceState(b); b.putString("pending", pending); }

    @Override public void onBackPressed() {
        web.evaluateJavascript("!!(window.onBack&&window.onBack())", r -> { if (!"true".equals(r)) finish(); });
    }

    private void js(String fn, boolean ok, String text) {
        runOnUiThread(() -> web.evaluateJavascript("window." + fn + "&&window." + fn + "(" + ok + "," + JSONObject.quote(text) + ")", null));
    }

    @Override protected void onActivityResult(int code, int result, Intent data) {
        super.onActivityResult(code, result, data);
        final Uri u = data == null ? null : data.getData();
        final String text = pending;
        if (code == SAVE) pending = null;
        if (result != RESULT_OK || u == null) return; // cancelled
        new Thread(() -> {
            try {
                if (code == SAVE) {
                    if (text == null) throw new IOException("The backup was lost. Please try again.");
                    try (OutputStream o = getContentResolver().openOutputStream(u, "wt")) { o.write(text.getBytes(StandardCharsets.UTF_8)); }
                    js("onSaved", true, "Keep the file somewhere other than this phone too.");
                } else if (code == OPEN) {
                    String t;
                    try (InputStream in = getContentResolver().openInputStream(u)) { t = Store.text(in); }
                    js("onFile", true, t);
                }
            } catch (Exception e) {
                Log.w(TAG, "file failed", e);
                js(code == SAVE ? "onSaved" : "onFile", false, String.valueOf(e.getMessage()));
            }
        }).start();
    }

    private void open(Intent i, int code, String fn) {
        runOnUiThread(() -> { try { startActivityForResult(i, code); } catch (Exception e) { js(fn, false, "This phone has no app for files."); } });
    }

    private class Bridge {
        @JavascriptInterface public String loadProgress() {
            try { return store.load(); } catch (IOException e) { Log.w(TAG, "load failed", e); return "unreadable"; }
        }
        @JavascriptInterface public boolean saveProgress(String s) {
            try { store.save(s); return true; } catch (IOException e) { Log.w(TAG, "save failed", e); return false; }
        }
        @JavascriptInterface public void keepUnreadable() {
            try { store.keepUnreadable(); } catch (IOException e) { Log.w(TAG, "keep failed", e); }
        }
        @JavascriptInterface public void saveFile(String name, String text) {
            pending = text;
            open(new Intent(Intent.ACTION_CREATE_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType("application/json").putExtra(Intent.EXTRA_TITLE, name), SAVE, "onSaved");
        }
        @JavascriptInterface public void openFile() {
            open(new Intent(Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType("*/*"), OPEN, "onFile");
        }
        @JavascriptInterface public void share(String text) {
            Intent i = new Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, text);
            runOnUiThread(() -> startActivity(Intent.createChooser(i, "Share")));
        }
    }

    private class Client extends WebViewClient {
        @Override public WebResourceResponse shouldInterceptRequest(WebView v, WebResourceRequest r) {
            String p = Serve.HOST.equals(r.getUrl().getHost()) ? Serve.path(r.getUrl().getPath()) : null;
            if (p != null) try { return new WebResourceResponse(Serve.mime(p), "UTF-8", getAssets().open(p)); } catch (IOException e) { Log.w(TAG, "no asset " + p); }
            return new WebResourceResponse("text/plain", "UTF-8", 404, "Not found", new HashMap<>(), new ByteArrayInputStream(new byte[0]));
        }
        @Override public boolean shouldOverrideUrlLoading(WebView v, WebResourceRequest r) { return !Serve.HOST.equals(r.getUrl().getHost()); }
    }
}
