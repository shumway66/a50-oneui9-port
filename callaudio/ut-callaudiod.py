#!/usr/bin/env python3
# Ultimate Touch A50: watch oFono calls and switch CP call audio on/off (ut-callaudio.py).
# Audio on while any call is dialing/alerting/active/held; off (and media routes restored) when none.
import os, signal, subprocess, time
import dbus

HAL = "/vendor/bin/hw/android.hardware.audio.service"
HELPER = "/userdata/ut-callaudio/ut-callaudio.py"
ON = {"active", "held"}   # not dialing/alerting: set up only once the call is connected (as in the clear manual test)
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
    # own process group: nsenter forks, so the helper is a grandchild - signal the whole group
    return subprocess.Popen(cmd, start_new_session=True)


def stop(p):
    log("call audio OFF")
    try:
        os.killpg(p.pid, signal.SIGTERM)
        p.wait(5)
    except (subprocess.TimeoutExpired, ProcessLookupError):
        try:
            os.killpg(p.pid, signal.SIGKILL)
        except ProcessLookupError:
            pass
    time.sleep(0.3)
    # back to media routing: speaker (nespaces) + mic (ut-mic-route)
    for s in ("/userdata/halium-audio-route.sh", "/userdata/ut-mic-route.sh"):
        if os.path.exists(s):
            subprocess.run(["sh", s], capture_output=True)


# leftovers from a previous daemon run would hold the voice PCMs
subprocess.run(["pkill", "-f", "ut-callaudio.py handset"], capture_output=True)
subprocess.run(["pkill", "-f", "ut-callaudio.py speaker"], capture_output=True)
DELAY = float(os.environ.get("UT_CALL_DELAY", "3"))
since = None
proc = None
while True:
    c = calls()
    want = [m for m, s in c if s in ON]
    if want and proc is None:
        # the manual test that was clear started a few seconds after answering: the modem finishes
        # setting up the call's voice codec (NB/WB) after "active"; start once it has settled
        since = since or time.time()
        if time.time() - since >= DELAY:
            proc = start(want[0])
    elif not want and proc is not None:
        stop(proc); proc = None
    if not want:
        since = None
    elif proc is not None and proc.poll() is not None:
        log("helper exited (%s), restarting" % proc.returncode); proc = None
    time.sleep(0.5)
