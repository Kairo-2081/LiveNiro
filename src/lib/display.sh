# shellcheck shell=bash
# Virtual screen (Xvfb) and window discovery.

# xwininfo in a UTF-8 locale: in the default C locale it cannot print titles with characters
# such as "·" or "é", and those windows then never match.
xwi() { LC_ALL=C.UTF-8 xwininfo "$@"; }

start_display() {
  local screen="$1" n
  for n in 99 98 97 96 95; do
    if [ ! -e "/tmp/.X11-unix/X$n" ] && [ ! -e "/tmp/.X$n-lock" ]; then break; fi
  done
  export DISPLAY=":$n"
  export LIVE_XVNC=0
  if [ "${LN_LIVE:-0}" = 1 ] && [ "${LN_LIVE_XVNC:-1}" = 1 ] && live_have_xvnc; then
    # Live mode: TigerVNC's Xvnc is the screen and the VNC server in one. It pushes frames as
    # they change instead of waiting for the viewer to ask (x11vnc does), so a slow round trip
    # no longer caps the frame rate: 22.8 vs 5.8 updates a second at 150 ms.
    local sec=(-SecurityTypes None)
    if [ -n "${LN_LIVE_PASSWORD:-}" ]; then
      printf '%s\n' "$LN_LIVE_PASSWORD" | vncpasswd -f >"$LN_TMP/vncpass" 2>/dev/null \
        || x11vnc -storepasswd "$LN_LIVE_PASSWORD" "$LN_TMP/vncpass" >/dev/null 2>&1
      chmod 600 "$LN_TMP/vncpass"
      sec=(-SecurityTypes VncAuth -PasswordFile "$LN_TMP/vncpass")
    fi
    local fit
    fit="$(live_screen "$screen")"
    [ "$fit" = "$screen" ] || info "Live screen $fit instead of $screen, so the app draws and streams faster"
    screen="$fit"
    Xvnc "$DISPLAY" -geometry "$screen" -depth 24 -rfbport 5900 -localhost -nolisten tcp \
      -AlwaysShared -AcceptSetDesktopSize=0 "${sec[@]}" >"$LN_TMP/xvfb.log" 2>&1 &
    export LIVE_XVNC=1
  else
    Xvfb "$DISPLAY" -screen 0 "${screen}x24" -nolisten tcp >"$LN_TMP/xvfb.log" 2>&1 &
  fi
  XVFB_PID=$!

  for _ in $(seq 1 60); do
    xdpyinfo >/dev/null 2>&1 && break
    kill -0 "$XVFB_PID" 2>/dev/null || { tail -5 "$LN_TMP/xvfb.log" >&2; die "The virtual screen crashed on start."; }
    sleep 0.5
  done
  xdpyinfo >/dev/null 2>&1 || die "The virtual screen did not start within 30s."
  [ "${LN_LIVE:-0}" != 1 ] || live_show_pointer
  SCREEN_W="${screen%x*}"; SCREEN_H="${screen#*x}"
  export SCREEN_W SCREEN_H
  # Software rendering: CI machines have no GPU.
  export LIBGL_ALWAYS_SOFTWARE=1
  # No sound card on CI: audio libraries must not fail.
  export SDL_AUDIODRIVER="${SDL_AUDIODRIVER:-dummy}"
  info "Virtual screen $DISPLAY at $screen"
}

stop_display() {
  if [ -n "${XVFB_PID:-}" ]; then kill "$XVFB_PID" 2>/dev/null || true; fi
}

# window_box <id> : prints "x y w h", clipped to the screen, with even width/height (needed by H.264).
window_box() {
  local info x y w h
  info="$(xwi -id "$1" 2>/dev/null)" || return 1
  x="$(awk '/Absolute upper-left X/ {print $NF}' <<<"$info")"
  y="$(awk '/Absolute upper-left Y/ {print $NF}' <<<"$info")"
  w="$(awk '/^ *Width:/ {print $NF}' <<<"$info")"
  h="$(awk '/^ *Height:/ {print $NF}' <<<"$info")"
  [ "$x" -lt 0 ] && { w=$((w + x)); x=0; }
  [ "$y" -lt 0 ] && { h=$((h + y)); y=0; }
  [ $((x + w)) -gt "$SCREEN_W" ] && w=$((SCREEN_W - x))
  [ $((y + h)) -gt "$SCREEN_H" ] && h=$((SCREEN_H - y))
  echo "$x $y $((w / 2 * 2)) $((h / 2 * 2))"
}

# list_windows : prints "id<TAB>name" for every mapped top-level window.
# Uses xwininfo rather than 'xdotool search', which misses some toolkits' windows
# (SDL, for one) when no window manager is running.
list_windows() {
  local id name
  xwi -root -children 2>/dev/null \
    | grep -oE '^\s+0x[0-9a-f]+ ("[^"]*"|\(has no name\))' \
    | while read -r id name; do
        if xwi -id "$id" 2>/dev/null | grep -q 'Map State: IsViewable'; then
          name="${name#\"}"; name="${name%\"}"
          printf '%s\t%s\n' "$id" "$name"
        fi
      done
}

# wait_for_window <title regex or ""> <timeout s> <app pid> : prints the id of the largest
# visible window (at least 100x100) whose title matches the regex.
wait_for_window() {
  local re="$1" timeout="$2" pid="$3" start best area id name w h a
  start=$(date +%s)
  while [ $(( $(date +%s) - start )) -lt "$timeout" ]; do
    if ! kill -0 "$pid" 2>/dev/null; then
      warn "The app exited before opening a window."
      return 1
    fi
    best=""; area=0
    while IFS=$'\t' read -r id name; do
      [ -n "$id" ] || continue
      if [ -n "$re" ] && ! grep -qE -- "$re" <<<"$name"; then continue; fi
      read -r _ _ w h < <(window_box "$id" || echo "0 0 0 0")
      if [ "${w:-0}" -ge 100 ] && [ "${h:-0}" -ge 100 ]; then
        a=$((w * h))
        if [ "$a" -gt "$area" ]; then area=$a; best=$id; fi
      fi
    done < <(list_windows)
    if [ -n "$best" ]; then echo "$best"; return 0; fi
    sleep 1
  done
  return 1
}

window_name() {
  xwi -id "$1" 2>/dev/null | sed -nE 's/^xwininfo: Window id: [^ ]+ "(.*)"$/\1/p'
}
