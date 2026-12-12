package com.ultimaterom.updater;

import android.app.Activity;
import android.app.AlertDialog;
import android.os.Bundle;

/** "Reboot menu" launcher entry: shows the menu over whatever is on screen.
 *  Can be put on Side key > Double press > Open app. */
public class PowerMenuActivity extends Activity {
    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        AlertDialog d = PowerMenu.build(this);
        d.setOnDismissListener(x -> finish());
        d.show();
    }
}
