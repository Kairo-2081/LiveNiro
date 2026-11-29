#!/usr/bin/env bash
# Runs inside the live container: fetch the project, then start LiveNiro in live mode.
#   LIVE_REPO   owner/name to clone (or mount a project at /project instead)
#   LIVE_REF    branch or tag (default: the default branch)
#   LIVE_PATH   folder of the project inside the repo (default: as in the repo's workflow)
#   LN_LIVE_TIMEOUT  seconds the visitor gets once the app is up (default 600)
set -euo pipefail

# fetch_project: the project into /project. Each repo keeps a copy in its cache volume, shared
# by its sessions, so only the first visitor downloads the whole repo; later ones fetch just
# what changed. Sessions starting together wait for one download instead of each doing it.
fetch_project() {
  local url="https://github.com/$LIVE_REPO.git" cache="${LN_REPO_CACHE:-/root/.cache/liveniro}"
  local mirror="$cache/repo.git"
  mkdir -p "$cache" 2>/dev/null || true
  if [ -d "$cache" ] && (
       flock -w 600 9 || exit 1
       [ -d "$mirror" ] || git init -q --bare "$mirror"
       git -C "$mirror" fetch -q --depth 1 --no-tags "$url" "+${LIVE_REF:-HEAD}:refs/heads/live"
     ) 9>"$cache/lock" &&
     git clone -q --depth 1 --branch live "file://$mirror" /project; then
    return 0
  fi
  echo "[liveniro] The cached copy didn't work; downloading directly" >&2
  rm -rf /project
  git clone -q --depth 1 ${LIVE_REF:+--branch "$LIVE_REF"} "$url" /project
}

if [ -n "${LIVE_REPO:-}" ]; then
  echo "[liveniro] Cloning $LIVE_REPO"
  fetch_project
  export GITHUB_REPOSITORY="$LIVE_REPO"
fi
[ -d /project ] || { echo "[liveniro] No project: set LIVE_REPO or mount one at /project" >&2; exit 1; }
cd /project

# Use the same settings as the repo's LiveNiro workflow step (stack, run, setup, build …).
eval "$(python3 /opt/liveniro/live/settings.py /project "${LIVE_PATH:-}")"
[ -z "${LIVE_PATH:-}" ] || export LN_PATH="$LIVE_PATH"

export LN_LIVE=1 LN_README="" LN_SCREEN="${LN_SCREEN:-1280x800}"
exec bash /opt/liveniro/src/liveniro.sh
