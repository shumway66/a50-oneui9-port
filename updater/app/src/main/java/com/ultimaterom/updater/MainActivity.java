package com.ultimaterom.updater;

import android.app.*;
import android.content.*;
import android.content.res.ColorStateList;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.graphics.drawable.StateListDrawable;
import android.net.Uri;
import android.os.*;
import android.view.*;
import android.widget.*;
import android.database.Cursor;
import java.io.File;

public class MainActivity extends Activity {
    // ---- look (matches the Revenue Rocket Pro app: navy, rounded cards, cyan pills, mono numbers) ----
    static final int BG = 0xFF0B1220, CARD = 0xFF1E293B, LINE = 0xFF334155, TEXT = 0xFFF1F5F9, SUB = 0xFF94A3B8,
                     ACCENT = 0xFF22C3E6, GREEN = 0xFF4ADE80, RED = 0xFFF87171, ORANGE = 0xFFFBBF24;
    static final Typeface MONO = Typeface.create("monospace", Typeface.BOLD), MED = Typeface.create("sans-serif-medium", Typeface.NORMAL),
                          BOLD = Typeface.create("sans-serif", Typeface.BOLD);

    private final Handler ui = new Handler(Looper.getMainLooper());
    private int pad;
    private TextView status, cur; private Button checkBtn;
    private LinearLayout homeList, kernelList, dlList;          // card containers per tab
    private final View[] pages = new View[4]; private final TextView[] tabs = new TextView[4];

    int dp(float v) { return (int) (v * getResources().getDisplayMetrics().density + 0.5f); }

    GradientDrawable round(int fill, float radiusDp) { GradientDrawable g = new GradientDrawable(); g.setColor(fill); g.setCornerRadius(dp(radiusDp)); return g; }

    TextView text(String t, float sp, int color, Typeface tf) {
        TextView v = new TextView(this); v.setText(t); v.setTextSize(sp); v.setTextColor(color); if (tf != null) v.setTypeface(tf); return v;
    }

    LinearLayout card() {
        LinearLayout c = new LinearLayout(this); c.setOrientation(LinearLayout.VERTICAL);
        c.setBackground(round(CARD, 24)); c.setPadding(dp(20), dp(18), dp(20), dp(20));
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(-1, -2); lp.topMargin = dp(14); c.setLayoutParams(lp);
        return c;
    }

    /** Rounded pill button. outline = transparent with a border (secondary action). */
    Button pill(String t, int fill, int textColor, boolean outline) {
        Button b = new Button(this); b.setText(t); b.setAllCaps(false); b.setTextSize(16); b.setTypeface(MED); b.setStateListAnimator(null);
        b.setTextColor(new ColorStateList(new int[][]{{-android.R.attr.state_enabled}, {}}, new int[]{SUB, textColor}));
        GradientDrawable g = round(outline ? 0x00000000 : fill, 100); if (outline) g.setStroke(dp(1.5f), LINE);
        GradientDrawable off = round(outline ? 0x00000000 : LINE, 100); if (outline) off.setStroke(dp(1.5f), LINE);
        StateListDrawable sl = new StateListDrawable(); sl.addState(new int[]{-android.R.attr.state_enabled}, off); sl.addState(new int[]{}, g);
        b.setBackground(sl);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(-1, dp(52)); lp.topMargin = dp(12); b.setLayoutParams(lp);
        return b;
    }
    Button button(String t, int color) { return pill(t, color, 0xFF000000, false); }

    TextView badge(String t, int color) {
        TextView v = text(t, 12, color, BOLD); v.setLetterSpacing(0.06f);
        v.setBackground(round((color & 0x00FFFFFF) | 0x2E000000, 10)); v.setPadding(dp(10), dp(4), dp(10), dp(4));
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(-2, -2); lp.leftMargin = dp(10); v.setLayoutParams(lp);
        return v;
    }

    /** Row of label/value columns, like RSI / MACD / 24h Vol. */
    LinearLayout stats(String[][] kv) {
        LinearLayout r = new LinearLayout(this); r.setPadding(0, dp(14), 0, dp(4));
        for (int i = 0; i < kv.length; i++) {
            LinearLayout col = new LinearLayout(this); col.setOrientation(LinearLayout.VERTICAL);
            col.setGravity(i == 0 ? Gravity.START : i == kv.length - 1 ? Gravity.END : Gravity.CENTER_HORIZONTAL);
            col.addView(text(kv[i][0], 13, SUB, MED));
            TextView v = text(kv[i][1], 17, kv[i].length > 2 ? Integer.parseInt(kv[i][2]) : TEXT, MONO); v.setPadding(0, dp(4), 0, 0); col.addView(v);
            r.addView(col, new LinearLayout.LayoutParams(0, -2, 1));
        }
        return r;
    }

    View divider() { View d = new View(this); d.setBackgroundColor(LINE); LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(-1, dp(1)); lp.topMargin = dp(12); lp.bottomMargin = dp(4); d.setLayoutParams(lp); return d; }

    TextView section(String t) { TextView h = text(t, 13, SUB, BOLD); h.setLetterSpacing(0.1f); h.setPadding(dp(4), dp(26), 0, 0); return h; }

    /** One tab page: big title header + scrolling list. Returns the list container. */
    LinearLayout page(int idx, String title, View right, View sub) {
        LinearLayout l = new LinearLayout(this); l.setOrientation(LinearLayout.VERTICAL); l.setPadding(dp(18), dp(20), dp(18), dp(28));
        LinearLayout top = new LinearLayout(this); top.setGravity(Gravity.CENTER_VERTICAL);
        top.addView(text(title, 32, TEXT, BOLD), new LinearLayout.LayoutParams(0, -2, 1));
        if (right != null) top.addView(right);
        l.addView(top);
        if (sub != null) l.addView(sub);
        ScrollView sv = new ScrollView(this); sv.setBackgroundColor(BG); sv.setFillViewport(true); sv.addView(l);
        pages[idx] = sv; return l;
    }

    static final String[][] TAB = {{"\u2302", "Home"}, {"\u25C6", "Kernels"}, {"\u21E9", "Downloads"}, {"\u2699", "Tools"}};
    /** Tab label with a bigger icon on top (optional green dot = update waiting). */
    CharSequence tabText(int i, boolean dot) {
        android.text.SpannableStringBuilder b = new android.text.SpannableStringBuilder(TAB[i][0]);
        b.setSpan(new android.text.style.RelativeSizeSpan(1.7f), 0, b.length(), 0);
        b.append("\n").append(TAB[i][1]);
        if (dot) { int st = b.length(); b.append(" \u2022"); b.setSpan(new android.text.style.ForegroundColorSpan(GREEN), st, b.length(), 0); }
        return b;
    }

    void select(int i) {
        for (int k = 0; k < 4; k++) {
            pages[k].setVisibility(k == i ? View.VISIBLE : View.GONE);
            tabs[k].setTextColor(k == i ? ACCENT : SUB);
            tabs[k].setBackground(k == i ? round(0x2622C3E6, 18) : null);
        }
        getSharedPreferences("ui", MODE_PRIVATE).edit().putInt("tab", i).apply();
    }

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        pad = dp(20);
        getWindow().setStatusBarColor(BG); getWindow().setNavigationBarColor(CARD);

        // Home: title + cyan "Check" pill, installed info, status, ROM card
        checkBtn = pill("\u21BB  Check", ACCENT, 0xFF000000, false);
        checkBtn.setLayoutParams(new LinearLayout.LayoutParams(-2, dp(48))); checkBtn.setPadding(dp(22), 0, dp(22), 0);
        checkBtn.setOnClickListener(v -> check());
        LinearLayout sub = new LinearLayout(this); sub.setOrientation(LinearLayout.VERTICAL);
        cur = text("Installed: \u2026", 14, SUB, MED); cur.setPadding(0, dp(6), 0, 0); cur.setLineSpacing(dp(3), 1);
        status = text("", 15, SUB, MED); status.setPadding(0, dp(8), 0, 0);
        sub.addView(cur); sub.addView(status);
        homeList = page(0, "Ultimate ROM", checkBtn, sub);
        kernelList = page(1, "Kernels", null, text("Ultimate Kernel builds for the A50 - switch variant or update in one tap.", 14, SUB, MED));
        dlList = page(2, "Downloads", null, text("Custom recoveries and root manager apps.", 14, SUB, MED));
        LinearLayout tools = page(3, "Tools", null, text("Tweaks, Dual apps, recovery and support.", 14, SUB, MED));
        for (LinearLayout l : new LinearLayout[]{kernelList, dlList}) l.addView(text("\nLoading\u2026", 14, SUB, MED));
        addTweaks(tools, pad);

        new Thread(() -> {
            int kd = Ota.runningKernelDate(); String kid = Ota.runningKernelId();
            String t = "v" + Ota.prop("ro.ur.version") + "  \u2022  patch " + Ota.prop("ro.build.version.security_patch")
                + "\n" + (kid == null ? "Stock / other kernel" : "Ultimate Kernel " + (kid.isEmpty() ? "" : kid + " ") + kd)
                + "  \u2022  SELinux " + (Ota.runningSelinux().equals("permissive") ? "Permissive" : "Enforcing");
            ui.post(() -> cur.setText(t)); }).start();

        // bottom navigation
        LinearLayout nav = new LinearLayout(this); nav.setBackground(round(CARD, 0)); nav.setPadding(dp(8), dp(8), dp(8), dp(8));
        for (int i = 0; i < 4; i++) {
            TextView t = text("", 13, SUB, MED); t.setText(tabText(i, false)); t.setGravity(Gravity.CENTER); t.setPadding(0, dp(6), 0, dp(6));
            t.setLineSpacing(dp(2), 1); final int idx = i; t.setOnClickListener(v -> select(idx));
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(0, -2, 1); lp.leftMargin = lp.rightMargin = dp(4);
            nav.addView(t, lp); tabs[i] = t;
        }
        FrameLayout content = new FrameLayout(this); content.setBackgroundColor(BG);
        for (View v : pages) content.addView(v, new FrameLayout.LayoutParams(-1, -1));
        LinearLayout root = new LinearLayout(this); root.setOrientation(LinearLayout.VERTICAL); root.setBackgroundColor(BG);
        root.addView(content, new LinearLayout.LayoutParams(-1, 0, 1)); root.addView(nav, new LinearLayout.LayoutParams(-1, -2));
        // targetSdk 35 draws edge-to-edge: keep content clear of the status and navigation bars
        root.setOnApplyWindowInsetsListener((v, in) -> {
            android.graphics.Insets s = in.getInsets(WindowInsets.Type.systemBars());
            v.setPadding(s.left, s.top, s.right, 0); nav.setPadding(dp(8), dp(8), dp(8), dp(8) + s.bottom); return WindowInsets.CONSUMED; });
        setContentView(root);
        select(Math.max(0, Math.min(3, getSharedPreferences("ui", MODE_PRIVATE).getInt("tab", 0))));

        if (Build.VERSION.SDK_INT >= 33) requestPermissions(new String[]{"android.permission.POST_NOTIFICATIONS"}, 1);
        ui.post(() -> { try { CheckJob.schedule(this); } catch (Exception ignored) {} check(); });
    }

    private void check() {
        checkBtn.setEnabled(false); status.setTextColor(SUB); status.setText("Checking\u2026");
        new Thread(() -> {
            try {
                Ota o = Ota.fetch(); ui.post(() -> show(o));
            } catch (Exception e) {
                ui.post(() -> { status.setTextColor(RED); status.setText("Could not check for updates: " + e.getMessage()); checkBtn.setEnabled(true); });
            }
        }).start();
    }

    private void show(Ota o) {
        checkBtn.setEnabled(true);
        for (LinearLayout l : new LinearLayout[]{homeList, kernelList, dlList}) while (l.getChildCount() > 2) l.removeViewAt(2);
        boolean any = o.isNewer(), kNew = false;
        new Card(o, homeList);
        for (String mode : new String[]{"enforcing", "permissive"}) {
            boolean head = false;
            for (Ota k : o.kernels) {
                if (!k.selinux.equals(mode)) continue;
                if (!head) { kernelList.addView(section(mode.equals("enforcing") ? "ENFORCING \u2022 DEFAULT, MORE SECURE" : "PERMISSIVE \u2022 IF A MODULE OR APP NEEDS IT")); head = true; }
                new Card(k, kernelList); kNew |= k.isNewer();
            }
        }
        if (o.kernels.isEmpty()) kernelList.addView(text("\nNo kernels published yet.", 14, SUB, MED));
        if (!o.recoveries.isEmpty()) { dlList.addView(section("RECOVERIES")); for (Ota r : o.recoveries) new Card(r, dlList); }
        if (!o.managers.isEmpty()) { dlList.addView(section("ROOT MANAGERS")); for (Ota r : o.managers) new Card(r, dlList); }
        any |= kNew;
        status.setTextColor(any ? GREEN : SUB);
        status.setText(o.isNewer() ? "\u25B2 ROM update available" : kNew ? "\u25B2 Kernel update available - see Kernels" : "\u2713 You're up to date");
        tabs[1].setText(tabText(1, kNew));
    }

    private SharedPreferences prefs() { return getSharedPreferences("ota", MODE_PRIVATE); }

    /** One update entry (the ROM or a kernel): info text, progress bar, one action button. */
    private class Card {
        final Ota ota; TextView info; ProgressBar bar; Button action;
        final String key;   // one download per entry (DownloadService key)

        Card(Ota o, LinearLayout target) {
            ota = o; key = o.kernel ? "dl_k_" + o.id + "_" + o.selinux : o.recovery ? "dl_r_" + o.id : o.manager ? "dl_m_" + o.id : "dl";
            LinearLayout c = card();
            LinearLayout top = new LinearLayout(MainActivity.this); top.setGravity(Gravity.CENTER_VERTICAL);
            TextView name = text("", 19, TEXT, BOLD); top.addView(name, new LinearLayout.LayoutParams(0, -2, 1));
            TextView big = text("", 34, TEXT, MONO); big.setPadding(0, dp(6), 0, 0);
            info = text("", 14, SUB, null); info.setLineSpacing(dp(2), 1); info.setPadding(0, dp(10), 0, 0);
            info.setMaxLines(5); info.setEllipsize(android.text.TextUtils.TruncateAt.END);
            info.setOnClickListener(v -> info.setMaxLines(info.getMaxLines() == 5 ? 200 : 5));
            bar = new ProgressBar(MainActivity.this, null, android.R.attr.progressBarStyleHorizontal); bar.setMax(1000); bar.setVisibility(View.GONE);
            bar.setProgressTintList(ColorStateList.valueOf(ACCENT)); bar.setPadding(0, dp(10), 0, 0);
            action = pill("Download", ACCENT, 0xFF000000, false); action.setOnClickListener(v -> onAction());
            String size = (o.size / 1048576) + " MB";
            String[][] st; String badge = null; int bc = ACCENT;
            if (o.manager) {
                String run = Ota.runningKernelId();
                name.setText(o.name); big.setText(o.version);
                if (run != null && o.id.equalsIgnoreCase(run)) { badge = "FOR YOUR KERNEL"; bc = GREEN; }
                st = new String[][]{{"Type", "App"}, {"Size", size}};
                info.setText(o.changelog);
            } else if (o.recovery) {
                name.setText(o.name); big.setText(o.version);
                st = new String[][]{{"Type", "Recovery"}, {"Size", size}};
                info.setText(o.changelog);
            } else if (o.kernel) {
                name.setText(o.name);
                big.setText(o.version);
                boolean upToDate = o.isRunning() && o.versionCode <= Ota.runningKernelDate();
                if (o.isNewer()) { badge = "NEW"; bc = GREEN; } else if (o.isRunning()) badge = "INSTALLED";
                st = new String[][]{{"Root", o.id.isEmpty() ? "APatch" : o.id}, {"SELinux", o.selinux.equals("permissive") ? "Permissive" : "Enforcing"}, {"Size", size},
                    {"Status", o.isNewer() ? "Update" : upToDate ? "Current" : "Available", String.valueOf(o.isNewer() ? GREEN : TEXT)}};
                info.setText(o.changelog);
            } else {
                name.setText("Ultimate ROM");
                if (o.isNewer()) {
                    badge = "UPDATE"; bc = GREEN; big.setText("v" + o.version);
                    st = new String[][]{{"Released", o.date}, {"Patch", o.patch}, {"Size", size}};
                    info.setText(o.changelog);
                } else {
                    badge = "UP TO DATE"; big.setText("v" + o.version);
                    st = new String[][]{{"Released", o.date}, {"Patch", o.patch}};
                    info.setText("You're running the latest Ultimate ROM.");
                }
            }
            if (badge != null) top.addView(badge(badge, bc));
            c.addView(top); c.addView(big); c.addView(stats(st)); c.addView(divider()); c.addView(info); c.addView(bar);
            target.addView(c);
            // ROM: button only when newer. Kernels: always offered (switch variant / reinstall), labelled accordingly.
            if (o.manager) action.setText("Install app");
            else if (o.recovery) action.setText("Install this recovery");
            else if (!o.kernel && !o.isNewer()) return;
            if (o.kernel && !o.isNewer()) action.setText(o.isRunning() ? "Reinstall" : "Install this kernel");
            if (o.manager || o.recovery || (o.kernel && !o.isNewer())) { Button sec = pill(action.getText().toString(), 0, TEXT, true); sec.setOnClickListener(v -> onAction()); swap(sec); }
            c.addView(action);
            if (o.kernel && o.bootUrl != null) {
                Button bi = pill("boot.img for APatch", 0, ACCENT, true); bi.setOnClickListener(v -> bootImg(bi)); c.addView(bi);
            }
            if (o.recovery && key.equals(prefs().getString("rec_try", ""))) { prefs().edit().remove("rec_try").apply(); installResult(top); }
            if (DownloadService.active(key)) watch();
            else if (complete()) action.setText("Verify & install");
            else if (DownloadService.part(file()).length() > 0 && ota.size > 0)
                action.setText("Resume download (" + (DownloadService.part(file()).length() * 100 / ota.size) + "%)");
        }

        /** Secondary entries (reinstall / other variants / apps) get the outline pill instead of the cyan one. */
        private void swap(Button sec) { action = sec; }

        /** APatch users patch the plain boot.img in the APatch app. It is downloaded here first (resumes, MD5 checked) and only
         *  then copied to the Download folder. Up to 1.4.3 Android's DownloadManager wrote straight into Download: a second tap
         *  made "boot-1.img", and a file that was still downloading could be picked in APatch, which then failed to patch it. */
        void bootImg(Button b) {
            final String k = key + "_boot", label = b.getText().toString();
            final File f = new File(getExternalFilesDir(null), ota.bootFile);
            if (DownloadService.active(k)) { Toast.makeText(MainActivity.this, "Still downloading\u2026", Toast.LENGTH_SHORT).show(); return; }
            b.setEnabled(false); b.setText("Getting boot.img\u2026");
            new Thread(() -> {
                String err = null;
                try {
                    if (!f.exists() || !bootOk(f)) {
                        f.delete(); DownloadService.part(f).delete();
                        DownloadService.PROGRESS.remove(k);
                        ui.post(() -> DownloadService.start(MainActivity.this, k, ota.bootUrl, f, 0, ota.bootFile));
                        long t0 = System.currentTimeMillis();
                        while (!DownloadService.active(k) && DownloadService.PROGRESS.get(k) == null && System.currentTimeMillis() - t0 < 15000) Thread.sleep(200);
                        while (DownloadService.active(k)) {
                            long[] p = DownloadService.PROGRESS.get(k); final long mb = p == null ? 0 : p[0] / 1048576;
                            ui.post(() -> b.setText("Downloading boot.img\u2026 " + mb + " MB"));
                            Thread.sleep(700);
                        }
                        if (!f.exists()) err = "Download failed. Check your connection and tap again.";
                        else if (!bootOk(f)) { f.delete(); err = "The file arrived damaged. Tap to download it again."; }
                    }
                    if (err == null) { ui.post(() -> b.setText("Saving to Download\u2026")); toDownloads(f, ota.bootFile); }
                } catch (Exception e) { err = "Could not save the file: " + e.getMessage(); }
                final String e2 = err;
                ui.post(() -> {
                    b.setEnabled(true); b.setText(label);
                    if (isFinishing() || isDestroyed()) return;
                    if (e2 != null) { Toast.makeText(MainActivity.this, e2, Toast.LENGTH_LONG).show(); return; }
                    new AlertDialog.Builder(MainActivity.this).setTitle("boot.img is ready")
                        .setMessage(ota.bootFile + " is in your Download folder, complete and checked.\n\n1. Open APatch \u2192 Patch \u2192 select the boot image\n"
                            + "2. Pick " + ota.bootFile + " from Download\n3. Flash the patched image (apatch_patched_*.img) to Boot in recovery")
                        .setPositiveButton("OK", null).show();
                });
            }).start();
        }

        boolean bootOk(File f) throws Exception { return ota.bootMd5.isEmpty() ? f.length() > (1 << 20) : Ota.md5(f, null).equalsIgnoreCase(ota.bootMd5); }

        /** Copy a finished file into the public Download folder. It stays hidden there until it is complete. */
        void toDownloads(File src, String name) throws Exception {
            ContentResolver cr = getContentResolver(); Uri col = android.provider.MediaStore.Downloads.EXTERNAL_CONTENT_URI;
            String dot = name.contains(".") ? name.substring(name.lastIndexOf('.')) : "", base = name.substring(0, name.length() - dot.length());
            // our own earlier copies, also the "name-1" ones; files of other apps are not touched
            try { cr.delete(col, android.provider.MediaStore.MediaColumns.DISPLAY_NAME + " LIKE ?", new String[]{base + "%" + dot}); } catch (Exception ignored) { }
            ContentValues v = new ContentValues();
            v.put(android.provider.MediaStore.MediaColumns.DISPLAY_NAME, name);
            v.put(android.provider.MediaStore.MediaColumns.MIME_TYPE, "application/octet-stream");
            v.put(android.provider.MediaStore.MediaColumns.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS);
            v.put(android.provider.MediaStore.MediaColumns.IS_PENDING, 1);
            Uri u = cr.insert(col, v);
            if (u == null) throw new java.io.IOException("no access to the Download folder");
            try (java.io.InputStream in = new java.io.FileInputStream(src); java.io.OutputStream out = cr.openOutputStream(u)) {
                byte[] buf = new byte[1 << 18]; int r; while ((r = in.read(buf)) > 0) out.write(buf, 0, r);
            } catch (Exception e) { cr.delete(u, null, null); throw e; }
            v.clear(); v.put(android.provider.MediaStore.MediaColumns.IS_PENDING, 0); cr.update(u, v, null, null);
        }

        File file() { return new File(getExternalFilesDir(null), ota.file); }
        boolean complete() { File f = file(); return ota.size > 0 && f.exists() && f.length() == ota.size; }

        void onAction() { if (complete()) verify(); else download(); }

        void download() {
            // app updates before this one used Android's DownloadManager - drop any leftover
            long old = prefs().getLong(key, -1);
            if (old >= 0) { ((DownloadManager) getSystemService(DOWNLOAD_SERVICE)).remove(old); prefs().edit().remove(key).apply(); }
            File f = file(); if (f.exists() && !complete()) f.delete();      // a finished-but-wrong file; the .part is kept to resume
            DownloadService.start(MainActivity.this, key, ota.url, f, ota.size, ota.label());
            watch();
        }

        /** Follow the download (also after leaving and reopening the app). */
        void watch() {
            final long since = System.currentTimeMillis();   // give the service a moment to start
            action.setEnabled(false); action.setText("Downloading…"); bar.setVisibility(View.VISIBLE);
            ui.post(new Runnable() { public void run() {
                if (isFinishing() || isDestroyed()) return;
                long[] p = DownloadService.PROGRESS.get(key);
                long got = p != null ? p[0] : DownloadService.part(file()).length();
                if (ota.size > 0) bar.setProgress((int) (got * 1000 / ota.size));
                int st = p == null ? -1 : (int) p[2];
                if (st == DownloadService.WAITING) action.setText("Waiting for connection… (resumes by itself)");
                else if (st == DownloadService.RUNNING) action.setText("Downloading… " + (ota.size > 0 ? got * 100 / ota.size + "%" : ""));
                if (complete()) { verify(); return; }
                boolean settled = System.currentTimeMillis() - since > 5000;
                if (st == DownloadService.FAILED || (st == DownloadService.DONE && !complete())
                        || (settled && !DownloadService.active(key) && st != DownloadService.RUNNING && st != DownloadService.WAITING)) {
                    action.setText("Download stopped — tap to resume"); action.setEnabled(true); bar.setVisibility(View.GONE); return;
                }
                ui.postDelayed(this, 1000);
            }});
        }

        void verify() {
            File f = file();
            action.setEnabled(false); action.setText("Checking file (MD5)…"); bar.setVisibility(View.VISIBLE);
            new Thread(() -> {
                try {
                    String m = Ota.md5(f, done -> ui.post(() -> bar.setProgress((int) (done * 1000 / Math.max(1, f.length())))));
                    ui.post(() -> {
                        bar.setVisibility(View.GONE); action.setEnabled(true);
                        if (!m.equals(ota.md5)) { f.delete(); action.setText("File damaged — download again"); return; }
                        action.setText("Verify & install"); confirmInstall();
                    });
                } catch (Exception e) { ui.post(() -> { action.setText("Verify failed — tap to retry"); action.setEnabled(true); }); }
            }).start();
        }

        void confirmInstall() {
            if (ota.manager) { installApk(); return; }
            String msg = ota.recovery
                ? "The phone will reboot to your current recovery and flash " + ota.name + " " + ota.version + ".\nIt replaces your recovery. Your ROM, apps and settings are not touched.\n\nThis needs root."
                : ota.kernel
                ? "The phone will reboot to recovery, flash " + ota.name + " " + ota.version + " and boot back up.\nYour ROM, apps and settings are not touched.\n\nThis needs root."
                : "The phone will reboot to recovery and install the update.\nYour current install options (root, apps) are kept. To change them, install the zip by hand from recovery.\n\nBack up first. This needs root.";
            new AlertDialog.Builder(MainActivity.this).setTitle("Install " + ota.label() + "?").setMessage(msg)
                .setPositiveButton("Reboot & install", (d, w) -> install())
                .setNegativeButton("Later", null).show();
        }

        /** After the restart: did the recovery from this zip really get installed? The recovery itself is only
         *  on screen for seconds and says nothing, so compare the zip's image with the recovery partition. */
        void installResult(LinearLayout top) {
            if (!complete()) return;
            new Thread(() -> {
                Boolean ok = Ota.recoveryInstalled(file());
                ui.post(() -> {
                    if (ok == null || isFinishing() || isDestroyed()) return;   // an add-on zip, or no root: nothing to report
                    if (ok) {
                        top.addView(badge("INSTALLED", GREEN));
                        new AlertDialog.Builder(MainActivity.this).setTitle(ota.label() + " is installed \u2713")
                            .setMessage("It replaced your old recovery.\nTo see it: Tools > Reboot to recovery.")
                            .setPositiveButton("OK", null).show();
                    } else {
                        String path = "/sdcard/Android/data/" + getPackageName() + "/files/" + file().getName();
                        new AlertDialog.Builder(MainActivity.this).setTitle(ota.label() + " was not installed")
                            .setMessage("The phone restarted, but your old recovery is still there.\n\nTry again, or flash the zip by hand in recovery:\n" + path)
                            .setPositiveButton("Try again", (d, w) -> install())
                            .setNegativeButton("Close", null).show();
                    }
                });
            }).start();
        }

        /** Root manager APK: hand it to Android's installer (no root or reboot needed). */
        void installApk() {
            Uri u = ApkProvider.uriFor(MainActivity.this, file());
            Intent i = new Intent(Intent.ACTION_VIEW).setDataAndType(u, "application/vnd.android.package-archive")
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION | Intent.FLAG_ACTIVITY_NEW_TASK);
            try { startActivity(i); }
            catch (Exception e) {
                // fallback with root: pm install
                String path = "/sdcard/Android/data/" + getPackageName() + "/files/" + file().getName();
                new Thread(() -> { int rc = Ota.su("pm install -r '" + path + "'");
                    ui.post(() -> Toast.makeText(MainActivity.this, rc == 0 ? ota.name + " installed" : "Install failed - open " + path + " in Files", Toast.LENGTH_LONG).show()); }).start();
            }
        }

        void install() {
            // TWRP-based recoveries (SHRP, OrangeFox, PBRP) read OpenRecoveryScript on boot
            String path = "/sdcard/Android/data/" + getPackageName() + "/files/" + file().getName();
            String ors = "mkdir -p /cache/recovery && echo 'install " + path + "' > /cache/recovery/openrecoveryscript";
            // ROM only: ur_ota flag makes the installer skip AROMA and reuse saved options.
            // Kernel: make sure no stale flag is left that would affect a later manual ROM flash.
            String cmd = ota.kernel || ota.recovery
                ? ors + " && rm -f /cache/recovery/ur_ota && sync && reboot recovery"
                : ors + " && echo 1 > /cache/recovery/ur_ota && (cp -f /data/ur_choices /cache/ur_choices 2>/dev/null; true) && sync && reboot recovery";
            action.setEnabled(false); action.setText("Rebooting to recovery…");
            // the app is killed by the reboot: note the attempt now, the result is shown on the next start
            if (ota.recovery) prefs().edit().putString("rec_try", key).commit();
            new Thread(() -> {
                int rc = Ota.su(cmd);
                if (rc != 0) prefs().edit().remove("rec_try").apply();
                if (rc != 0) ui.post(() -> { action.setText("Root denied (" + rc + ") — tap to retry"); action.setEnabled(true);
                    Toast.makeText(MainActivity.this, "Allow Ultimate ROM in your root manager, or flash by hand:\n" + path, Toast.LENGTH_LONG).show(); });
            }).start();
        }
    }

    /** Live RAM variant + zram size. Both nodes are world-readable, so no root needed.
     *  Long math here is 64-bit (unlike the phone shell), so no overflow. */
    private String ramInfo() {
        long memKb = readLong("/proc/meminfo", "MemTotal:");       // kB
        long diskB = readLong("/sys/block/zram0/disksize", null);  // bytes
        String variant = memKb >= 4800000 ? "6 GB variant" : "4 GB variant";
        String zram = diskB > 0 ? (diskB / 1048576) + " MB" : "off";
        return "RAM: " + variant + "  ·  zram " + zram;
    }

    private long readLong(String path, String key) {
        try (java.io.BufferedReader r = new java.io.BufferedReader(new java.io.FileReader(path))) {
            String line;
            while ((line = r.readLine()) != null) {
                if (key == null) return Long.parseLong(line.trim());
                if (line.startsWith(key)) return Long.parseLong(line.trim().split("\\s+")[1]);
            }
        } catch (Exception e) {}
        return -1;
    }

    /** Tools tab: Ultimate Settings, Dual apps / recovery, support, more from the developer. */
    private void addTweaks(LinearLayout l, int pad) {
        l.addView(section("ULTIMATE SETTINGS"));
        LinearLayout c = card(); l.addView(c);
        addChoice(c, "Animation speed", Tweaks.ANIM, "anim", 1, i -> Tweaks.animCmd(i));
        addChoice(c, "CPU profile", Tweaks.CPU, "cpu", 1, i -> Tweaks.cpuCmd(i));
        addChoice(c, "Memory profile", Tweaks.MEM, "mem", 1, i -> Tweaks.memCmd(i));
        TextView ram = text(ramInfo(), 13, ACCENT, MONO); ram.setPadding(0, dp(12), 0, 0); c.addView(ram);
        TextView n = text("Applies right away (root needed) and is re-applied after every reboot.", 13, SUB, null); n.setPadding(0, dp(14), 0, 0);
        c.addView(n);

        l.addView(section("TOOLS"));
        LinearLayout t = card(); l.addView(t);
        t.addView(text("Dual apps", 18, TEXT, BOLD));
        t.addView(text("Clone any app into Samsung's Dual apps profile.", 14, SUB, null));
        Button da = pill("Choose apps", ACCENT, 0xFF000000, false); da.setOnClickListener(v -> dualApps()); t.addView(da);
        t.addView(divider());
        t.addView(text("Private space", 18, TEXT, BOLD));
        t.addView(text("Locked, hidden area for private apps and second accounts - the alternative to Secure Folder, which Samsung blocks on unlocked phones. Set it up once here, then open it from the app drawer.", 14, SUB, null));
        Button ps = pill("Set up Private space", 0, TEXT, true);
        ps.setOnClickListener(v -> new Thread(() -> {
            // Ultimate ROM 2.7.4+: the ROM opens the screen when this property is set (etc/init/ur_private.rc). No root needed.
            // Older ROMs refuse the property; there, root opens the screen as before.
            int rc = Ota.sh("setprop ur.private_space 1");
            if (rc != 0) rc = Ota.su("am start --user 0 -n com.android.settings/.privatespace.PrivateSpaceAuthenticationActivity");
            if (rc != 0) ui.post(() -> Toast.makeText(this, "On this ROM version this needs root. Update Ultimate ROM, or allow the app in your root manager.", Toast.LENGTH_LONG).show());
        }).start());
        t.addView(ps);
        t.addView(divider());
        t.addView(text("Recovery", 18, TEXT, BOLD));
        t.addView(text("Tip: add the \"Recovery\" tile to your quick panel.", 14, SUB, null));
        Button rr = pill("Reboot to recovery", 0, TEXT, true);
        rr.setOnClickListener(v -> new AlertDialog.Builder(this).setTitle("Reboot to recovery?")
            .setMessage("The phone will restart into recovery.")
            .setPositiveButton("Reboot", (d, w) -> new Thread(() -> {
                int rc = Ota.su("sync; reboot recovery");
                if (rc != 0) ui.post(() -> Toast.makeText(this, "Root denied - allow Ultimate ROM in your root manager", Toast.LENGTH_LONG).show());
            }).start())
            .setNegativeButton("Cancel", null).show());
        t.addView(rr);

        l.addView(section("SUPPORT"));
        LinearLayout s = card(); l.addView(s);
        s.addView(text("Found a bug?", 18, TEXT, BOLD));
        s.addView(text("Send your logs, and a screenshot if you like, to the developer. Then post your report ID in the Telegram group.", 14, SUB, null));
        Button br = pill("Send bug report", 0, TEXT, true); br.setOnClickListener(v -> askBugReport()); s.addView(br);

        l.addView(section("MORE FROM THE DEVELOPER"));
        LinearLayout m = card(); l.addView(m);
        LinearLayout mt = new LinearLayout(this); mt.setGravity(Gravity.CENTER_VERTICAL);
        mt.addView(text("Revenue Rocket Pro", 18, TEXT, BOLD), new LinearLayout.LayoutParams(0, -2, 1)); mt.addView(badge("CRYPTO", ORANGE));
        m.addView(mt);
        m.addView(text("Automated crypto trading platform by the Ultimate ROM developer.", 14, SUB, null));
        TextView risk = text("Trading crypto is risky - you can lose money. Only use funds you can afford to lose.", 12, ORANGE, null);
        risk.setPadding(0, dp(8), 0, 0); m.addView(risk);
        Button md = pill("Open website", 0, ACCENT, true);
        md.setOnClickListener(v -> {
            try { startActivity(new Intent(Intent.ACTION_VIEW, Uri.parse("https://www.revenuerocketpro.com/index.html"))); }
            catch (Exception e) { Toast.makeText(this, "No browser found", Toast.LENGTH_SHORT).show(); }
        });
        m.addView(md);
    }

    /** Dual Messenger for any app: tick apps to clone them into Samsung's Dual apps profile. */
    private void dualApps() {
        Toast.makeText(this, "Loading apps…", Toast.LENGTH_SHORT).show();
        new Thread(() -> {
            if (DualApps.suOut("id") == null) {
                ui.post(() -> Toast.makeText(this, "Root denied - allow Ultimate ROM in your root manager", Toast.LENGTH_LONG).show());
                return;
            }
            if (!DualApps.profileExists()) {
                ui.post(() -> new AlertDialog.Builder(this).setTitle("Dual apps")
                    .setMessage("Turn on Dual Messenger for any one app first (Settings → Advanced features → Dual Messenger). "
                        + "That creates the Dual apps profile; after that you can add any app here.")
                    .setPositiveButton("OK", null).show());
                return;
            }
            java.util.LinkedHashMap<String, String> apps = DualApps.launchable(this);
            java.util.Set<String> on = DualApps.cloned();
            String[] names = apps.keySet().toArray(new String[0]);
            String[] pkgs = apps.values().toArray(new String[0]);
            boolean[] was = new boolean[pkgs.length], now = new boolean[pkgs.length];
            for (int i = 0; i < pkgs.length; i++) was[i] = now[i] = on.contains(pkgs[i]);
            ui.post(() -> new AlertDialog.Builder(this).setTitle("Dual apps - tick to clone")
                .setMultiChoiceItems(names, now, (d, i, c) -> now[i] = c)
                .setPositiveButton("Apply", (d, w) -> new Thread(() -> {
                    int ok = 0, bad = 0;
                    for (int i = 0; i < pkgs.length; i++)
                        if (now[i] != was[i]) { if (DualApps.set(pkgs[i], now[i])) ok++; else bad++; }
                    String m = ok + " app(s) changed" + (bad > 0 ? ", " + bad + " failed" : "")
                        + ". Cloned apps show on the home screen with the Dual Messenger badge.";
                    ui.post(() -> Toast.makeText(this, m, Toast.LENGTH_LONG).show());
                }).start())
                .setNegativeButton("Cancel", null).show());
        }).start();
    }

    private String brNote = ""; private boolean brLogs = true; private Uri brFile;

    private void askBugReport() {
        LinearLayout l = new LinearLayout(this); l.setOrientation(LinearLayout.VERTICAL); l.setPadding(dp(24), dp(8), dp(24), 0);
        EditText e = new EditText(this); e.setHint("What went wrong? What were you doing?"); e.setMinLines(3); e.setText(brNote); l.addView(e);
        CheckBox k = new CheckBox(this); k.setText("Attach system logs (needs root)"); k.setChecked(brLogs); l.addView(k);
        CheckBox a = new CheckBox(this);
        if (brFile != null) { a.setText("Attach " + BugReport.fileName(this, brFile)); a.setChecked(true); l.addView(a); }
        l.addView(text("Emails, phone numbers, IMEI and Wi-Fi names are removed from the logs, but they can still show app names and other details."
            + (brFile != null ? " Your own file is sent as it is, so check it first." : ""), 13, SUB, null));
        ScrollView sv = new ScrollView(this); sv.addView(l);
        new AlertDialog.Builder(this).setTitle("Send bug report").setView(sv)
            .setPositiveButton("Send", (d, w) -> {
                String note = e.getText().toString(); boolean logs = k.isChecked(); Uri file = brFile != null && a.isChecked() ? brFile : null;
                brNote = note; brLogs = logs;
                Toast.makeText(this, logs ? "Collecting logs…" : "Sending…", Toast.LENGTH_SHORT).show();
                new Thread(() -> {
                    String msg; boolean sent = false;
                    try {
                        msg = "Report sent! Your report ID: " + BugReport.run(this, note, logs, file) + "\nPost this ID in the Telegram group with your bug."; sent = true;
                        if (BugReport.noLogs) msg += "\n\nIt was sent without system logs, because the app has no root access.";
                    } catch (Exception ex) { msg = "Could not send report: " + ex.getMessage(); }
                    String m = msg; boolean ok = sent;
                    ui.post(() -> {
                        if (ok) { brNote = ""; brFile = null; brLogs = true; }
                        if (!isFinishing() && !isDestroyed()) new AlertDialog.Builder(this).setTitle("Bug report").setMessage(m).setPositiveButton("OK", null).show();
                    });
                }).start();
            })
            .setNeutralButton("Add file", (d, w) -> {
                brNote = e.getText().toString(); brLogs = k.isChecked();
                try { startActivityForResult(new Intent(Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType("*/*"), 77); }
                catch (Exception ex) { Toast.makeText(this, "No file picker found", Toast.LENGTH_LONG).show(); }
            })
            .setNegativeButton("Cancel", null).show();
    }

    @Override protected void onActivityResult(int rq, int rs, Intent d) {
        super.onActivityResult(rq, rs, d);
        if (rq != 77) return;
        if (rs == RESULT_OK && d != null && d.getData() != null) brFile = d.getData();
        askBugReport();
    }

    /** Segmented chips (like the app's filter pills) instead of plain radio buttons. */
    private void addChoice(LinearLayout l, String label, String[] items, String key, int def, java.util.function.IntFunction<String> cmd) {
        TextView t = text(label, 14, SUB, MED); t.setPadding(0, l.getChildCount() == 0 ? 0 : dp(16), 0, dp(8)); l.addView(t);
        RadioGroup g = new RadioGroup(this); g.setOrientation(RadioGroup.HORIZONTAL);
        g.setBackground(round(BG, 100)); g.setPadding(dp(4), dp(4), dp(4), dp(4));
        int sel = Tweaks.prefs(this).getInt(key, def);
        for (int i = 0; i < items.length; i++) {
            RadioButton r = new RadioButton(this); r.setId(1000 + i); r.setButtonDrawable(null);
            r.setText(items[i].replace(" (default)", "").replace(" (Samsung)", "")); r.setGravity(Gravity.CENTER); r.setTextSize(13); r.setTypeface(MED);
            r.setTextColor(new ColorStateList(new int[][]{{android.R.attr.state_checked}, {}}, new int[]{0xFF000000, TEXT}));
            StateListDrawable bg = new StateListDrawable();
            bg.addState(new int[]{android.R.attr.state_checked}, round(ACCENT, 100)); bg.addState(new int[]{}, round(0x00000000, 100));
            r.setBackground(bg); r.setPadding(dp(6), dp(10), dp(6), dp(10));
            g.addView(r, new RadioGroup.LayoutParams(0, -2, 1)); if (i == sel) r.setChecked(true);
        }
        g.setOnCheckedChangeListener((grp, id) -> {
            int i = id - 1000; Tweaks.prefs(this).edit().putInt(key, i).apply();
            new Thread(() -> {
                int rc = Ota.su(cmd.apply(i));
                boolean root = rc == 0 || Ota.su("true") == 0;   // a failed setting is not the same as no root
                ui.post(() -> Toast.makeText(this, rc == 0 ? label + ": " + items[i] : root ? label + ": part of it could not be set (" + rc + ")"
                        : "Root denied - allow Ultimate ROM in your root manager", Toast.LENGTH_SHORT).show());
            }).start();
        });
        l.addView(g);
    }
}
