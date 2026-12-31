# shellcheck shell=bash
# Console programs (menus, quizzes, text games) are recorded inside a terminal window.

# terminal_command <run command> : prints a command that runs it inside a styled xterm.
# The terminal stays open after the program ends, so the recording keeps its last output.
terminal_command() {
  local cmd="$1" script="$LN_TMP/terminal-run.sh" title
  apt_install xterm fonts-dejavu-core >/dev/null
  # JetBrains Mono reads better in a GIF than DejaVu; DejaVu stays as the fallback if the package is missing.
  apt_install fonts-jetbrains-mono >/dev/null 2>&1 || true
  title="$(basename "$PROJECT_DIR")"
  {
    echo '#!/usr/bin/env bash'
    printf 'cd %q || exit 1\n' "$PROJECT_DIR"
    if [ "${LN_LIVE:-0}" = 1 ]; then
      # Live: let the visitor run it again. Only a line is read, so no shell is ever exposed.
      echo 'while true; do'
      printf '%s\n' "$cmd"
      # shellcheck disable=SC2016  # expanded when the generated script runs
      echo 'printf "\n\033[2m[program exited with code %s] Press Enter to run it again.\033[0m" "$?"; read -r _ || exit 0; clear'
      echo 'done'
    else
      printf '%s\n' "$cmd"
      # shellcheck disable=SC2016  # expanded when the generated script runs
      echo 'printf "\n\033[2m[program exited with code %s]\033[0m\n" "$?"'
      echo 'sleep 3600'
    fi
  } >"$script"
  chmod +x "$script"
  # 90x24 characters at 14 pt is about 1130x720 on the virtual screen: fewer, larger characters than
  # before, so the text stays legible once the GIF is scaled down to README width.
  # ASCII only in the exit line: xterm isn't always started in a UTF-8 locale, and '──' came out as 'ââ'.
  # Graphite background, soft white text and a blue cursor, with a matching 16-colour palette,
  # so programs that print in colour look designed rather than default.
  # Medium weight: Regular looked thin once the GIF is scaled down to README width.
  local font="JetBrains Mono:style=Medium"
  # Read the list into a variable first: 'fc-list | grep -q' fails under pipefail when grep exits early.
  local families
  families="$(fc-list : family 2>/dev/null || true)"
  [[ "$families" == *"JetBrains Mono"* ]] || font="DejaVu Sans Mono"
  local res=(
    "XTerm*allowBoldFonts: true" "XTerm*scaleHeight: 1.06" "XTerm*cursorColor: #8fa6ff"
    "XTerm*cursorBlink: true" "XTerm*cursorOnTime: 530" "XTerm*cursorOffTime: 530"
    "XTerm*color0: #1b1f27" "XTerm*color8: #4b5263" "XTerm*color1: #ff6b6b" "XTerm*color9: #ff8f8f"
    "XTerm*color2: #7ee787" "XTerm*color10: #a6f0ae" "XTerm*color3: #f2cc60" "XTerm*color11: #ffdf7e"
    "XTerm*color4: #6f8cff" "XTerm*color12: #9db0ff" "XTerm*color5: #c89bff" "XTerm*color13: #dcbcff"
    "XTerm*color6: #5ed3e6" "XTerm*color14: #8be6f2" "XTerm*color7: #c9ced8" "XTerm*color15: #ffffff"
  )
  local xrm="" r
  for r in "${res[@]}"; do xrm+=" -xrm $(printf '%q' "$r")"; done
  printf 'xterm -T %q -geometry 90x24 -fa %q -fs 14 -bg %q -fg %q -cr %q -b 26 +sb%s -e %q' \
    "$title" "$font" "#0b0d12" "#f3f4f7" "#8fa6ff" "$xrm" "$script"
}
