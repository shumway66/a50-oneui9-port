package com.ultimaterom.updater;

import android.content.Context;
import android.database.Cursor;
import android.net.Uri;
import android.os.Build;
import android.provider.OpenableColumns;
import android.util.Base64;
import java.io.*;
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.util.zip.GZIPOutputStream;

/** Collects logs with root (without root: ROM info only), removes obvious personal data, adds an optional file the user picked, uploads to the ROM server. */
public class BugReport {
    static final String URL_REPORT = "https://www.revenuerocketpro.com/api/rom/report";

    static final int MAX_FILE = 5 * 1024 * 1024;
    /** true if the last report went out without system logs although they were wanted (no root) */
    static volatile boolean noLogs;

    static String fileName(Context c, Uri u) {
        try (Cursor q = c.getContentResolver().query(u, new String[]{OpenableColumns.DISPLAY_NAME}, null, null, null)) {
            if (q != null && q.moveToFirst() && q.getString(0) != null) return q.getString(0).replaceAll("[^\\w. ()-]", "_");
        } catch (Exception e) { }
        return "file";
    }

    private static byte[] readFile(Context c, Uri u) throws Exception {
        try (InputStream in = c.getContentResolver().openInputStream(u)) {
            if (in == null) throw new Exception("the file could not be opened");
            ByteArrayOutputStream o = new ByteArrayOutputStream(); byte[] b = new byte[1 << 16]; int n;
            while ((n = in.read(b)) > 0) { o.write(b, 0, n); if (o.size() > MAX_FILE) throw new Exception("the file is too big (5 MB at most)"); }
            return o.toByteArray();
        }
    }

    static String run(Context c, String note, boolean logs, Uri file) throws Exception {
        byte[] extra = file == null ? null : readFile(c, file);
        File f = new File(c.getCacheDir(), "br.txt");
        String p = f.getAbsolutePath();
        String cmd = "( echo '== note'; cat " + p + ".note 2>/dev/null; echo; "
            + "echo '== rom'; getprop ro.ur.version; getprop ro.build.version.security_patch; uname -a; "
            + "echo '== choices'; cat /cache/ur_choices 2>/dev/null; "
            + "echo '== firstboot'; head -40 /data/local/tmp/ur_firstboot.log 2>/dev/null; "
            + "echo '== props'; getprop | grep -vE 'serial|imei|meid|iccid|ril.serial|bt.*addr|wifi.*mac|macaddr|gsm.sim.operator.numeric|phone'; "
            + "echo '== dmesg'; dmesg | tail -400; "
            + "echo '== logcat'; logcat -d -b main,system,crash,events -t 12000 ) > " + p + " 2>&1; chmod 644 " + p;
        try (FileOutputStream o = new FileOutputStream(p + ".note")) { o.write(note.getBytes(StandardCharsets.UTF_8)); }
        new File(p + ".note").setReadable(true, false);
        boolean root = logs && Ota.su(cmd) == 0 && f.exists() && f.length() > 0;
        noLogs = logs && !root;
        if (!root) {
            f.delete();
            String t = "== note\n" + note + "\n== rom\n" + Ota.prop("ro.ur.version") + "\n" + Build.VERSION.SECURITY_PATCH + "\nLinux localhost " + System.getProperty("os.version")
                + "\n== choices\n(" + (logs ? "no root" : "sent without logs") + ")\n== props\n[ro.boot.em.model]: [" + Ota.prop("ro.boot.em.model") + "]\n[ro.ur.versioncode]: [" + Ota.prop("ro.ur.versioncode") + "]\n== logcat\n";
            try (FileOutputStream o = new FileOutputStream(f)) { o.write(t.getBytes(StandardCharsets.UTF_8)); }
        }

        // scrub obvious personal data before upload
        StringBuilder sb = new StringBuilder();
        try (BufferedReader r = new BufferedReader(new InputStreamReader(new FileInputStream(f), StandardCharsets.UTF_8))) {
            String l;
            while ((l = r.readLine()) != null) {
                l = l.replaceAll("[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,}", "<email>")
                     .replaceAll("\\b\\d{15}\\b", "<imei>")
                     .replaceAll("(?<![\\w.:/-])\\+?\\d{10,13}(?![\\w.:/-])", "<number>")
                     .replaceAll("(?i)ssid[=:]\\s*\"?[^\",}\\s]+", "ssid=<hidden>");
                sb.append(l).append('\n');
            }
        }
        f.delete(); new File(p + ".note").delete();
        if (extra != null) sb.append("== attachment ").append(fileName(c, file)).append('\n').append(Base64.encodeToString(extra, Base64.DEFAULT));
        ByteArrayOutputStream bo = new ByteArrayOutputStream();
        try (GZIPOutputStream gz = new GZIPOutputStream(bo)) { gz.write(sb.toString().getBytes(StandardCharsets.UTF_8)); }

        try {
            return upload(bo.toByteArray());
        } catch (Exception up) {
            // server unreachable (DNS filter, no internet...) -> save so the user can send it in Telegram
            String name = "UltimateROM_report_" + new java.text.SimpleDateFormat("MMdd_HHmm", java.util.Locale.US).format(new java.util.Date()) + ".txt.gz";
            String out = "/sdcard/Download/" + name;
            File tmp = new File(c.getCacheDir(), name);
            try (FileOutputStream o = new FileOutputStream(tmp)) { o.write(bo.toByteArray()); }
            tmp.setReadable(true, false);
            if (Ota.su("cp " + tmp.getAbsolutePath() + " " + out + " && chmod 666 " + out) == 0) {
                tmp.delete();
                throw new Exception("couldn't reach the server (" + up.getMessage() + ").\n\nThe report was saved to Download/" + name
                    + " - please send that file in the Telegram group.");
            }
            throw up;
        }
    }

    private static String upload(byte[] gz) throws Exception {
        HttpURLConnection h = (HttpURLConnection) new URL(URL_REPORT).openConnection();
        h.setRequestMethod("POST"); h.setDoOutput(true); h.setConnectTimeout(20000); h.setReadTimeout(60000);
        h.setRequestProperty("Content-Type", "application/gzip");
        h.setRequestProperty("User-Agent", "UltimateROM/" + Ota.prop("ro.ur.version") + " " + Build.MODEL);
        try (OutputStream o = h.getOutputStream()) { o.write(gz); }
        int code = h.getResponseCode();
        InputStream in = code < 400 ? h.getInputStream() : h.getErrorStream();
        String body = new BufferedReader(new InputStreamReader(in)).readLine();
        if (code != 200) throw new Exception("server said " + code + ": " + body);
        return body.trim();
    }
}
