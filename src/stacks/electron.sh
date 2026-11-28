# shellcheck shell=bash
# Electron desktop apps.

stack_setup() {
  has_cmd node || apt_install nodejs npm
  # Chromium's runtime libraries (package names changed in Ubuntu 24.04: "a|b" tries both).
  apt_install libnss3 "libatk-bridge2.0-0t64|libatk-bridge2.0-0" "libgtk-3-0t64|libgtk-3-0" libgbm1 \
    "libasound2t64|libasound2" libxss1 libdrm2 libxkbcommon0 libxcomposite1 libxdamage1 libxrandr2
  local pm=npm
  if [ -f pnpm-lock.yaml ]; then pm=pnpm; elif [ -f yarn.lock ]; then pm=yarn; fi
  [ "$pm" = npm ] || corepack enable >/dev/null 2>&1 || sudo_if_needed corepack enable
  info "Installing dependencies with $pm"
  case "$pm" in
    npm)  if [ -f package-lock.json ]; then retry_network npm ci --no-audit --no-fund || retry_network npm install --no-audit --no-fund
          else retry_network npm install --no-audit --no-fund; fi ;;
    *)    retry_network "$pm" install ;;
  esac
}

stack_build() {
  # Some apps compile TypeScript or bundle before Electron can start them.
  if node -e 'process.exit((require("./package.json").scripts||{}).build ? 0 : 1)'; then
    info "Running the build script"
    retry_network npm run build --if-present
  fi
}

stack_run_command() {
  # The sandbox needs kernel features CI containers often lack; the GPU process has no GPU.
  echo "ELECTRON_DISABLE_SANDBOX=1 npx electron . --no-sandbox --disable-gpu --disable-dev-shm-usage"
}
