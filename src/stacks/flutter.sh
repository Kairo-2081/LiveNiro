# shellcheck shell=bash
# Flutter desktop apps, built for Linux. The Flutter SDK comes from the workflow
# ('subosito/flutter-action' before LiveNiro) or is downloaded once into the cache. A project
# without a linux/ folder gets one generated, the same way 'flutter create' would.

FLUTTER_BIN=""

stack_setup() {
  local sdk="$HOME/.cache/liveniro/flutter"
  # What 'flutter build linux' compiles against, and the GL drivers it draws with.
  apt_install clang cmake ninja-build pkg-config libgtk-3-dev liblzma-dev "libstdc++-14-dev|libstdc++-12-dev" \
    libgl1-mesa-dri libegl1 unzip xz-utils
  if ! has_cmd flutter; then
    if [ ! -x "$sdk/bin/flutter" ]; then
      info "Downloading the Flutter SDK (stable)"
      rm -rf "$sdk"
      retry_network git clone -q --depth 1 -b stable https://github.com/flutter/flutter.git "$sdk"
    fi
    export PATH="$sdk/bin:$PATH"
  fi
  export FLUTTER_SUPPRESS_ANALYTICS=true CI=true
  flutter --disable-analytics >/dev/null 2>&1 || true
  flutter config --no-cli-animations --enable-linux-desktop >/dev/null
  info "$(flutter --version 2>/dev/null | head -1)"
  if [ ! -d linux ]; then
    info "No linux/ folder: generating the Linux runner"
    flutter create --platforms=linux --project-name "$(flutter_name)" . >/dev/null
  fi
}

# The app's name from pubspec.yaml (also the binary's name unless linux/CMakeLists.txt changes it).
flutter_name() { sed -nE 's/^name:\s*([A-Za-z0-9_]+).*/\1/p' pubspec.yaml | head -1; }

stack_build() {
  retry_network flutter pub get
  flutter build linux --release
  local bundle=build/linux/x64/release/bundle name
  name="$(sed -nE 's/^set\(BINARY_NAME "([^"]+)"\).*/\1/p' linux/CMakeLists.txt 2>/dev/null | head -1)"
  FLUTTER_BIN="$PROJECT_DIR/$bundle/${name:-$(flutter_name)}"
  [ -x "$FLUTTER_BIN" ] || FLUTTER_BIN="$(find "$PROJECT_DIR/$bundle" -maxdepth 1 -type f -executable | head -1)"
  [ -x "$FLUTTER_BIN" ] || die "Built, but no app was found in $bundle. Set 'run:'."
  info "Built $FLUTTER_BIN"
}

stack_run_command() {
  # GTK on X11 with Mesa's software OpenGL: there is no GPU on CI.
  echo "GDK_BACKEND=x11 LIBGL_ALWAYS_SOFTWARE=1 \"$FLUTTER_BIN\""
}
