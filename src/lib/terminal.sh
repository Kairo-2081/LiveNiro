# shellcheck shell=bash
# Console programs (menus, quizzes, text games) are recorded inside a terminal window.

# terminal_command <run command> : prints a command that runs it inside a styled xterm.
# The terminal stays open after the program ends, so the recording keeps its last output.
terminal_command() {
  local cmd="$1" script="$LN_TMP/terminal-run.sh" title
  apt_install xterm fonts-dejavu-core >/dev/null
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
  # 100x30 characters at 15 px is about 1000x620: readable once scaled into a README GIF.
  printf 'xterm -T %q -geometry 100x30 -fa %q -fs 15 -bg %q -fg %q -cr %q -b 18 +sb -xrm %q -e %q' \
    "$title" "DejaVu Sans Mono" "#100b1e" "#f5f3ff" "#ec4899" "XTerm*allowBoldFonts: true" "$script"
}
