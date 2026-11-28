# shellcheck shell=bash
# Godot games, run straight from the project (no export needed) with the official Linux build of the
# engine version the project was made with. Rendering uses OpenGL (Compatibility), which Mesa's
# software renderer supports; Forward+ and Mobile need Vulkan, which CI runners don't have.

GODOT_BIN=""
GODOT_DIR=""
GODOT_MAJOR=4

stack_setup() {
  local proj ver url zip cache="$HOME/.cache/liveniro/godot"
  proj="$(find_files . 2 project.godot | head -1)"
  GODOT_DIR="$(dirname "$proj")"
  if grep -q '^config_version=4' "$proj"; then GODOT_MAJOR=3; fi
  # Godot 4 lists its version in config/features, e.g. PackedStringArray("4.3", "GL Compatibility").
  ver="$(grep -m1 -oE 'config/features=PackedStringArray\("[0-9]+\.[0-9]+' "$proj" | grep -oE '[0-9]+\.[0-9]+$')"
  [ -n "$ver" ] || { [ "$GODOT_MAJOR" = 3 ] && ver=3.6 || ver=4.3; }
  info "Godot $ver project in $GODOT_DIR"
  apt_install unzip libgl1 libgl1-mesa-dri libxcursor1 libxinerama1 libxrandr2 libxi6 "libasound2t64|libasound2"
  if [ "$GODOT_MAJOR" = 3 ]; then zip="Godot_v${ver}-stable_x11.64.zip"; else zip="Godot_v${ver}-stable_linux.x86_64.zip"; fi
  url="https://github.com/godotengine/godot/releases/download/${ver}-stable/$zip"
  mkdir -p "$cache"
  if [ ! -f "$cache/$zip" ]; then
    info "Downloading $zip"
    retry_network curl -sSfL "$url" -o "$cache/$zip.part"
    mv "$cache/$zip.part" "$cache/$zip"
  fi
  rm -rf "$LN_TMP/godot"; mkdir -p "$LN_TMP/godot"
  unzip -q "$cache/$zip" -d "$LN_TMP/godot"
  GODOT_BIN="$(find "$LN_TMP/godot" -maxdepth 1 -type f -name 'Godot_v*' | head -1)"
  chmod +x "$GODOT_BIN"
}

stack_build() {
  # Import assets first: running a project that was never opened in the editor fails otherwise.
  info "Importing assets"
  if [ "$GODOT_MAJOR" = 3 ]; then
    timeout 300 "$GODOT_BIN" --path "$GODOT_DIR" --editor --quit --no-window >/dev/null 2>&1 || true
  else
    timeout 300 "$GODOT_BIN" --headless --path "$GODOT_DIR" --import >/dev/null 2>&1 || true
  fi
}

stack_run_command() {
  if [ "$GODOT_MAJOR" = 3 ]; then
    echo "\"$GODOT_BIN\" --path \"$GODOT_DIR\" --video-driver GLES3 --audio-driver Dummy"
  else
    echo "\"$GODOT_BIN\" --path \"$GODOT_DIR\" --rendering-driver opengl3 --rendering-method gl_compatibility --audio-driver Dummy"
  fi
}
