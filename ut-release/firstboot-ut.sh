# --- Ultimate Touch additions (inserted into a50-firstboot.sh before the marker is written) ---
chmod 755 /userdata/ut-mic-route.sh 2>/dev/null || true
for u in ut-swlan0-off ut-mic-route ut-callaudiod; do
  ln -sf /etc/systemd/system/$u.service /etc/systemd/system/multi-user.target.wants/$u.service
done
ln -sf ../ut-mic-source.service "$H/.config/systemd/user/default.target.wants/ut-mic-source.service"
chown -R phablet:phablet "$H/.config/systemd"
# --- end Ultimate Touch ---
