package com.ultimaterom.updater;

import org.json.JSONObject;
import java.io.*;
import java.net.HttpURLConnection;
import java.net.URL;
import java.security.MessageDigest;

/** Update info + helpers. update.json lives in the a50-oneui9-port repo. */
public class Ota {
    public static final String JSON_URL =
        "https://raw.githubusercontent.com/shumway66/a50-oneui9-port/master/ota/update.json";

    public String version, date, patch, url, md5, changelog, file;
    public int versionCode; public long size;

    /** Kernel entries: id (variant tag in uname, e.g. "KSU"; "" = main build), name for the card. */
    public boolean kernel, recovery, manager; public String id = "", name = "";
    /** Kernels: "enforcing" or "permissive" (SELinux flavour of the build). */
    public String selinux = "permissive";
    public java.util.List<Ota> managers = new java.util.ArrayList<>();    // "managers" (root manager APKs)
    public String bootUrl, bootFile, bootMd5 = "";   // kernels: plain boot.img for patching in APatch (main kernel only)
    public java.util.List<Ota> kernels = new java.util.ArrayList<>();     // on the ROM entry: "kernels" in update.json
    public java.util.List<Ota> recoveries = new java.util.ArrayList<>();  // "recoveries" (flashable zips)

    public static Ota fetch() throws Exception {
        HttpURLConnection c = (HttpURLConnection) new URL(JSON_URL + "?t=" + System.currentTimeMillis()).openConnection();
        c.setConnectTimeout(15000); c.setReadTimeout(15000);
        StringBuilder sb = new StringBuilder();
        try (BufferedReader r = new BufferedReader(new InputStreamReader(c.getInputStream()))) {
            String l; while ((l = r.readLine()) != null) sb.append(l).append('\n');
        }
        JSONObject j = new JSONObject(sb.toString());
        Ota o = new Ota();
        o.version = j.getString("version"); o.versionCode = j.getInt("versionCode");
        o.date = j.optString("date"); o.patch = j.optString("security_patch");
        o.url = j.getString("url"); o.md5 = j.getString("md5").toLowerCase();
        o.size = j.optLong("size"); o.changelog = j.optString("changelog");
        o.file = j.optString("filename", "Ultimate_Rom_" + o.version + ".zip");
        org.json.JSONArray ks = j.optJSONArray("kernels");
        for (int n = 0; ks != null && n < ks.length(); n++) {
            JSONObject k = ks.getJSONObject(n);
            Ota x = new Ota(); x.kernel = true;
            x.id = k.optString("id", ""); x.name = k.optString("name", "Ultimate Kernel");
            x.selinux = k.optString("selinux", "permissive").toLowerCase();   // entries before 2.6.4 were permissive builds
            x.version = k.getString("version");               // build date, e.g. 20261130
            x.versionCode = Integer.parseInt(x.version.replaceAll("\\D", ""));
            x.date = k.optString("date"); x.url = k.getString("url"); x.md5 = k.getString("md5").toLowerCase();
            x.size = k.optLong("size"); x.changelog = k.optString("changelog");
            x.file = k.optString("filename", "Ultimate_Kernel_A50_" + (x.id.isEmpty() ? "" : x.id + "_") + x.version + ".zip");
            JSONObject bi = k.optJSONObject("boot_img");
            if (bi != null && !bi.optString("url").isEmpty()) { x.bootUrl = bi.optString("url"); x.bootFile = bi.optString("filename", "boot.img"); x.bootMd5 = bi.optString("md5", ""); }
            o.kernels.add(x);
        }
        for (String list : new String[]{"recoveries", "managers"}) {
        org.json.JSONArray rs = j.optJSONArray(list);
        boolean mgr = list.equals("managers");
        for (int n = 0; rs != null && n < rs.length(); n++) {
            JSONObject r = rs.getJSONObject(n);
            Ota x = new Ota(); x.recovery = !mgr; x.manager = mgr;
            x.id = r.optString("id", ""); x.name = r.optString("name", "Recovery");
            x.version = r.getString("version"); x.date = r.optString("date");
            x.url = r.getString("url"); x.md5 = r.getString("md5").toLowerCase();
            x.size = r.optLong("size"); x.changelog = r.optString("changelog");
            x.file = r.optString("filename", (mgr ? "Manager_" : "Recovery_A50_") + x.id + "_" + x.version + (mgr ? ".apk" : ".zip"));
            (mgr ? o.managers : o.recoveries).add(x);
        }
        }
        return o;
    }

    /** Running kernel from uname: "... Ultimate Kernel A50 [TAG ]20261126". null if not an Ultimate Kernel. */
    private static final java.util.regex.Pattern KREL =
        java.util.regex.Pattern.compile("Ultimate Kernel A50 (?:([A-Za-z0-9_-]+) )?(\\d{8})");
    /** Variant tag; a feature suffix like "-SUSFS" (KSU-SUSFS, SUKISU-SUSFS) belongs to the same variant. */
    public static String runningKernelId() {
        java.util.regex.Matcher m = KREL.matcher(String.valueOf(System.getProperty("os.version")));
        if (!m.find()) return null;
        String t = m.group(1) == null ? "" : m.group(1);
        int dash = t.indexOf('-');
        return dash > 0 ? t.substring(0, dash) : t;
    }
    public static int runningKernelDate() {
        java.util.regex.Matcher m = KREL.matcher(String.valueOf(System.getProperty("os.version")));
        return m.find() ? Integer.parseInt(m.group(2)) : 0;
    }

    /** SELinux flavour of the running kernel: permissive builds boot with androidboot.selinux=permissive. */
    public static String runningSelinux() {
        return "permissive".equalsIgnoreCase(prop("ro.boot.selinux")) ? "permissive" : "enforcing";
    }
    /** This kernel is the one running (same variant tag and same SELinux flavour). */
    public boolean isRunning() {
        return kernel && id.equalsIgnoreCase(String.valueOf(runningKernelId())) && selinux.equals(runningSelinux());
    }
    /** Update available: ROM newer than installed, or the running kernel variant has a newer build. */
    public boolean isNewer() {
        if (recovery || manager) return false;   // installed recovery can't be read from Android; offered, never nagged
        if (!kernel) return versionCode > installedCode();
        return isRunning() && versionCode > runningKernelDate();
    }
    public String label() { return kernel || recovery || manager ? name + " " + version : "Ultimate ROM v" + version; }

    /** Installed ROM version from build.prop (ro.ur.versioncode / ro.ur.version). */
    public static String prop(String k) {
        try {
            // android.os.SystemProperties is hidden; read it by reflection (no process spawn)
            Class<?> sp = Class.forName("android.os.SystemProperties");
            String v = (String) sp.getMethod("get", String.class).invoke(null, k);
            return v == null ? "" : v.trim();
        } catch (Exception e) { return ""; }
    }
    public static int installedCode() {
        try { return Integer.parseInt(prop("ro.ur.versioncode")); } catch (Exception e) { return 0; }
    }

    public static String md5(File f, java.util.function.LongConsumer progress) throws Exception {
        MessageDigest d = MessageDigest.getInstance("MD5");
        byte[] b = new byte[1 << 20]; long done = 0;
        try (InputStream in = new FileInputStream(f)) {
            int n; while ((n = in.read(b)) > 0) { d.update(b, 0, n); done += n; if (progress != null) progress.accept(done); }
        }
        StringBuilder sb = new StringBuilder();
        for (byte x : d.digest()) sb.append(String.format("%02x", x));
        return sb.toString();
    }

    /** Run a command as root (SukiSU / KernelSU / APatch su). Returns exit code. */
    public static int su(String cmd) {
        try {
            Process p = Runtime.getRuntime().exec(new String[]{"su", "-c", cmd});
            return p.waitFor();
        } catch (Exception e) { return -1; }
    }

    /** Run a command as the app itself (no root). Returns exit code. */
    public static int sh(String cmd) {
        try { return Runtime.getRuntime().exec(new String[]{"sh", "-c", cmd}).waitFor(); } catch (Exception e) { return -1; }
    }

    /** First line a root command prints, or null when root is denied or the command fails. */
    public static String suOut(String cmd) {
        try {
            Process p = Runtime.getRuntime().exec(new String[]{"su", "-c", cmd});
            String line;
            try (BufferedReader r = new BufferedReader(new InputStreamReader(p.getInputStream()))) {
                line = r.readLine(); while (r.readLine() != null) { }
            }
            return p.waitFor() == 0 ? line : null;
        } catch (Exception e) { return null; }
    }

    static final String RECOVERY_PART = "/dev/block/platform/13520000.ufs/by-name/recovery";

    /** Is the recovery image inside this zip the one on the phone now?
     *  TRUE / FALSE, or null when it can't be told: no recovery.img in the zip (an add-on), or no root. */
    public static Boolean recoveryInstalled(File zip) {
        try (java.util.zip.ZipFile z = new java.util.zip.ZipFile(zip)) {
            java.util.zip.ZipEntry e = z.getEntry("recovery.img");
            if (e == null) return null;
            MessageDigest d = MessageDigest.getInstance("MD5");
            byte[] b = new byte[1 << 20]; long n = 0;
            try (InputStream in = z.getInputStream(e)) { int r; while ((r = in.read(b)) > 0) { d.update(b, 0, r); n += r; } }
            StringBuilder want = new StringBuilder();
            for (byte x : d.digest()) want.append(String.format("%02x", x));
            // the partition is larger than the image: compare only the image's length
            String got = suOut("[ -e " + RECOVERY_PART + " ] && head -c " + n + " " + RECOVERY_PART + " | md5sum");
            if (got == null || got.length() < 32) return null;
            return got.substring(0, 32).equalsIgnoreCase(want.toString());
        } catch (Exception ex) { return null; }
    }
}
