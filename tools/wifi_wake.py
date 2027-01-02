#!/usr/bin/env python3
"""Read the test kernel's table of packets that woke the phone over Wi-Fi, with names.  python3 tools/wifi_wake.py <file>"""
import sys

PORT = {5228: "Google push (FCM)", 5229: "Google push (FCM)", 5230: "Google push (FCM)", 443: "HTTPS (apps, Telegram)", 80: "HTTP",
        5222: "chat push (XMPP)", 53: "DNS answer", 67: "DHCP", 68: "DHCP", 123: "time (NTP)", 137: "Windows name lookup (NetBIOS)",
        138: "Windows browsing (NetBIOS)", 1900: "device discovery (SSDP)", 5353: "device discovery (mDNS)", 5355: "Windows name lookup (LLMNR)",
        3478: "call setup (STUN)", 4500: "Wi-Fi calling (IPsec)", 500: "Wi-Fi calling (IKE)", 8009: "Chromecast", 7000: "AirPlay"}
ICMP6 = {133: "router solicitation", 134: "router advertisement", 135: "neighbour solicitation (are you there?)", 136: "neighbour advertisement",
         143: "group report (MLD)", 130: "group query (MLD)", 128: "ping", 129: "ping reply"}
IGMP = {0x11: "group query (IGMP)", 0x16: "group report (IGMP)", 0x22: "group report (IGMP)", 0x17: "leave group (IGMP)"}
rows, head = [], ""
for line in open(sys.argv[1], errors="replace"):
    p = line.split()
    if line.startswith("total"):
        head = line.strip(); continue
    if len(p) < 7 or not p[0].isdigit():
        continue
    n, kind, dst = int(p[0]), p[1], p[2]
    f = dict(x.split("=", 1) for x in p[3:])
    et, proto, port, src = int(f["eth"], 16), int(f["proto"]), int(f["port"]), f["src"]
    if et == 0x0806:
        what = "ARP " + ("request (who has this address?)" if port == 1 else "reply")
    elif et == 0x0800:
        what = {6: "TCP ", 17: "UDP "}.get(proto, "")
        what = (what + PORT.get(port, "port %d" % port)) if what else {1: "ping / ICMP type %d" % port, 2: IGMP.get(port, "IGMP type %d" % port)}.get(proto, "IP protocol %d" % proto)
    elif et == 0x86DD:
        what = "IPv6 " + ({6: "TCP " + PORT.get(port, "port %d" % port), 17: "UDP " + PORT.get(port, "port %d" % port), 58: ICMP6.get(port, "ICMPv6 type %d" % port)}.get(proto, "protocol %d" % proto))
    else:
        what = "ethertype %04x" % et
    who = "to the phone" if kind == "uc" else ("to everyone" if kind == "bc" else "to group " + dst)
    frm = "from the internet" if src == "0.0.0.0" else ("from a local device" if src.startswith("254.128") else "from " + src)
    rows.append((n, what, who, frm))
tot = sum(r[0] for r in rows) or 1
print(" ", head)
for n, what, who, frm in sorted(rows, reverse=True)[:18]:
    print("  %5d  %4.1f%%  %-44s %-28s %s" % (n, 100.0 * n / tot, what, who, frm))
