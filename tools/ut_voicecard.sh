#!/bin/bash
# Try the PulseAudio voicecall card (speaker button) on a running UT phone.
#   bash tools/ut_voicecard.sh <ip>
IP=${1:?ip}; D=$(dirname "$0")/../callaudio/pulse
ssh root@$IP 'mount -o remount,rw / && mkdir -p /usr/share/pulseaudio/alsa-mixer/paths /usr/share/pulseaudio/alsa-mixer/profile-sets'
scp -q $D/output-earpiece.conf $D/output-speaker.conf root@$IP:/usr/share/pulseaudio/alsa-mixer/paths/
scp -q $D/ut-voicecall.conf root@$IP:/usr/share/pulseaudio/alsa-mixer/profile-sets/
ssh root@$IP 'sync; mount -o remount,ro / 2>/dev/null; su phablet -c "export XDG_RUNTIME_DIR=/run/user/32011; pactl unload-module module-alsa-card 2>/dev/null; pactl load-module module-alsa-card device_id=0 name=ut_voice card_name=ut_voicecall profile_set=ut-voicecall.conf tsched=0 && pactl set-default-sink sink.speaker && pactl info | grep -a \"Default Sink\"; pactl list cards | grep -aE \"Name:|Profiles:|voicecall|default:|output-|Active Profile\" ; pactl list sinks | grep -aA4 \"Ports:\""'
