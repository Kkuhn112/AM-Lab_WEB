#!/usr/bin/env bash
# Nightly fresh start for the kiosk browser (run by cron at 4:30 AM; see
# setup-pi.sh). A browser left running for weeks slowly accumulates memory and
# GPU/video-decoder state; restarting it clears that. Only the browser restarts
# (start-kiosk.sh relaunches it in the running desktop session) — no reboot,
# no login, no password. The local web server keeps running.
mkdir -p "$HOME/.cache/am-lab"
touch "$HOME/.cache/am-lab/restart-browser"
pkill -f -- "--kiosk --noerrdialogs" || rm -f "$HOME/.cache/am-lab/restart-browser"
