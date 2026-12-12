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

# live_have_xvnc : whether TigerVNC's Xvnc can be used (installing it if needed).
live_have_xvnc() {
  has_cmd Xvnc || apt_install tigervnc-standalone-server tigervnc-tools >/dev/null 2>&1 || true
  has_cmd Xvnc
}

# live_screen <WxH> : the screen size for a live session. Every pixel is drawn in software on
# the session's few CPUs and then sent over the visitor's link, so a large screen makes a game
# slow and the stream heavy: a raylib game drew 28-35 frames a second at 1920x1080 on 2 CPUs
# and 58-60 at 1280x720. A screen larger than LN_LIVE_MAX_SCREEN (default 1280x800) is scaled
# down to fit it, keeping its shape. Apps that size themselves to the screen draw smaller;
# a window that is still larger gets a larger screen from live_fit_screen. 0 turns this off.
live_screen() {
  local want="$1" max="${LN_LIVE_MAX_SCREEN:-1280x800}" w h mw mh
  w="${want%x*}"; h="${want#*x}"; mw="${max%x*}"; mh="${max#*x}"
  if [ "$max" = 0 ] || ! [[ "$w$h$mw$mh" =~ ^[0-9]+$ ]] || { [ "$w" -le "$mw" ] && [ "$h" -le "$mh" ]; }; then
    echo "$want"; return 0
  fi
  if [ $((w * mh)) -gt $((h * mw)) ]; then h=$((h * mw / w)); w=$mw; else w=$((w * mh / h)); h=$mh; fi
  echo "$((w / 2 * 2))x$((h / 2 * 2))"
}

# live_show_pointer : give the screen a mouse pointer. An X server shows none until an app sets
# one, and many never do (raylib, GLFW and SDL games keep the default), so visitors saw no
# pointer at all. This sets the default arrow, which such apps then show; apps that set
# their own pointer, or hide it, still do.
live_show_pointer() {
  has_cmd xsetroot || apt_install x11-xserver-utils >/dev/null 2>&1 || true
  xsetroot -cursor_name left_ptr 2>/dev/null || warn "Couldn't set the mouse pointer: visitors may not see it"
}

# live_fit_screen : with Xvnc, put the app's window in the corner and make the screen exactly its
# size, so visitors see the app and nothing around it (what x11vnc's -clip did). A window larger
# than the screen (live_screen may have made the screen smaller) gets a screen its size.
live_fit_screen() {
  [ "${LIVE_XVNC:-0}" = 1 ] && [ -n "${WIN:-}" ] || return 0
  local info w h out mode
  info="$(xwi -id "$WIN" 2>/dev/null)" || return 0
  w="$(awk '/^ *Width:/ {print $NF}' <<<"$info")"; w=$((w / 2 * 2))
  h="$(awk '/^ *Height:/ {print $NF}' <<<"$info")"; h=$((h / 2 * 2))
  [ "${w:-0}" -ge 200 ] && [ "${h:-0}" -ge 150 ] || return 0
  xdotool windowmove "$WIN" 0 0 2>/dev/null || true
  has_cmd xrandr || apt_install x11-xserver-utils >/dev/null 2>&1 || return 0
  out="$(xrandr 2>/dev/null | awk '/ connected/ {print $1; exit}')"
  mode="${w}x${h}"
  xrandr --newmode "$mode" 0 "$w" 0 0 0 "$h" 0 0 0 >/dev/null 2>&1 || true
  xrandr --addmode "$out" "$mode" >/dev/null 2>&1 || true
  if xrandr --output "$out" --mode "$mode" >/dev/null 2>&1; then
    SCREEN_W="$w"; SCREEN_H="$h"
  else
    warn "Couldn't fit the screen to the window"
  fi
}

# live_audio_start : a PulseAudio server with a silent "speaker" the app can play into. Its sound
# is captured and streamed by live_serve. Without PulseAudio the session simply has no sound.
LIVE_AUDIO=0
live_audio_start() {
  [ "${LN_LIVE_AUDIO:-1}" = 1 ] || return 0
  has_cmd pulseaudio || apt_install pulseaudio >/dev/null 2>&1 || true
  has_cmd pulseaudio || { warn "No PulseAudio: this session has no sound"; return 0; }
  export PULSE_RUNTIME_PATH="$LN_TMP/pulse" PULSE_SERVER="unix:$LN_TMP/pulse/native"
  mkdir -p "$PULSE_RUNTIME_PATH"
  pulseaudio --daemonize=yes --exit-idle-time=-1 --disallow-exit --disable-shm=yes -n \
    --load="module-native-protocol-unix auth-anonymous=1 socket=$LN_TMP/pulse/native" \
    --load="module-null-sink sink_name=live sink_properties=device.description=LiveNiro" \
    --load="module-always-sink" >"$LN_TMP/pulse.log" 2>&1 || { warn "PulseAudio didn't start: no sound"; return 0; }
  local _
  for _ in $(seq 1 20); do pactl info >/dev/null 2>&1 && break; sleep 0.25; done
  pactl set-default-sink live >/dev/null 2>&1 || true
  export SDL_AUDIODRIVER=pulseaudio   # SDL and SDL_mixer games (iGraphics, pygame, raylib …)
  LIVE_AUDIO=1
  info "Sound: on (a virtual sound card, streamed to the visitor)"
}

# live_serve : stream the display until LN_LIVE_TIMEOUT runs out, reopening the app if it quits.
live_serve() {
  local port="${LN_LIVE_PORT:-6080}" timeout="${LN_LIVE_TIMEOUT:-600}" web="" d ws end
  has_cmd x11vnc || apt_install x11vnc >/dev/null
  has_cmd websockify || apt_install websockify >/dev/null
  for d in /usr/share/novnc /usr/share/webapps/novnc; do [ -f "$d/vnc.html" ] && { web="$d"; break; }; done
  [ -n "$web" ] || { apt_install novnc >/dev/null; web=/usr/share/novnc; }

  local clip=() vnc=""
  if [ "${LIVE_XVNC:-0}" = 1 ]; then
    live_fit_screen   # Xvnc already serves the screen on 5900, behind the session password
  else
    # Show only the app's window (dialogs open over it), not the empty screen around it.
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
  fi
  # One web server for everything: noVNC plus LiveNiro's player page (live.html), and two
  # WebSocket channels chosen by token: the screen (VNC) and the sound (raw 16-bit PCM).
  local site="$LN_TMP/web" snd=""
  rm -rf "$site"; mkdir -p "$site"
  cp -rs "$web/." "$site/" 2>/dev/null || cp -r "$web/." "$site/"
  cp "$LN_HOME/live/live.html" "$site/live.html"
  printf 'vnc: localhost:5900\naudio: localhost:5901\n' >"$LN_TMP/tokens"
  if [ "$LIVE_AUDIO" = 1 ]; then
    has_cmd socat || apt_install socat >/dev/null 2>&1 || true
    # Each listener gets its own capture, started when it connects, so no stale sound piles up
    # while nobody listens. 24 kHz mono 16-bit: clear enough for games, 48 KB/s.
    socat TCP-LISTEN:5901,bind=127.0.0.1,reuseaddr,fork \
      EXEC:"parec -d live.monitor --format=s16le --rate=24000 --channels=1 --latency-msec=40" \
      >"$LN_TMP/audio.log" 2>&1 &
    snd=$!
  fi
  websockify --web "$site" --token-plugin TokenFile --token-source "$LN_TMP/tokens" "$port" \
    >"$LN_TMP/websockify.log" 2>&1 &
  ws=$!
  info "Live at http://localhost:$port/live.html?autoconnect=1&resize=scale for ${timeout}s"
  touch "$LN_TMP/live-ready"

  end=$((SECONDS + timeout))
  while [ "$SECONDS" -lt "$end" ]; do
    if ! kill -0 "$APP_PID" 2>/dev/null; then
      info "The app closed; opening it again"
      [ "${STACK_DRIVER:-0}" = 1 ] && rm -f "$LN_TMP/web-go"
      launch_app || { tail -n 20 "$APP_LOG" >&2; break; }
      live_fit_screen
      [ "${STACK_DRIVER:-0}" = 1 ] && touch "$LN_TMP/web-go"
    fi
    sleep 1
  done
  info "Live session over"
  [ -z "$vnc" ] || kill "$vnc" 2>/dev/null || true
  kill "$ws" 2>/dev/null || true
  [ -z "$snd" ] || kill "$snd" 2>/dev/null || true
  [ "$LIVE_AUDIO" = 0 ] || pulseaudio --kill 2>/dev/null || true
}
