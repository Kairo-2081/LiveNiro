# shellcheck shell=bash
# Go apps and games (Ebitengine, Fyne, raylib-go, Gio, GLFW, Pixel, go-sdl2), or a console program
# when no GUI module is used. Web servers go to the web stack.

GO_BIN="$LN_TMP/go-app"
GO_GUI='hajimehoshi/ebiten|fyne\.io/fyne|gen2brain/raylib-go|gioui\.org|go-gl/glfw|faiface/pixel|gopxl/pixel|veandco/go-sdl2|therecipe/qt|gotk3'

stack_setup() {
  has_cmd go || die "Go is not installed. Add 'actions/setup-go' before LiveNiro."
  if grep -qE "$GO_GUI" go.mod; then
    # cgo graphics: OpenGL, X11 and ALSA headers (Ebitengine and Fyne need these on Linux).
    apt_install build-essential pkg-config libgl1-mesa-dev libgl1-mesa-dri libx11-dev libxcursor-dev libxrandr-dev \
      libxinerama-dev libxi-dev libxxf86vm-dev "libasound2-dev"
    if grep -q 'veandco/go-sdl2' go.mod; then apt_install libsdl2-dev libsdl2-image-dev libsdl2-mixer-dev libsdl2-ttf-dev; fi
    if grep -q 'gotk3' go.mod; then apt_install libgtk-3-dev; fi
    # raylib-go builds GLFW with Wayland as well as X11 support, which needs these headers.
    if grep -q 'gen2brain/raylib-go' go.mod; then apt_install libwayland-dev libxkbcommon-dev wayland-protocols; fi
  else
    # shellcheck disable=SC2034  # read by liveniro.sh
    STACK_TERMINAL=1
  fi
}

stack_build() {
  # The main package: the module root if it is one, otherwise the first cmd/<name>.
  local pkg=.
  if ! grep -qE '^package main' ./*.go 2>/dev/null; then
    pkg="$(find_files . 3 '*.go' | xargs -r grep -lE '^package main' 2>/dev/null | sort | head -1 | xargs -r dirname)"
    [ -n "$pkg" ] || die "No 'package main' found. Set 'run:'."
  fi
  info "Main package: $pkg"
  # Repos without go.sum (common in course projects) can't build until the checksums exist.
  [ -f go.sum ] || retry_network go mod tidy
  retry_network go build -o "$GO_BIN" "$pkg"
}

stack_run_command() { echo "\"$GO_BIN\""; }
