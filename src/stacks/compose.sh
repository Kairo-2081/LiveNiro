# shellcheck shell=bash
# Apps run with Docker Compose: when the repo's compose file builds the app itself and publishes a
# port, LiveNiro runs it the way its author does (`docker compose up --build`), with every service in
# the file, then records it in Chrome like any web app. This covers stacks LiveNiro doesn't know
# natively (Rails, Phoenix, Laravel Sail, anything with a Dockerfile).

# The browser driver, port discovery and run script come from the web stack.
# shellcheck source=web.sh
source "$LN_HOME/stacks/web.sh"

COMPOSE_FILE=""

stack_setup() {
  has_cmd docker || die "Docker isn't available, so this Docker Compose project can't be started."
  local f
  for f in docker-compose.yml docker-compose.yaml compose.yml compose.yaml; do
    [ -f "$f" ] && { COMPOSE_FILE="$f"; break; }
  done
  [ -n "$COMPOSE_FILE" ] || die "No docker-compose.yml found."
  info "Docker Compose project: $COMPOSE_FILE"
  web_driver_setup
  env_from_example
  # Published host ports, the app's (the service with build:) first; the driver tries them in order.
  local cfg
  cfg="$(docker compose -p liveniro -f "$COMPOSE_FILE" config --format json)" || die "docker compose config failed: is $COMPOSE_FILE valid?"
  WEB_PORTS="$(python3 -c '
import json, sys
c = json.load(sys.stdin)
out = []
for build_first in (True, False):
    for name, s in (c.get("services") or {}).items():
        if bool(s.get("build")) != build_first:
            continue
        for p in s.get("ports") or []:
            pub = p.get("published") if isinstance(p, dict) else None
            if pub and str(pub) not in out:
                out.append(str(pub))
print(" ".join(out))' <<<"$cfg")"
  [ -n "$WEB_PORTS" ] || die "The compose file publishes no ports, so there's nothing to open in a browser."
  info "Published ports: $WEB_PORTS"
  export LN_COMPOSE_DIR="$PROJECT_DIR"
  # shellcheck disable=SC2034  # read by the web stack's run command
  WEB_SERVER="exec docker compose -p liveniro -f $COMPOSE_FILE up --no-build"
}

stack_build() {
  # Build images and pull the rest up front, so the build isn't counted against wait-timeout.
  retry_network docker compose -p liveniro -f "$COMPOSE_FILE" pull --ignore-buildable --quiet
  retry_network docker compose -p liveniro -f "$COMPOSE_FILE" build
}
