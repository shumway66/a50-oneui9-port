package com.ultimaterom.updater;

import android.app.AlertDialog;
import android.content.Context;
import android.os.Handler;
import android.os.Looper;
import android.widget.Toast;

/** Reboot menu shared by the quick settings tile and PowerMenuActivity. All actions need root. */
public final class PowerMenu {
    private PowerMenu() {}

    static final String[] LABELS = {
        "Restart", "Power off", "Restart to recovery", "Restart to download mode", "Restart SystemUI"
    };
    static final String[] CMDS = {
        "svc power reboot || reboot",
        "svc power shutdown || reboot -p",
        "reboot recovery",
        "reboot download",
        "pkill -f com.android.systemui || killall com.android.systemui"
    };

    /** Builds the menu dialog. Tapping an item runs it straight away (menu + item = two taps). */
    public static AlertDialog build(Context c) {
        return new AlertDialog.Builder(c, android.R.style.Theme_DeviceDefault_Dialog_Alert)
            .setTitle("Reboot menu")
            .setItems(LABELS, (d, which) -> run(c.getApplicationContext(), which))
            .setNegativeButton("Cancel", null)
            .create();
    }

    static void run(Context app, int which) {
        final String cmd = (which < 4 ? "sync; " : "") + CMDS[which];
        new Thread(() -> {
            if (Ota.su(cmd) != 0) new Handler(Looper.getMainLooper()).post(() ->
                Toast.makeText(app, "Root denied - allow Ultimate ROM in your root manager",
                    Toast.LENGTH_LONG).show());
        }).start();
    }
}
