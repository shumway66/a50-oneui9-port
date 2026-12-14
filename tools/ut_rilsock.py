# Does rild keep our connection on @VND_Multiclient? (plain socket, no Android libraries)
#   ssh root@<ip> 'python3 - [uid]' < tools/ut_rilsock.py
import os, select, socket, sys, time

if len(sys.argv) > 1:
    os.setgroups([1005, 1001]); os.setgid(1005); os.setuid(int(sys.argv[1]))
print("pid %d uid %d cmdline %r" % (os.getpid(), os.getuid(), open("/proc/self/cmdline", "rb").read()[:70]))
s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
try:
    s.connect("\0VND_Multiclient")
    print("connect: ok")
except OSError as e:
    print("connect failed:", e); sys.exit()
time.sleep(1.5)
r, _, _ = select.select([s], [], [], 0)
if r:
    d = s.recv(64)
    print("rild CLOSED the connection" if not d else "rild sent %d bytes" % len(d))
else:
    print("rild KEPT the connection (accepted)")
