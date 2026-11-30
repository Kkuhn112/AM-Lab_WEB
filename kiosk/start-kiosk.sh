#!/usr/bin/env bash
# Launches the AM Lab display full-screen on a Raspberry Pi.
# Serves the site on localhost (3D .glb models can't load over file://)
# then opens Chromium in kiosk mode.
set -u
SITE_DIR="$(cd "$(dirname "$0")/.." && pwd)"
PORT="${AMLAB_PORT:-8080}"

# Local web server (only reachable from the Pi itself). It sends no-cache
# headers so a reload always shows the files git just pulled.
# Replace the old plain `http.server` (no cache headers) if it's still running.
pkill -f "http.server ${PORT} --bind 127.0.0.1" 2>/dev/null && sleep 0.5
if ! curl -fs "http://127.0.0.1:${PORT}/" >/dev/null 2>&1; then
  # Also re-reads the lab-hours calendar every 5 min (if connected) and logs
  # problems the page reports. Restarted automatically if it ever exits.
  LOG_DIR="$HOME/.cache/am-lab"; mkdir -p "$LOG_DIR"
  LOG="$LOG_DIR/display.log"
  # keep the log small: trim to the last ~1 MB when it passes 5 MB
  [ -f "$LOG" ] && [ "$(stat -c %s "$LOG")" -gt 5000000 ] && tail -c 1000000 "$LOG" > "$LOG.tmp" && mv "$LOG.tmp" "$LOG"
  (
    while true; do
      python3 -u "$SITE_DIR/run-local.py" --no-browser --port "$PORT" >>"$LOG" 2>&1
      echo "  server:   $(date '+%F %T') exited — restarting in 5 s" >>"$LOG"
      sleep 5
    done
  ) &
  for _ in $(seq 1 20); do curl -fs "http://127.0.0.1:${PORT}/" >/dev/null 2>&1 && break; sleep 0.5; done
fi

# Start from an empty browser cache so nothing stale survives a pull or reboot
rm -rf "$HOME/.cache/chromium/Default/Cache" "$HOME/.cache/chromium/Default/Code Cache" 2>/dev/null

# Keep the screen awake (X11; harmless elsewhere)
command -v xset >/dev/null && { xset s off; xset -dpms; xset s noblank; } 2>/dev/null

BROWSER="$(command -v chromium || command -v chromium-browser)"
PREFS="$HOME/.config/chromium/Default/Preferences"
# The nightly job (kiosk/restart-browser.sh) closes the browser after leaving
# this flag; then it is relaunched here, inside the same desktop session, so no
# login or password is involved. Closing the kiosk yourself (Alt+F4) leaves no
# flag, so it stays closed.
FLAG="$HOME/.cache/am-lab/restart-browser"
while true; do
  # Clear the "Chromium didn't shut down correctly" bubble after power loss
  [ -f "$PREFS" ] && sed -i 's/"exit_type":"Crashed"/"exit_type":"Normal"/; s/"exited_cleanly":false/"exited_cleanly":true/' "$PREFS"
  "$BROWSER" \
    --kiosk --noerrdialogs --disable-infobars --no-first-run \
    --disable-session-crashed-bubble --disable-translate \
    --check-for-update-interval=31536000 --autoplay-policy=no-user-gesture-required \
    --ozone-platform-hint=auto --enable-gpu-rasterization --ignore-gpu-blocklist \
    "http://127.0.0.1:${PORT}/index.html?mode=kiosk"
  if [ -f "$FLAG" ]; then
    rm -f "$FLAG"
    rm -rf "$HOME/.cache/chromium/Default/Cache" "$HOME/.cache/chromium/Default/Code Cache" 2>/dev/null
    echo "  browser:  $(date '+%F %T') nightly restart" >>"$HOME/.cache/am-lab/display.log"
    sleep 3
    continue
  fi
  break
done
