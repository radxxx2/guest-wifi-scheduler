#!/bin/sh
HOST="raw"".githubusercontent.com"
REPO="https://${HOST}/radxxx2/guest-wifi-scheduler/main"
DIR="/jffs/addons/guest-wifi-scheduler"

if [ "$1" = "uninstall" ]; then
    SLOT="$(grep -l "Guest Wifi Scheduler" /www/user/user*.asp 2>/dev/null | head -n1)"
    if [ -n "$SLOT" ]; then
        SLOT_BASE="$(basename "$SLOT")"
        [ -f /tmp/menuTree.js ] && sed -i "/$SLOT_BASE/d" /tmp/menuTree.js
        rm -f "$SLOT"
    fi
    for ID in $(cru l | awk '/#GWS_/ {gsub(/#/, "", $NF); print $NF}'); do
        cru d "$ID" 2>/dev/null
    done
    [ -f /jffs/scripts/services-start ] && sed -i '/guest-wifi-scheduler\.sh/d' /jffs/scripts/services-start
    [ -f /jffs/scripts/service-event ] && sed -i '/guest-wifi-scheduler\.sh/d' /jffs/scripts/service-event
    [ -f /jffs/addons/custom_settings.txt ] && sed -i '/^gws_rules /d' /jffs/addons/custom_settings.txt
    rm -rf "$DIR"
    echo "Uninstalled Guest Wifi Scheduler. Refresh the router WebUI."
    exit 0
fi
![Guest Wifi Scheduler timeline](images/screenshot.png)
mkdir -p "$DIR"
curl -fsSL "$REPO/guest-wifi-scheduler.sh" -o "$DIR/guest-wifi-scheduler.sh" || exit 1
curl -fsSL "$REPO/guest-wifi-scheduler.asp" -o "$DIR/guest-wifi-scheduler.asp" || exit 1
chmod +x "$DIR/guest-wifi-scheduler.sh"

for HOOK in /jffs/scripts/services-start /jffs/scripts/service-event; do
    [ -f "$HOOK" ] || printf '#!/bin/sh\n' > "$HOOK"
    chmod +x "$HOOK"
done

grep -q 'guest-wifi-scheduler.sh mount' /jffs/scripts/services-start || \
    echo "$DIR/guest-wifi-scheduler.sh mount" >> /jffs/scripts/services-start
grep -q 'guest-wifi-scheduler.sh service' /jffs/scripts/service-event || \
    echo "$DIR/guest-wifi-scheduler.sh service \"\$@\"" >> /jffs/scripts/service-event

"$DIR/guest-wifi-scheduler.sh" mount
echo "Installed Guest Wifi Scheduler under System Info -> Guest Wifi Scheduler."
