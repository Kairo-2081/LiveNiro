# shellcheck shell=bash
# Live mode: instead of recording, the running app is streamed to a browser with x11vnc and
# noVNC, so a visitor can use it. Used by the "Run live" launcher (live/), never by the Action.

# live_link : the "Run it live" link for the README, when a launcher URL is configured.
live_link() {
  [ -n "${LN_LIVE_URL:-}" ] || return 0
  local url="${LN_LIVE_URL%/}/run?repo=${GITHUB_REPOSITORY:-}"
  [ "${LN_PATH:-.}" = "." ] || url+="&amp;path=${LN_PATH}"
  printf ' · <a href="%s"><b>▶ Run it live</b></a>' "$url"
}

# live_serve : stream the display until LN_LIVE_TIMEOUT runs out, reopening the app if it quits.
live_serve() {
  local port="${LN_LIVE_PORT:-6080}" timeout="${LN_LIVE_TIMEOUT:-600}" web="" d vnc ws end
  has_cmd x11vnc || apt_install x11vnc >/dev/null
  has_cmd websockify || apt_install websockify >/dev/null
  for d in /usr/share/novnc /usr/share/webapps/novnc; do [ -f "$d/vnc.html" ] && { web="$d"; break; }; done
  [ -n "$web" ] || { apt_install novnc >/dev/null; web=/usr/share/novnc; }

  # Show only the app's window (dialogs open over it), not the empty screen around it.
  local clip=()
  [ "${LN_LIVE_CLIP:-1}" = 1 ] && [ -n "${WW:-}" ] && clip=(-clip "${WW}x${WH}+${WX}+${WY}")
  # A per-session password from the launcher keeps port scanners out of someone else's session.
  local auth=(-nopw)
  if [ -n "${LN_LIVE_PASSWORD:-}" ]; then
    x11vnc -storepasswd "$LN_LIVE_PASSWORD" "$LN_TMP/vncpass" >/dev/null 2>&1
    auth=(-rfbauth "$LN_TMP/vncpass")
  fi
  # -repeat: x11vnc turns key auto-repeat off by default, so holding an arrow key moved a game
  # character one step only. With it on, a held key repeats as it does on a real keyboard.
  x11vnc -display "$DISPLAY" -rfbport 5900 -localhost -forever -shared -repeat "${auth[@]}" -quiet -noxdamage "${clip[@]}" \
    >"$LN_TMP/x11vnc.log" 2>&1 &
  vnc=$!
  websockify --web "$web" "$port" localhost:5900 >"$LN_TMP/websockify.log" 2>&1 &
  ws=$!
  info "Live at http://localhost:$port/vnc.html?autoconnect=1&resize=scale for ${timeout}s"
  touch "$LN_TMP/live-ready"

  end=$((SECONDS + timeout))
  while [ "$SECONDS" -lt "$end" ]; do
    if ! kill -0 "$APP_PID" 2>/dev/null; then
      info "The app closed; opening it again"
      [ "${STACK_DRIVER:-0}" = 1 ] && rm -f "$LN_TMP/web-go"
      launch_app || { tail -n 20 "$APP_LOG" >&2; break; }
      [ "${STACK_DRIVER:-0}" = 1 ] && touch "$LN_TMP/web-go"
    fi
    sleep 1
  done
  info "Live session over"
  kill "$vnc" "$ws" 2>/dev/null || true
}
