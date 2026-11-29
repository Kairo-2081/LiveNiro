# shellcheck shell=bash
# Tauri 2 desktop apps: a web frontend in a native window (WebKitGTK on Linux) with a Rust core.
# Built with the Tauri CLI from the project (@tauri-apps/cli) as a plain binary, no installer.
# Tauri 1 needs WebKitGTK 4.0, which current Ubuntu no longer ships.

TAURI_BIN=""
TAURI_PM=npm

stack_setup() {
  has_cmd cargo || die "Rust is not installed. Add 'dtolnay/rust-toolchain@stable' before LiveNiro."
  has_cmd node || apt_install nodejs npm
  # Tauri 2's Linux prerequisites.
  apt_install build-essential pkg-config file libwebkit2gtk-4.1-dev libxdo-dev libssl-dev \
    librsvg2-dev "libayatana-appindicator3-dev|libappindicator3-dev" libgl1-mesa-dri
  if [ -f package.json ]; then
    if [ -f pnpm-lock.yaml ]; then TAURI_PM=pnpm; elif [ -f yarn.lock ]; then TAURI_PM=yarn; elif [ -f bun.lockb ] || [ -f bun.lock ]; then TAURI_PM=bun; fi
    if [ "$TAURI_PM" = pnpm ] || [ "$TAURI_PM" = yarn ]; then corepack enable >/dev/null 2>&1 || sudo_if_needed corepack enable; fi
    if [ "$TAURI_PM" = bun ] && ! has_cmd bun; then retry_network npm install -g bun >/dev/null; fi
    info "Installing dependencies with $TAURI_PM"
    case "$TAURI_PM" in
      npm) if [ -f package-lock.json ]; then retry_network npm ci --no-audit --no-fund || retry_network npm install --no-audit --no-fund
           else retry_network npm install --no-audit --no-fund; fi ;;
      *)   retry_network "$TAURI_PM" install ;;
    esac
  fi
}

# The project's own Tauri CLI if it has one, else the Rust one (installed once).
tauri_cli() {
  if [ -x node_modules/.bin/tauri ]; then node_modules/.bin/tauri "$@"; return; fi
  if ! cargo tauri --version >/dev/null 2>&1; then
    info "Installing the Tauri CLI (cargo install tauri-cli)"
    retry_network cargo install tauri-cli --version '^2' --locked >/dev/null
  fi
  cargo tauri "$@"
}

stack_build() {
  # Runs the project's beforeBuildCommand (the frontend build), then compiles the app with the
  # frontend inside it. --no-bundle skips the .deb/.AppImage installers.
  retry_network tauri_cli build --no-bundle
  local conf name dir
  conf="$(find_files . 3 tauri.conf.json | head -1)"
  dir="$(dirname "$conf")"
  name="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1])).get("mainBinaryName") or "")' "$conf" 2>/dev/null)"
  if [ -z "$name" ]; then
    name="$(sed -nE '/^\[package\]/,/^\[/ s/^name\s*=\s*"([^"]+)".*/\1/p' "$dir/Cargo.toml" | head -1)"
  fi
  local target="$dir/target"
  [ -d "$target" ] || target="$(cd "$dir" && cargo metadata --no-deps --format-version 1 | python3 -c 'import json,sys; print(json.load(sys.stdin)["target_directory"])')"
  TAURI_BIN="$(cd "$target/release" && pwd)/$name"
  [ -x "$TAURI_BIN" ] || TAURI_BIN="$(find "$target/release" -maxdepth 1 -type f -executable ! -name '*.so' ! -name '*.d' | head -1)"
  [ -x "$TAURI_BIN" ] || die "Built, but no app binary was found in $target/release. Set 'run:'."
  info "Built $TAURI_BIN"
}

stack_run_command() {
  # WebKitGTK without a GPU: no accelerated compositing, no DMA-BUF renderer, Mesa's software GL.
  echo "WEBKIT_DISABLE_COMPOSITING_MODE=1 WEBKIT_DISABLE_DMABUF_RENDERER=1 LIBGL_ALWAYS_SOFTWARE=1 GDK_BACKEND=x11 \"$TAURI_BIN\""
}
