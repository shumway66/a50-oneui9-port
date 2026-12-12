package com.ultimaterom.updater;

import android.service.quicksettings.Tile;
import android.service.quicksettings.TileService;

/** Quick settings tile: reboot menu (restart, power off, recovery, download, SystemUI). Needs root.
 *  Class name kept so tiles users already added keep working. */
public class RecoveryTile extends TileService {
    @Override public void onStartListening() {
        Tile t = getQsTile();
        if (t != null) { t.setState(Tile.STATE_INACTIVE); t.setLabel("Reboot"); t.updateTile(); }
    }

    @Override public void onClick() {
        unlockAndRun(() -> showDialog(PowerMenu.build(this)));
    }
}
