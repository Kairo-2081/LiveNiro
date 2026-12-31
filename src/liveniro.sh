#!/usr/bin/env bash
# LiveNiro: build a desktop project, run it on a virtual screen, record it.
# Works inside the GitHub Action and locally (see README, "Run it locally").
set -Eeuo pipefail
# Never exit silently: say which step stopped the run (set -E carries this into functions).
on_error() {
  local code=$? where="${BASH_SOURCE[1]:-liveniro.sh}"
  # set -E also fires this trap where errexit is off: inside $(...) (bash drops -e there) and
  # between `set +e` and `set -e`. A failure there does not stop the run (a lookup that finds
  # nothing, a retry), so reporting "Stopped at" would put a false error on a run that passes.
  case $- in *e*) ;; *) return 0 ;; esac
  where="${where##*/src/}"
  if [ "${GITHUB_ACTIONS:-}" = "true" ]; then
    echo "::error title=LiveNiro::Stopped at $where line $1 (exit $code): $2" >&2
  else
    echo "[liveniro] error: stopped at $where line $1 (exit $code): $2" >&2
  fi
}
trap 'on_error "$LINENO" "$BASH_COMMAND"' ERR

LN_HOME="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(pwd)"

: "${LN_PATH:=.}"
: "${LN_STACK:=auto}"
: "${LN_SETUP:=}"
: "${LN_BUILD:=}"
: "${LN_RUN:=}"
: "${LN_WINDOW:=}"
: "${LN_WAIT_TIMEOUT:=300}"
: "${LN_WARMUP:=2}"
: "${LN_DURATION:=12}"
: "${LN_ACTIONS:=}"
: "${LN_SCENES:=}"
: "${LN_SCENE_GIF_WIDTH:=560}"
: "${LN_MAX_TOUR:=600}"
: "${LN_TERMINAL:=auto}"
: "${LN_TERMINAL_FRAME:=true}"
: "${LN_WEB_PAGES:=6}"
: "${LN_SERVICES:=auto}"
: "${LN_SCREEN:=1600x900}"
: "${LN_FPS:=15}"
: "${LN_GIF_WIDTH:=800}"
: "${LN_OUTPUT_DIR:=.liveniro}"
: "${LN_NAME:=demo}"
LN_README="${LN_README-README.md}"   # empty means: leave the README alone

LN_TMP="${RUNNER_TEMP:-/tmp}/liveniro"
mkdir -p "$LN_TMP"
rm -f "$LN_TMP/live-ready"   # set by live mode once the stream is up
export LN_TMP

# shellcheck source=lib/common.sh
source "$LN_HOME/lib/common.sh"
source "$LN_HOME/lib/detect.sh"
source "$LN_HOME/lib/java.sh"
source "$LN_HOME/lib/terminal.sh"
source "$LN_HOME/lib/frame.sh"
source "$LN_HOME/lib/services.sh"
source "$LN_HOME/lib/display.sh"
source "$LN_HOME/lib/input.sh"
source "$LN_HOME/lib/record.sh"
source "$LN_HOME/lib/readme.sh"
source "$LN_HOME/lib/live.sh"

PROJECT_DIR="$(cd "$REPO_ROOT/$LN_PATH" && pwd)" || die "Project folder not found: $LN_PATH"
OUT_DIR="$REPO_ROOT/$LN_OUTPUT_DIR"
mkdir -p "$OUT_DIR"

# 1. Work out the stack
stack="$LN_STACK"
if [ "$stack" = "auto" ]; then
  stack="$(detect_stack "$PROJECT_DIR")"
  if [ -z "$stack" ]; then
    if [ -n "$LN_RUN" ]; then stack="custom"; else
      warn "$(explain_detection "$PROJECT_DIR")"
      die "Could not tell how to run this project. Set 'run:' (plus 'setup:' and 'build:' if needed) and LiveNiro records whatever window it opens; add 'terminal: true' for a console program. Detected automatically: iGraphics, JavaFX, Java Swing/AWT and console Java; pygame, tkinter, Qt, pyglet and console Python; C/C++ (CMake, Make, qmake, sources); Rust; Go; .NET; Electron; Tauri; Flutter desktop; Kotlin Compose Multiplatform; Godot; and web apps (Node, Django, Flask, FastAPI, Streamlit, Spring Boot, PHP, static sites)."
    fi
  fi
fi
[ -f "$LN_HOME/stacks/$stack.sh" ] || die "Unknown stack '$stack'. Supported: auto, igraphics, javafx, java, pygame, python, cpp, rust, go, dotnet, electron, tauri, flutter, kotlin, godot, web, compose, custom."
info "Stack: $stack"
set_output stack "$stack"
# shellcheck disable=SC1090
source "$LN_HOME/stacks/$stack.sh"

cd "$PROJECT_DIR"
trap 'services_stop' EXIT

# 2. Services the app needs (databases, caches), and a .env if the repo ships an example.
if [ "$stack" = web ] || [ "$stack" = compose ]; then env_from_example; fi
SERVICES="$LN_SERVICES"
if [ "$SERVICES" = auto ]; then
  # Compose projects start their own services; only web apps get them automatically.
  if [ "$stack" = web ]; then SERVICES="$(services_detect | paste -sd, -)"; else SERVICES=""; fi
fi
if [ -n "$SERVICES" ] && [ "$SERVICES" != none ]; then
  group "Services: $SERVICES"
  services_start "$SERVICES"
  endgroup
fi

# 3. Set up and build
group "Set up $stack"
stack_setup
expect_setup "$LN_ACTIONS"
expect_setup "$LN_SCENES"
if [ -n "$LN_SETUP" ]; then bash -euo pipefail -c "$LN_SETUP"; fi
endgroup

group "Build"
if [ -n "$LN_BUILD" ]; then bash -euo pipefail -c "$LN_BUILD"; else stack_build; fi
endgroup

# 4. Start the virtual screen and the app
# Live mode: a virtual sound card first, so the app finds it when it opens its audio.
if [ "${LN_LIVE:-0}" = 1 ]; then live_audio_start; fi
RUN_CMD="$LN_RUN"
[ -n "$RUN_CMD" ] || RUN_CMD="$(stack_run_command)"
[ -n "$RUN_CMD" ] || die "No run command. Set 'run:'."

# Console programs run inside a styled terminal window. Stacks set STACK_TERMINAL=1 when the
# project has no GUI; the 'terminal' input can force it either way.
case "$LN_TERMINAL" in
  true)  STACK_TERMINAL=1 ;;
  false) STACK_TERMINAL=0 ;;
esac
if [ "${STACK_TERMINAL:-0}" = 1 ]; then
  info "No GUI found: running it in a terminal window"
  RUN_CMD="$(terminal_command "$RUN_CMD")"
  set_output mode terminal
else
  set_output mode window
fi

# Driver mode (web apps): the app's own driver plays the script and marks scenes, so it needs
# the script before it starts.
if [ "${STACK_DRIVER:-0}" = 1 ]; then
  if [ "${LN_LIVE:-0}" = 1 ]; then : >"$LN_TMP/web-script.txt"; echo live >"$LN_TMP/web-script-kind"
  elif [ -n "$LN_SCENES" ]; then printf '%s' "$LN_SCENES" >"$LN_TMP/web-script.txt"; echo scenes >"$LN_TMP/web-script-kind"
  elif [ -n "$LN_ACTIONS" ]; then printf '%s' "$LN_ACTIONS" >"$LN_TMP/web-script.txt"; echo actions >"$LN_TMP/web-script-kind"
  else : >"$LN_TMP/web-script.txt"; echo auto >"$LN_TMP/web-script-kind"
  fi
  rm -f "$LN_TMP/web-go" "$LN_TMP/web-done" "$LN_TMP/web-failed" "$LN_TMP/web-marks.tsv"
fi

start_display "$LN_SCREEN"
APP_LOG="$LN_TMP/app.log"
: >"$APP_LOG"   # one log per run: earlier runs in the same job must not show up in this one's errors
trap 'stop_app; stop_display; services_stop' EXIT

# launch_app : start the app in its own process group and wait for its window (sets WIN).
launch_app() {
  info "Running: $RUN_CMD"
  setsid bash -c "$RUN_CMD" >>"$APP_LOG" 2>&1 &
  APP_PID=$!
  WIN="$(wait_for_window "$LN_WINDOW" "$LN_WAIT_TIMEOUT" "$APP_PID")" || return 1
  info "Found window $WIN: \"$(window_name "$WIN")\""
}

# restart_app : used by the 'restart' script command. The recorded area stays where it is;
# apps reopen at the same place, so the clip continues seamlessly.
restart_app() {
  stop_app
  launch_app || return 1
  sleep "$LN_WARMUP"
  xdotool windowfocus "$WIN" 2>/dev/null || true
}

launch_app || {
  warn "Last lines of the app's output:"
  tail -n 40 "$APP_LOG" >&2 || true
  die "The app did not open a window within ${LN_WAIT_TIMEOUT}s."
}
sleep "$LN_WARMUP"
# Re-read the geometry after warm-up: many apps resize once they finish loading.
read -r WX WY WW WH < <(window_box "$WIN")
export WIN WX WY WW WH

# Live mode (the "Run live" launcher): hand the app to a visitor instead of recording it.
if [ "${LN_LIVE:-0}" = 1 ]; then
  [ "${STACK_DRIVER:-0}" = 1 ] && touch "$LN_TMP/web-go"
  live_serve
  exit 0
fi

# 5. Record, playing the input script at the same time
RAW="$LN_TMP/raw.mp4"
script_text="$LN_ACTIONS"
[ -n "$LN_SCENES" ] && script_text="$LN_SCENES"
# Show the pointer only when the script uses the mouse; otherwise park it off the window.
if grep -qE '^\s*(click|move)\b' <<<"$script_text"; then LN_DRAW_MOUSE=1; else LN_DRAW_MOUSE=0; xdotool mousemove "$((SCREEN_W - 1))" "$((SCREEN_H - 1))" || true; fi
export LN_DRAW_MOUSE

TOUR=0
[ -n "$LN_SCENES" ] && TOUR=1

if [ "${STACK_DRIVER:-0}" = 1 ]; then
  LN_DRAW_MOUSE=0   # the driver draws its own pointer inside the page
  info "Recording ${WW}x${WH} at ${WX},${WY} while the driver plays"
  start_recording "$RAW" "$WX" "$WY" "$WW" "$WH" "$LN_FPS" "$LN_MAX_TOUR"
  t0="$(date +%s.%N)"
  touch "$LN_TMP/web-go"
  for _ in $(seq 1 $((LN_MAX_TOUR * 5))); do
    [ -f "$LN_TMP/web-done" ] && break
    if [ -f "$LN_TMP/web-failed" ]; then kill -INT "$REC_PID" 2>/dev/null || true; die "$(cat "$LN_TMP/web-failed")"; fi
    kill -0 "$APP_PID" 2>/dev/null || { tail -n 30 "$APP_LOG" >&2; die "The browser driver stopped unexpectedly."; }
    sleep 0.2
  done
  sleep 0.6
  stop_recording
  # Driver marks are "title<TAB>epoch start"; the done file holds the end time.
  awk -F'\t' -v t0="$t0" -v end="$(cat "$LN_TMP/web-done")" '
    { title[NR] = $1; start[NR] = $2 }
    END { for (i = 1; i <= NR; i++) {
            e = (i < NR) ? start[i + 1] : end
            s = start[i] - t0; if (s < 0) s = 0
            printf "%d\t%s\t%.2f\t%.2f\n", i, title[i], s, e - t0 } }
  ' "$LN_TMP/web-marks.tsv" >"$LN_TMP/scenes.tsv"
  [ "$(wc -l <"$LN_TMP/scenes.tsv")" -gt 1 ] && TOUR=1
  info "Driver recorded $(wc -l <"$LN_TMP/scenes.tsv") scene(s)"
elif [ "$TOUR" = 1 ]; then
  info "Recording a tour of ${WW}x${WH} at ${WX},${WY}"
  start_recording "$RAW" "$WX" "$WY" "$WW" "$WH" "$LN_FPS" "$LN_MAX_TOUR"
  t0="$(date +%s.%N)"
  play_scenes "$LN_SCENES" "$t0"
  stop_recording
else
  info "Recording ${WW}x${WH} at ${WX},${WY} for ${LN_DURATION}s"
  start_recording "$RAW" "$WX" "$WY" "$WW" "$WH" "$LN_FPS" "$LN_DURATION"
  if [ -n "$LN_ACTIONS" ]; then
    play_actions "$LN_ACTIONS" || warn "The input script stopped early."
  fi
  wait_recording
fi
# What was on screen at the end: useful to check that a scripted flow (login, menu) got where it should.
info "Windows open at the end: $(list_windows | cut -f2 | sed 's/^$/(untitled)/' | paste -sd ',' | sed 's/,/, /g')"

rel() { realpath --relative-to="$REPO_ROOT" "$1"; }

# 6. Encode the outputs
group "Encode"
# Console programs get an app-window frame (title bar, rounded corners, glow) unless switched off.
if [ "${STACK_TERMINAL:-0}" = 1 ] && [ "$LN_TERMINAL_FRAME" = true ]; then
  if frame_terminal "$RAW" "$LN_TMP/framed.mp4" "$(basename "$PROJECT_DIR")"; then RAW="$LN_TMP/framed.mp4"; fi
fi
if [ "$TOUR" = 1 ]; then
  MP4="$OUT_DIR/$LN_NAME-tour.mp4"
  encode_tour "$RAW" "$LN_TMP/scenes.tsv" "$OUT_DIR" "$LN_NAME" "$LN_SCENE_GIF_WIDTH" "$LN_FPS" "$MP4"
  GIF="$OUT_DIR/$(head -n1 "$LN_TMP/tour.tsv" | cut -f3)"
  POSTER="$OUT_DIR/$(head -n1 "$LN_TMP/tour.tsv" | cut -f4)"
  set_output scenes "$(wc -l <"$LN_TMP/tour.tsv")"
else
  GIF="$OUT_DIR/$LN_NAME.gif"
  MP4="$OUT_DIR/$LN_NAME.mp4"
  POSTER="$OUT_DIR/$LN_NAME.png"
  encode_outputs "$RAW" "$GIF" "$MP4" "$POSTER" "$LN_GIF_WIDTH" "$LN_FPS"
fi
endgroup

set_output gif "$(rel "$GIF")"
set_output mp4 "$(rel "$MP4")"
set_output poster "$(rel "$POSTER")"

# 7. Point the README at the GIF (or the tour gallery)
if [ -n "$LN_README" ] && [ -f "$REPO_ROOT/$LN_README" ]; then
  if [ "$TOUR" = 1 ]; then
    update_readme_tour "$REPO_ROOT/$LN_README" "$OUT_DIR" "$LN_TMP/tour.tsv" "$MP4"
  else
    update_readme "$REPO_ROOT/$LN_README" "$GIF" "$MP4"
  fi
fi

if [ "$TOUR" = 1 ]; then
  info "Done: $(wc -l <"$LN_TMP/tour.tsv") scenes ($(du -ch "$OUT_DIR/$LN_NAME"-[0-9][0-9]-*.gif | tail -1 | cut -f1) of GIFs), full tour $(rel "$MP4") ($(du -h "$MP4" | cut -f1))"
  summary "### LiveNiro tour\n\nStack: \`$stack\`\n\n$(awk -F'\t' '{ printf "%s. %s (%ss)\\n", $1, $2, $5 }' "$LN_TMP/tour.tsv")\nFull tour: \`$(rel "$MP4")\`"
else
  info "Done: $(rel "$GIF") ($(du -h "$GIF" | cut -f1)), $(rel "$MP4") ($(du -h "$MP4" | cut -f1))"
  summary "### LiveNiro demo\n\nStack: \`$stack\`\n\nGIF: \`$(rel "$GIF")\`, MP4: \`$(rel "$MP4")\`"
fi
