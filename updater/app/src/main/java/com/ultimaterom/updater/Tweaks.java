package com.ultimaterom.updater;

import android.content.Context;
import android.content.SharedPreferences;

/** Ultimate Settings: ROM tweaks applied with root, re-applied at every boot. */
public class Tweaks {
    public static final String[] ANIM = {"0.5x", "0.75x (default)", "1x (Samsung)"};
    public static final String[] ANIM_VAL = {"0.5", "0.75", "1.0"};
    public static final String[] CPU = {"Battery", "Balanced (default)", "Performance"};
    public static final String[] MEM = {"Battery", "Balanced (default)", "Multitask"};

    static SharedPreferences prefs(Context c) { return c.getSharedPreferences("tweaks", Context.MODE_PRIVATE); }

    static String animCmd(int i) {
        String v = ANIM_VAL[i];
        return "settings put global window_animation_scale " + v + "; settings put global transition_animation_scale " + v
             + "; settings put global animator_duration_scale " + v;
    }

    static String cpuCmd(int i) {
        String p4 = "/sys/devices/system/cpu/cpufreq/policy4", p0 = "/sys/devices/system/cpu/cpufreq/policy0";
        String base;
        switch (i) {
            case 0:  // Battery: cap big cores at 1.77 GHz, slower ramp-up
                base = "echo 1768000 > " + p4 + "/scaling_max_freq; echo 1040000 > " + p4 + "/scaling_min_freq; "
                     + "echo 8000 > " + p4 + "/energy_adaptive/up_rate_limit_us; echo 4000 > " + p0 + "/energy_adaptive/up_rate_limit_us"; break;
            case 2:  // Performance: full speed, fast ramp-up
                base = "echo 2314000 > " + p4 + "/scaling_max_freq; echo 1248000 > " + p4 + "/scaling_min_freq; "
                     + "echo 500 > " + p4 + "/energy_adaptive/up_rate_limit_us; echo 500 > " + p0 + "/energy_adaptive/up_rate_limit_us"; break;
            default: // Balanced = kernel defaults
                base = "echo 2314000 > " + p4 + "/scaling_max_freq; echo 1040000 > " + p4 + "/scaling_min_freq; "
                     + "echo 4000 > " + p4 + "/energy_adaptive/up_rate_limit_us; echo 4000 > " + p0 + "/energy_adaptive/up_rate_limit_us"; break;
        }
        return base + "; " + touchCmd(i);
    }

    static String w(String node, String val) { return "echo '" + val + "' > " + node + " 2>/dev/null; "; }

    /** Touch responsiveness: tune Samsung input_booster (big cluster + memory boost on touch).
     *  Stock A50 only boosts big cluster to 1.14 GHz with no memory boost; we raise both.
     *  Tied to the CPU profile so battery users keep stock, performance users get the max. */
    static String touchCmd(int i) {
        // "touch" itself is a folder: up to 1.4.1 the writes failed, and the app reported that as "Root denied"
        String t = "/sys/class/input_booster/touch/freq", m = "/sys/class/input_booster/multitouch/freq";
        switch (i) {
            case 0:  // Battery: restore stock A50 boost (no extra drain)
                return w(t, "1 1144000 806000 0 0 1 0") + w(t, "2 1144000 806000 0 0 1 0") + w(t, "3 936000 806000 0 0 1 0")
                     + w(m, "1 1144000 806000 0 0 1 0") + w(m, "2 936000 806000 0 0 1 0");
            case 2:  // Performance: max big cluster (2.31 GHz) + max memory (1.79 GHz) on touch
                return w(t, "1 2314000 1456000 1794000 0 1 0") + w(t, "2 2314000 1456000 1794000 0 1 0") + w(t, "3 1534000 1053000 1014000 0 1 0")
                     + w(m, "1 2314000 1456000 1794000 0 1 0") + w(m, "2 1534000 1053000 1014000 0 1 0");
            default: // Balanced: big cluster 1.79 GHz + memory 1.54 GHz on touch (snappy, light)
                return w(t, "1 1794000 806000 1539000 0 1 0") + w(t, "2 1794000 806000 1539000 0 1 0") + w(t, "3 1144000 806000 845000 0 1 0")
                     + w(m, "1 2002000 806000 1539000 0 1 0") + w(m, "2 1144000 806000 845000 0 1 0");
        }
    }

    static String memCmd(int i) {
        String vm = "/proc/sys/vm/";
        String sw, vfs;
        switch (i) {
            case 0:  sw = "60";  vfs = "100"; break;   // Battery: less zram work
            case 2:  sw = "150"; vfs = "60";  break;   // Multitask: keep more apps
            default: sw = "100"; vfs = "80";  break;   // Balanced (ROM default)
        }
        // /data/ur_vm is read by the ROM's boot memory script (ur_mem.sh), which runs
        // 10 s after boot and would otherwise put its own values back over this choice.
        return "echo " + sw + " > " + vm + "swappiness; echo " + vfs + " > " + vm + "vfs_cache_pressure; "
             + "echo '" + sw + " " + vfs + "' > /data/ur_vm";
    }

    static String allCmds(Context c) {
        SharedPreferences p = prefs(c);
        StringBuilder sb = new StringBuilder();
        if (p.contains("cpu")) sb.append(cpuCmd(p.getInt("cpu", 1))).append("; ");
        if (p.contains("mem")) sb.append(memCmd(p.getInt("mem", 1))).append("; ");
        return sb.toString();   // animation is a saved setting, no need to re-apply at boot
    }

    /** Called from BootReceiver: re-apply CPU/memory profiles (kernel values reset on reboot). */
    static void applyAtBoot(Context c) {
        String cmd = allCmds(c);
        if (!cmd.isEmpty()) new Thread(() -> Ota.su(cmd)).start();
    }
}
