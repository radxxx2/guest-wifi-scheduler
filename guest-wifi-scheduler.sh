#!/bin/sh
source /usr/sbin/helper.sh

ADDON_DIR="/jffs/addons/guest-wifi-scheduler"
PAGE_SRC="$ADDON_DIR/guest-wifi-scheduler.asp"
SETTINGS="/jffs/addons/custom_settings.txt"
MANAGED="$ADDON_DIR/managed.list"

get_setting() {
    grep "^$1 " "$SETTINGS" 2>/dev/null | cut -d' ' -f2-
}

to_mins() {
    H=$(echo "$1" | cut -d: -f1 | sed 's/^0*//'); [ -z "$H" ] && H=0
    M=$(echo "$1" | cut -d: -f2 | sed 's/^0*//'); [ -z "$M" ] && M=0
    echo $((H * 60 + M))
}

day_matches() {
    DOW="$1"
    SPEC="$2"
    echo "$SPEC" | grep -q '-' && {
        A=$(echo "$SPEC" | cut -d- -f1)
        B=$(echo "$SPEC" | cut -d- -f2)
        [ "$DOW" -ge "$A" ] && [ "$DOW" -le "$B" ]
        return
    }
    [ "$DOW" = "$SPEC" ]
}

get_live_state() {
    BSS="$(wl -i "$1" bss 2>/dev/null | tr -d '\r\n ')"
    case "$BSS" in
        up) echo 1 ;;
        down) echo 0 ;;
        *) nvram get "${1}_bss_enabled" ;;
    esac
}

set_live_state() {
    IFACE="$1"
    STATE="$2"
    nvram set "${IFACE}_bss_enabled=$STATE"
    if [ "$STATE" = "1" ]; then
        wl -i "$IFACE" bss up 2>/dev/null
    else
        wl -i "$IFACE" bss down 2>/dev/null
    fi
}

toggle_iface() {
    IFACE="$1"
    STATE="$2"
    CUR="$(get_live_state "$IFACE")"
    [ "$CUR" = "$STATE" ] && [ "$(nvram get ${IFACE}_bss_enabled)" = "$STATE" ] && exit 0
    set_live_state "$IFACE" "$STATE"
    nvram commit
    logger -t "guest-wifi-scheduler" "Toggled $IFACE -> $STATE"
}
sync_now() {
    RAW="$1"
    DOW="$(date +%w)"
    NH=$(date +%H | sed 's/^0*//'); [ -z "$NH" ] && NH=0
    NM=$(date +%M | sed 's/^0*//'); [ -z "$NM" ] && NM=0
    NOW=$((NH * 60 + NM))
    CHANGED=0

    CUR_LIST="$(echo "$RAW" | tr ';' '\n' | cut -d, -f1 | grep -E '^wl[01]\.[1-3]$' | sort -u)"
    PREV_LIST=""
    [ -f "$MANAGED" ] && PREV_LIST="$(cat "$MANAGED")"
    CHECK_LIST="$(printf '%s\n%s\n' "$CUR_LIST" "$PREV_LIST" | grep -E '^wl[01]\.[1-3]$' | sort -u)"

    for IFACE in $CHECK_LIST; do
        HAS_ON=0; MATCH_ON=0; MATCH_OFF=0
        OLD_IFS="$IFS"
        IFS=";"
        for RULE in $RAW; do
            [ -z "$RULE" ] && continue
            IFS=","
            set -- $RULE
            R_IF="$1"; R_DAYS="$2"; R_ST="$3"; R_EN="$4"; R_MODE="$5"
            IFS=";"
            [ -z "$R_MODE" ] && R_MODE="off"
            [ "$R_IF" != "$IFACE" ] && continue
            [ "$R_MODE" = "on" ] && HAS_ON=1
            if day_matches "$DOW" "$R_DAYS"; then
                SM=$(to_mins "$R_ST")
                EM=$(to_mins "$R_EN")
                if [ "$NOW" -ge "$SM" ] && [ "$NOW" -lt "$EM" ]; then
                    [ "$R_MODE" = "on" ] && MATCH_ON=1 || MATCH_OFF=1
                fi
            fi
        done
        IFS="$OLD_IFS"

        if [ "$HAS_ON" = "1" ]; then
            DESIRED="$MATCH_ON"
            [ "$MATCH_OFF" = "1" ] && DESIRED=0
        else
            DESIRED=1
            [ "$MATCH_OFF" = "1" ] && DESIRED=0
        fi

        CUR="$(get_live_state "$IFACE")"
        if [ "$CUR" != "$DESIRED" ] || [ "$(nvram get ${IFACE}_bss_enabled)" != "$DESIRED" ]; then
            set_live_state "$IFACE" "$DESIRED"
            CHANGED=1
            logger -t "guest-wifi-scheduler" "Synced $IFACE -> $DESIRED"
        fi
    done

    printf '%s\n' "$CUR_LIST" | grep -E '^wl[01]\.[1-3]$' > "$MANAGED"
    [ "$CHANGED" = "1" ] && nvram commit
}

apply_cron() {
    for ID in $(cru l | awk '/#GWS_/ {gsub(/#/, "", $NF); print $NF}'); do
        cru d "$ID" 2>/dev/null
    done

    RAW="$(get_setting gws_rules)"
    IDX=0
    OLD_IFS="$IFS"
    IFS=";"
    for RULE in $RAW; do
        [ -z "$RULE" ] && continue
        IFS=","
        set -- $RULE
        IFACE="$1"; DAYS="$2"; START="$3"; END="$4"; MODE="$5"
        IFS=";"
        [ -z "$IFACE" ] || [ -z "$DAYS" ] || [ -z "$START" ] || [ -z "$END" ] && continue
        [ -z "$MODE" ] && MODE="off"

        SH=$(echo "$START" | cut -d: -f1 | sed 's/^0*//'); [ -z "$SH" ] && SH=0
        SM=$(echo "$START" | cut -d: -f2 | sed 's/^0*//'); [ -z "$SM" ] && SM=0
        EH=$(echo "$END" | cut -d: -f1 | sed 's/^0*//'); [ -z "$EH" ] && EH=0
        EM=$(echo "$END" | cut -d: -f2 | sed 's/^0*//'); [ -z "$EM" ] && EM=0

        if [ "$MODE" = "on" ]; then S_STATE=1; E_STATE=0; else S_STATE=0; E_STATE=1; fi
        IDX=$((IDX + 1))
        cru a "GWS_S_${IDX}" "$SM $SH * * $DAYS $ADDON_DIR/guest-wifi-scheduler.sh toggle $IFACE $S_STATE"
        if [ "$END" != "24:00" ]; then
            cru a "GWS_E_${IDX}" "$EM $EH * * $DAYS $ADDON_DIR/guest-wifi-scheduler.sh toggle $IFACE $E_STATE"
        fi
    done
    IFS="$OLD_IFS"
    logger -t "guest-wifi-scheduler" "Applied $IDX rule(s)"
    sync_now "$RAW"
}

mount_ui() {
    am_get_webui_page "$PAGE_SRC"
    if [ "$am_webui_page" = "none" ]; then
        logger -t "guest-wifi-scheduler" "No free userN.asp slot available"
        exit 1
    fi
    for OLD in /www/user/user*.asp; do
        [ -f "$OLD" ] || continue
        [ "$(basename "$OLD")" = "$am_webui_page" ] && continue
        grep -q "Guest Wifi Scheduler" "$OLD" && rm -f "$OLD"
    done
    cp "$PAGE_SRC" "/www/user/$am_webui_page"
    sed -i "s/guest-wifi-scheduler\.asp/$am_webui_page/g" "/www/user/$am_webui_page"
    [ ! -f /tmp/menuTree.js ] && cp /www/require/modules/menuTree.js /tmp/menuTree.js
    sed -i '/tabName: "Guest Wifi Scheduler"/d' /tmp/menuTree.js
    sed -i "/url: \"Tools_Sysinfo.asp\"/a {url: \"$am_webui_page\", tabName: \"Guest Wifi Scheduler\"}," /tmp/menuTree.js
    umount /www/require/modules/menuTree.js 2>/dev/null
    mount -o bind /tmp/menuTree.js /www/require/modules/menuTree.js
}

case "$1" in
    mount) mount_ui; apply_cron ;;
    toggle) toggle_iface "$2" "$3" ;;
    service) [ "$2" = "restart" ] && [ "$3" = "guestwifisched" ] && sleep 1 && apply_cron ;;
esac
