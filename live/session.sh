#!/usr/bin/env bash
# Runs inside the live container: fetch the project, then start LiveNiro in live mode.
#   LIVE_REPO   owner/name to clone (or mount a project at /project instead)
#   LIVE_REF    branch or tag (default: the default branch)
#   LIVE_PATH   folder of the project inside the repo (default: as in the repo's workflow)
#   LN_LIVE_TIMEOUT  seconds the visitor gets once the app is up (default 600)
set -euo pipefail

if [ -n "${LIVE_REPO:-}" ]; then
  echo "[liveniro] Cloning $LIVE_REPO"
  git clone -q --depth 1 ${LIVE_REF:+--branch "$LIVE_REF"} "https://github.com/$LIVE_REPO.git" /project
  export GITHUB_REPOSITORY="$LIVE_REPO"
fi
[ -d /project ] || { echo "[liveniro] No project: set LIVE_REPO or mount one at /project" >&2; exit 1; }
cd /project

# Use the same settings as the repo's LiveNiro workflow step (stack, run, setup, build …).
eval "$(python3 /opt/liveniro/live/settings.py /project "${LIVE_PATH:-}")"
[ -z "${LIVE_PATH:-}" ] || export LN_PATH="$LIVE_PATH"

export LN_LIVE=1 LN_README="" LN_SCREEN="${LN_SCREEN:-1280x800}"
exec bash /opt/liveniro/src/liveniro.sh
