package com.ultimaterom.updater;

import android.app.Activity;
import android.app.AlertDialog;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.widget.Toast;

import java.io.BufferedReader;
import java.io.InputStreamReader;

/** Any 2G/3G/4G combination per SIM, via "cmd phone set-allowed-network-types-for-users" (root).
 *  Samsung's own Network mode menu only offers a fixed list. */
public class NetworkModeActivity extends Activity {
    // TelephonyManager network type bitmask: bit = NETWORK_TYPE_x - 1
    static final long G2 = (1L << 0) | (1L << 1) | (1L << 15);                              // GPRS, EDGE, GSM
    static final long G3 = (1L << 2) | (1L << 7) | (1L << 8) | (1L << 9) | (1L << 14);      // UMTS, HSDPA, HSUPA, HSPA, HSPA+
    static final long G4 = (1L << 12) | (1L << 18);                                         // LTE, LTE_CA
    static final String[] NAMES = {"2G/3G/4G (auto)", "3G/4G", "2G/4G", "4G only", "2G/3G", "3G only", "2G only"};
    static final long[] MASKS = {G2 | G3 | G4, G3 | G4, G2 | G4, G4, G2 | G3, G3, G2};

    private final Handler ui = new Handler(Looper.getMainLooper());

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        AlertDialog d = new AlertDialog.Builder(this, android.R.style.Theme_DeviceDefault_Dialog_Alert)
            .setTitle("Network mode - choose SIM")
            .setItems(new String[]{"SIM 1", "SIM 2"}, (x, slot) -> load(slot))
            .setNegativeButton("Cancel", null)
            .create();
        d.setOnCancelListener(x -> finish());
        d.setOnDismissListener(x -> { if (!showingNext) finish(); });
        d.show();
    }

    private boolean showingNext;

    private void load(int slot) {
        showingNext = true;
        new Thread(() -> {
            String cur = suOut("cmd phone get-allowed-network-types-for-users -s " + slot);
            ui.post(() -> pick(slot, cur));
        }).start();
    }

    private void pick(int slot, String cur) {
        if (cur == null) { toast("Root denied - allow Ultimate ROM in your root manager"); finish(); return; }
        if (cur.contains("No valid subscription")) { toast("No active SIM in slot " + (slot + 1)); finish(); return; }
        int checked = indexOf(parse(cur));
        new AlertDialog.Builder(this, android.R.style.Theme_DeviceDefault_Dialog_Alert)
            .setTitle("SIM " + (slot + 1) + " network mode")
            .setSingleChoiceItems(NAMES, checked, (d, which) -> { d.dismiss(); apply(slot, which); })
            .setNegativeButton("Cancel", null)
            .setOnDismissListener(x -> { if (!applying) finish(); })
            .show();
    }

    private boolean applying;

    private void apply(int slot, int which) {
        applying = true;
        new Thread(() -> {
            String bits = Long.toBinaryString(MASKS[which]);
            suOut("cmd phone set-allowed-network-types-for-users -s " + slot + " " + bits);
            String now = suOut("cmd phone get-allowed-network-types-for-users -s " + slot);
            boolean ok = now != null && parse(now) == MASKS[which];
            ui.post(() -> {
                toast(ok ? "SIM " + (slot + 1) + ": " + NAMES[which]
                         : "The modem did not accept " + NAMES[which] + " on SIM " + (slot + 1));
                finish();
            });
        }).start();
    }

    /** Parses "GPRS|EDGE|UMTS|..." into our 2G/3G/4G groups. */
    static long parse(String s) {
        long m = 0;
        for (String t : s.trim().split("\\|")) {
            switch (t.trim()) {
                case "GPRS": case "EDGE": case "GSM": m |= G2; break;
                case "UMTS": case "HSDPA": case "HSUPA": case "HSPA": case "HSPA+": m |= G3; break;
                case "LTE": case "LTE_CA": m |= G4; break;
                default: break;
            }
        }
        return m;
    }

    static int indexOf(long m) {
        for (int i = 0; i < MASKS.length; i++) if (MASKS[i] == m) return i;
        return -1;
    }

    static String suOut(String cmd) {
        try {
            Process p = Runtime.getRuntime().exec(new String[]{"su", "-c", cmd + " 2>&1"});
            StringBuilder sb = new StringBuilder();
            try (BufferedReader r = new BufferedReader(new InputStreamReader(p.getInputStream()))) {
                String l; while ((l = r.readLine()) != null) sb.append(l).append('\n');
            }
            return p.waitFor() == 0 || sb.length() > 0 ? sb.toString() : null;
        } catch (Exception e) { return null; }
    }

    private void toast(String s) { Toast.makeText(getApplicationContext(), s, Toast.LENGTH_LONG).show(); }
}
