#!/usr/bin/env python3
# Ultimate Touch A50: watch oFono calls and switch CP call audio on/off (ut-callaudio.py).
# Audio on while any call is dialing/alerting/active/held; off (and media routes restored) when none.
import os, signal, subprocess, time
import dbus

HAL = "/vendor/bin/hw/android.hardware.audio.service"
HELPER = "/userdata/ut-callaudio/ut-callaudio.py"
ON = {"dialing", "alerting", "active", "held"}
log = lambda *a: print("ut-callaudiod:", *a, flush=True)
bus = dbus.SystemBus()


def calls():
    """[(modem path, state)] for all calls on all modems."""
    out = []
    try:
        mgr = dbus.Interface(bus.get_object("org.ofono", "/"), "org.ofono.Manager")
        for path, props in mgr.GetModems():
            if "org.ofono.VoiceCallManager" not in props.get("Interfaces", []):
                continue
            vcm = dbus.Interface(bus.get_object("org.ofono", path), "org.ofono.VoiceCallManager")
            out += [(str(path), str(p.get("State", ""))) for _, p in vcm.GetCalls()]
    except dbus.DBusException:
        pass
    return out


def start(modem):
    slot = 1 if modem.endswith("_1") else 0
    rild = subprocess.run(["pidof", "rild"], capture_output=True, text=True).stdout.split()
    if not rild:
        log("rild not running"); return None
    cmd = ["nsenter", "-t", rild[-1], "-p", "--", "bash", "-c",
           'exec -a %s python3 %s handset wb %d' % (HAL, HELPER, slot)]
    log("call audio ON (slot %d)" % slot)
    return subprocess.Popen(cmd)


def stop(p):
    log("call audio OFF")
    p.send_signal(signal.SIGTERM)
    try:
        p.wait(5)
    except subprocess.TimeoutExpired:
        p.kill()
    # back to media routing: speaker (nespaces) + mic (ut-mic-route)
    for s in ("/userdata/halium-audio-route.sh", "/userdata/ut-mic-route.sh"):
        if os.path.exists(s):
            subprocess.run(["sh", s], capture_output=True)


proc = None
while True:
    c = calls()
    want = [m for m, s in c if s in ON]
    if want and proc is None:
        proc = start(want[0])
    elif not want and proc is not None:
        stop(proc); proc = None
    elif proc is not None and proc.poll() is not None:
        log("helper exited (%s), restarting" % proc.returncode); proc = None
    time.sleep(0.5)
