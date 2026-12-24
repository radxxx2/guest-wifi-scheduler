# Guest Wifi Scheduler for Asuswrt-Merlin

Schedule repeating daily and weekday/weekend **offtime windows** for individual Guest Network SSIDs (`wl0.1`–`wl0.3` and `wl1.1`–`wl1.3`) from the router WebUI without shutting down your main 2.4 GHz or 5 GHz radios.

Tested on **ASUS RT-AX3000** running **Asuswrt-Merlin `3004.388.13`** in **Wireless Router** mode.
![Guest Wifi Scheduler timeline](images/screenshot.png)
## Prerequisites

1. **SSH** enabled on the router (**Administration > System**).
2. **Enable JFFS custom scripts and configs** set to **Yes** (**Administration > System**), then click **Apply**.
3. Leave each scheduled guest slot's built-in **Access time** set to **Limitless** under **Guest Network** so the one-shot countdown timer does not conflict.
4. Router **Time Zone** set accurately so cron triggers match local time.

## Install

Run over SSH:

```sh
curl -fsSL https://raw.githubusercontent.com/radxxx2/guest-wifi-scheduler/main/install.sh | sh
```

After installing, hard-refresh the router WebUI (`Ctrl+Shift+R`) and open **System Info > Guest Wifi Scheduler**.

## Usage

1. Pick a guest slot (`2.4 GHz Guest 1–3` or `5 GHz Guest 1–3`) from the **Guest Network** dropdown.
2. Click **`+`** to add an **Offtime Schedule** window (times when that guest SSID is turned **off**), choose start/end times or **All Day**, select days (`SUN`–`SAT`), and click **Finish**.
3. Use the list icon to inspect or delete individual rules, or **Clear all** to wipe rules for the selected slot.
4. Click **Apply** to save rules into `/jffs/addons/custom_settings.txt` (`gws_rules`), rebuild `#GWS_*` cron jobs (`cru`), and immediately sync the affected slot's state.

### Important limitation – no overnight schedules

The scheduler only supports windows where **Start Time is earlier than End Time on the same day**.

- ✅ Supported: `21:00 → 24:00`, `00:00 → 08:00`, `09:00 → 17:00`, All Day
- ❌ Not supported: `22:00 → 06:00` (crosses midnight)

This is intentional. Both the WebUI and the shell logic assume `start < end` within a single calendar day. If you need an overnight offtime, create two separate rules (e.g. `22:00 → 24:00` + `00:00 → 06:00`).

## How `managed.list` Works

To avoid accidentally enabling unused guest networks, `sync_now` tracks every guest interface currently or previously referenced in `gws_rules` inside `/jffs/addons/guest-wifi-scheduler/managed.list`:

- Guest slots that have never been given a rule are ignored on **Apply** and on reboot, leaving manual on/off states untouched.
- When you delete the **last** rule on a previously managed slot and click **Apply**, it remains in `managed.list` for that run so it turns back **on** automatically, then is removed from `managed.list`.

## Notes

- Applying a state change runs `service restart_wireless`, which briefly disconnects Wi-Fi clients for a few seconds at scheduled transition times (no restart runs if the slot is already in the target state).
- Back up your JFFS partition (**Administration > Restore/Save/Upload Setting**) before major firmware upgrades or factory resets.

## Uninstall

```sh
curl -fsSL https://raw.githubusercontent.com/radxxx2/guest-wifi-scheduler/main/install.sh | sh -s -- uninstall
```

This removes only the `Guest Wifi Scheduler` tab entry, its `userN.asp` slot, `#GWS_*` cron entries, `/jffs/addons/guest-wifi-scheduler`, `gws_rules`, and its lines in `services-start` and `service-event` without disturbing other Merlin addons.
