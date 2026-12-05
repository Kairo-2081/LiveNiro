# shellcheck shell=bash
# Rust apps and games (bevy, eframe/egui, iced, macroquad, ggez, slint, winit, minifb, sdl2 …),
# or a console program when no GUI crate is used. Web servers go to the web stack.

RUST_BIN=""
RUST_GUI='bevy|eframe|egui|iced|macroquad|ggez|slint|winit|minifb|sdl2|raylib|fltk|druid|piston_window|nannou|notan|fyrox|speedy2d|pixels|tetra|comfy|femtovg|glutin|glium|wgpu|gtk4?|relm4?'

stack_setup() {
  has_cmd cargo || die "Rust is not installed. Add 'dtolnay/rust-toolchain@stable' before LiveNiro."
  apt_install pkg-config build-essential
  if grep -qE "^\s*($RUST_GUI)\s*=" Cargo.toml; then
    # What winit, wgpu, bevy, egui and friends link against on Linux.
    apt_install libx11-dev libxcursor-dev libxrandr-dev libxi-dev libxkbcommon-dev libxkbcommon-x11-0 \
      libgl1-mesa-dev libgl1-mesa-dri libegl1 libudev-dev "libasound2-dev" libwayland-dev libfontconfig1-dev \
      libvulkan1 mesa-vulkan-drivers
    if grep -qE '^\s*sdl2\s*=' Cargo.toml; then apt_install libsdl2-dev; fi
    # The raylib crate compiles raylib itself with CMake and generates its bindings with bindgen.
    if grep -qE '^\s*raylib(-sys)?\s*=' Cargo.toml; then apt_install cmake clang libclang-dev libxinerama-dev; fi
    if grep -qE '^\s*gtk4?\s*=|relm' Cargo.toml; then apt_install libgtk-4-dev libgtk-3-dev; fi
  else
    # shellcheck disable=SC2034  # read by liveniro.sh
    STACK_TERMINAL=1
  fi
}

stack_build() {
  retry_network cargo build --release
  # The binary to run: the first [[bin]] target (or the package name), from cargo's own metadata.
  local meta name dir
  meta="$(cargo metadata --no-deps --format-version 1)"
  name="$(python3 -c 'import json,sys
m=json.load(sys.stdin)
root=m.get("resolve") and m["resolve"].get("root")
pk=[p for p in m["packages"] if p["manifest_path"].startswith(sys.argv[1])] or m["packages"]
for p in pk:
    for t in p["targets"]:
        if "bin" in t["kind"]:
            print(t["name"]); sys.exit()' "$PROJECT_DIR" <<<"$meta")"
  dir="$(python3 -c 'import json,sys; print(json.load(sys.stdin)["target_directory"])' <<<"$meta")"
  RUST_BIN="$dir/release/$name"
  [ -x "$RUST_BIN" ] || die "Built, but no binary was found at $RUST_BIN. Set 'run:'."
  info "Built $RUST_BIN"
}

stack_run_command() {
  # wgpu (bevy, iced, egui-wgpu) has no GPU on CI: use its OpenGL backend on Mesa's software renderer.
  echo "WGPU_BACKEND=gl WINIT_UNIX_BACKEND=x11 \"$RUST_BIN\""
}
