# shellcheck shell=bash
# Input script player. One command per line; '#' starts a comment.
#   wait <seconds>          pause
#   click <x> <y> [button]  click at window-relative coordinates (button: 1 left, 3 right)
#   move <x> <y>            move the mouse
#   key <name>              press and release a key (xdotool names: space, Return, Left, ctrl+s, a ...)
#   hold <key> <seconds>    hold a key down
#   type <text>             type text
#   focus <title regex>     send the following keys to another window (a dialog or popup)
#   expect text=<text> [sec] wait up to <sec> (default 5) for <text> to appear on screen (OCR);
#                           fails the run on timeout
#   restart                 close the app and start it again (for screens with no way back)
#   sh <command>            run a shell command in the project folder (e.g. write a save file)
#
# In a tour ('scenes:'), a line starting with '## ' starts a new scene and names it.
#
# Globals used: WIN (recorded window), WX/WY (its position), PROJECT_DIR; set by liveniro.sh.

# run_action <line> <line number>
run_action() {
  local line="$1" n="$2" cmd a b c
  # Comments are "# text" at the start of a line or " # text" after a command; a '#' with no space
  # after it is content (type C#, a CSS selector) and is kept.
  line="$(sed -E 's/^[[:space:]]*#([[:space:]].*)?$//; s/[[:space:]]#[[:space:]].*$//; s/^[[:space:]]+//; s/[[:space:]]+$//' <<<"$line")"
  [ -z "$line" ] && return 0
  # 'expect' takes a free-form value (possibly quoted, with spaces), so it is
  # parsed on its own instead of the generic whitespace split below.
  if [[ "$line" =~ ^expect([[:space:]]+(.*))?$ ]]; then
    expect_command "${BASH_REMATCH[2]:-}" "$n"
    return $?
  fi
  read -r cmd a b c <<<"$line"
  case "$cmd" in
    wait)    sleep "${a:?line $n: wait needs seconds}" ;;
    move)    xdotool mousemove $((WX + a)) $((WY + b)) ;;
    click)   xdotool mousemove $((WX + a)) $((WY + b)) sleep 0.05 click "${c:-1}" ;;
    key)     xdotool key --clearmodifiers "$a" ;;
    hold)    xdotool keydown "$a"; sleep "${b:?line $n: hold needs seconds}"; xdotool keyup "$a" ;;
    type)    xdotool type --delay 60 "${line#type }" ;;
    focus)   focus_window "${line#focus }" || warn "Input script line $n: no window matches '${line#focus }'" ;;
    restart) restart_app || warn "Input script line $n: the app did not come back after restart" ;;
    sh)      (cd "$PROJECT_DIR" && bash -c "${line#sh }") || warn "Input script line $n: command failed: ${line#sh }" ;;
    *)       warn "Input script line $n: unknown command '$cmd' (ignored)" ;;
  esac
}

# expect_command <rest> <line number> : parse 'expect text=<text> [seconds]' and wait for it.
# The text may be quoted when it has spaces: expect text="Game Over" 10.
expect_parse() {
  local rest="$1"
  if [[ "$rest" =~ ^text=\"([^\"]*)\"([[:space:]]+([0-9]+(\.[0-9]+)?))?$ ]]; then
    EXPECT_WANT="${BASH_REMATCH[1]}"; EXPECT_TIMEOUT="${BASH_REMATCH[3]:-5}"
  elif [[ "$rest" =~ ^text=([^[:space:]]+)([[:space:]]+([0-9]+(\.[0-9]+)?))?$ ]]; then
    EXPECT_WANT="${BASH_REMATCH[1]}"; EXPECT_TIMEOUT="${BASH_REMATCH[3]:-5}"
  else
    return 1
  fi
  [ -n "$EXPECT_WANT" ]
}

# A typo must not quietly turn the check off: that is the failure 'expect' exists to catch.
expect_syntax_error() {
  die "Input script line $1: can't read 'expect${2:+ $2}'. Write it as: expect text=Dashboard, or expect text=\"Game Over\" 10"
}

expect_command() {
  local rest="$1" n="$2"
  expect_parse "$rest" || expect_syntax_error "$n" "$rest"
  expect_text "$EXPECT_WANT" "$EXPECT_TIMEOUT" "$n"
}

# expect_setup <script text> : install Tesseract before the app starts when the script uses
# 'expect', so the install never runs during the recording. expect_text keeps its own check as
# a fallback.
expect_setup() {
  grep -qE '^[[:space:]]*expect([[:space:]]|$)' <<<"$1" || return 0
  # Check every 'expect' line now, so a typo fails in seconds instead of after the build.
  local line n=0
  while IFS= read -r line || [ -n "$line" ]; do
    n=$((n + 1))
    line="$(sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//' <<<"$line")"
    if [[ "$line" =~ ^expect([[:space:]]+(.*))?$ ]]; then
      local rest="${BASH_REMATCH[2]:-}"   # expect_parse runs its own match, which resets BASH_REMATCH
      expect_parse "$rest" || expect_syntax_error "$n" "$rest"
    fi
  done <<<"$1"
  # Web apps read the page's own text (src/web/drive.mjs), so they need no OCR.
  [ "${STACK_DRIVER:-0}" = 1 ] && return 0
  command -v tesseract >/dev/null 2>&1 && return 0
  info "The input script uses 'expect': installing Tesseract (OCR)"
  apt_install tesseract-ocr
  command -v tesseract >/dev/null 2>&1 || die "'expect' needs Tesseract, which could not be installed"
}

# expect_text <text> <timeout> <line number> : wait up to <timeout>s for <text> to
# appear in the recorded window. Captures one frame of the window area and reads it
# with Tesseract, polling every half second; moves on as soon as the text appears.
# Fails the run (die) on timeout, reporting what was looked for and what was read.
expect_text() {
  local want="$1" timeout="$2" n="$3" frame="$LN_TMP/expect.png" read_text="" deadline now
  if ! command -v tesseract >/dev/null 2>&1; then
    apt_install tesseract-ocr
    command -v tesseract >/dev/null 2>&1 || die "Input script line $n: 'expect' needs tesseract, which could not be installed"
  fi
  deadline=$(awk -v t="$(date +%s.%N)" -v d="$timeout" 'BEGIN { printf "%.3f", t + d }')
  while :; do
    if ffmpeg -loglevel error -y -f x11grab -video_size "${WW}x${WH}" -i "${DISPLAY}+${WX},${WY}" \
        -frames:v 1 "$frame" </dev/null >/dev/null 2>&1; then
      # Tesseract misses small words at window resolution, so read a 2x upscale.
      ffmpeg -loglevel error -y -i "$frame" -vf scale=iw*2:ih*2 "$frame-2x.png" </dev/null >/dev/null 2>&1
      read_text="$(tesseract "$frame-2x.png" stdout --psm 11 2>/dev/null | tr '\n' ' ' | sed -E 's/[[:space:]]+/ /g; s/^ //; s/ $//')"
      if grep -qF -- "$want" <<<"$read_text"; then
        info "Input script line $n: saw \"$want\" on screen"
        return 0
      fi
    fi
    now="$(date +%s.%N)"
    awk -v now="$now" -v dl="$deadline" 'BEGIN { exit !(now >= dl) }' && break
    sleep 0.5
  done
  die "Input script line $n: expected \"$want\" on screen within $timeout s; read: \"$read_text\""
}

play_actions() {
  local script="$1" line n=0
  # Give the app keyboard focus. Without a window manager, focus follows the window we name.
  xdotool windowfocus "$WIN" 2>/dev/null || true
  while IFS= read -r line || [ -n "$line" ]; do
    n=$((n + 1))
    run_action "$line" "$n"
  done <<<"$script"
}

# play_scenes <script> <recording start, epoch seconds> : plays a tour and writes
# "$LN_TMP/scenes.tsv" with one line per scene: index, title, start, end (seconds into the recording).
# A scene's clock restarts after any 'restart' or 'sh' at its top, so relaunch time is cut from the clip.
play_scenes() {
  local script="$1" t0="$2" line n=0 idx=0 title="" start="" fresh=0 out="$LN_TMP/scenes.tsv"
  : >"$out"
  _now() { awk -v t0="$t0" -v t="$(date +%s.%N)" 'BEGIN { printf "%.2f", t - t0 }'; }
  _close_scene() { if [ -n "$title" ]; then printf '%s\t%s\t%s\t%s\n' "$idx" "$title" "$start" "$(_now)" >>"$out"; fi; }
  xdotool windowfocus "$WIN" 2>/dev/null || true
  while IFS= read -r line || [ -n "$line" ]; do
    n=$((n + 1))
    if [[ "$line" =~ ^[[:space:]]*##[[:space:]]+(.+)$ ]]; then
      _close_scene
      idx=$((idx + 1))
      title="$(sed 's/[[:space:]]*$//' <<<"${BASH_REMATCH[1]}")"
      start="$(_now)"; fresh=1
      info "Scene $idx: $title"
      continue
    fi
    run_action "$line" "$n"
    if [ "$fresh" -eq 1 ]; then
      if [[ "$line" =~ ^[[:space:]]*(restart|sh)([[:space:]]|$) ]]; then
        start="$(_now)"
      elif [[ ! "$line" =~ ^[[:space:]]*(#[[:space:]]|#$|$) ]]; then
        fresh=0
      fi
    fi
  done <<<"$script"
  sleep 0.8
  _close_scene
  [ "$idx" -gt 0 ] || die "The scenes script has no '## Title' lines."
}

# focus_window <title regex> : give keyboard focus to the newest visible window whose title matches.
# Needed for dialogs and popups: with no window manager, a new window does not get focus by itself.
focus_window() {
  local re="$1" id="" cand name
  for _ in $(seq 1 20); do
    while IFS=$'\t' read -r cand name; do
      if grep -qE -- "$re" <<<"$name"; then id="$cand"; fi
    done < <(list_windows)
    [ -n "$id" ] && break
    sleep 0.25
  done
  [ -n "$id" ] || return 1
  xdotool windowfocus "$id" 2>/dev/null || return 1
  info "Focused \"$(window_name "$id")\""
}
