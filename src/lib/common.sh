# shellcheck shell=bash
# Shared helpers: logging, GitHub Action plumbing, package installs.

in_actions() { [ "${GITHUB_ACTIONS:-}" = "true" ]; }

info() { echo "[liveniro] $*" >&2; }
warn() { if in_actions; then echo "::warning title=LiveNiro::$*" >&2; else echo "[liveniro] warning: $*" >&2; fi; }
die()  { if in_actions; then echo "::error title=LiveNiro::$*" >&2; else echo "[liveniro] error: $*" >&2; fi; exit 1; }

group()    { if in_actions; then echo "::group::$*"; else echo "== $*" >&2; fi; }
endgroup() { if in_actions; then echo "::endgroup::"; fi; }

set_output() {
  if [ -n "${GITHUB_OUTPUT:-}" ]; then echo "$1=$2" >>"$GITHUB_OUTPUT"; fi
}

summary() {
  if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then printf '%b\n' "$1" >>"$GITHUB_STEP_SUMMARY"; fi
}

has_cmd() { command -v "$1" >/dev/null 2>&1; }

sudo_if_needed() {
  if [ "$(id -u)" -eq 0 ]; then "$@"; else sudo "$@"; fi
}

# apt_install pkg... : installs whichever of the packages exist (names differ across Ubuntu releases,
# so "a|b" means: try a, fall back to b).
apt_install() {
  local want=() missing=() p alt found
  # Fresh containers (the Run live image, slim Docker images) ship with no package lists, and then
  # apt-cache only knows what is already installed: fetch the lists first, once per run.
  if [ -z "${LN_APT_LISTS_OK:-}" ]; then
    if ! compgen -G "/var/lib/apt/lists/*_Packages" >/dev/null; then
      info "Fetching the package lists"
      sudo_if_needed apt-get update -qq -o Acquire::Retries=3 >/dev/null 2>&1 || warn "apt-get update failed"
    fi
    export LN_APT_LISTS_OK=1
  fi
  for p in "$@"; do
    found=""
    for alt in ${p//|/ }; do
      if apt-cache show "$alt" >/dev/null 2>&1; then want+=("$alt"); found=1; break; fi
    done
    [ -n "$found" ] || missing+=("$p")
  done
  [ ${#missing[@]} -eq 0 ] || warn "Not available on this system, skipped: ${missing[*]}"
  [ ${#want[@]} -eq 0 ] && return 0
  info "Installing: ${want[*]}"
  local log="${LN_TMP:-/tmp}/apt.log"
  # Transient failures (a mirror hiccup, stale package lists, another apt holding the lock) are
  # common on CI: refresh the lists and try once more before giving up, and show apt's own error.
  if ! sudo_if_needed env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq -o Acquire::Retries=3 \
      -o DPkg::Lock::Timeout=120 "${want[@]}" >"$log" 2>&1; then
    warn "apt-get install failed; refreshing package lists and retrying once."
    sudo_if_needed apt-get update -qq -o Acquire::Retries=3 >/dev/null 2>&1 || true
    if ! sudo_if_needed env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq -o Acquire::Retries=3 \
        -o DPkg::Lock::Timeout=120 "${want[@]}" >"$log" 2>&1; then
      tail -n 20 "$log" >&2
      die "Could not install: ${want[*]}"
    fi
  fi
}

stop_app() {
  if [ -n "${APP_PID:-}" ]; then
    # The app was started with setsid, so it leads its own process group: stop the whole tree.
    kill -TERM -- "-$APP_PID" 2>/dev/null || true
    sleep 1
    kill -KILL -- "-$APP_PID" 2>/dev/null || true
  fi
}

# find_files <dir> <maxdepth> <name pattern>... : prints matches, skipping build and VCS folders.
find_files() {
  local dir="$1" depth="$2"; shift 2
  local expr=() first=1 n
  for n in "$@"; do
    if [ $first -eq 1 ]; then first=0; else expr+=(-o); fi
    expr+=(-name "$n")
  done
  find "$dir" -maxdepth "$depth" \
    \( -name .git -o -name node_modules -o -name build -o -name target -o -name .gradle -o -name venv -o -name .venv -o -name __pycache__ \) -prune -o \
    -type f \( "${expr[@]}" \) -print 2>/dev/null
}

# retry_network <cmd...> : run a command; if it fails with what looks like a network or rate-limit
# error (HTTP 429, 5xx from a package server, timeouts, resets, dropped HTTP/2 streams such as
# Go's checksum database answering "stream error ... INTERNAL_ERROR"), wait and try again.
# Other failures (compile errors, missing files) fail at once: retrying them only wastes time.
retry_network() {
  local attempt=1 max=3 delay="${LN_RETRY_DELAY:-20}" log rc
  log="$LN_TMP/retry.log"
  while :; do
    set +e
    "$@" 2>&1 | tee "$log"
    rc=${PIPESTATUS[0]}
    set -e
    [ "$rc" -eq 0 ] && return 0
    if [ "$attempt" -ge "$max" ] || ! grep -qiE \
      '429|too many requests|50[234] |bad gateway|service unavailable|gateway time-?out|timed? ?out|connection (reset|refused)|could not (get|head|resolve host)|temporary failure in name resolution|read error|unexpected end of file|unexpected EOF|stream error|INTERNAL_ERROR|TLS handshake|ReadTimeoutError|ConnectionError' \
      "$log"; then
      return "$rc"
    fi
    warn "Network or rate-limit error (attempt $attempt of $max); retrying in ${delay}s."
    sleep "$delay"
    attempt=$((attempt + 1))
    delay=$((delay * 3))
  done
}
