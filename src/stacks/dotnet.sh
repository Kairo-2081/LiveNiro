# shellcheck shell=bash
# .NET apps: Avalonia, MonoGame, Raylib-cs, Silk.NET, OpenTK, Eto, GtkSharp, or a console program.
# WinForms and WPF only run on Windows. ASP.NET apps go to the web stack.

DOTNET_PROJ=""
DOTNET_GUI='Avalonia|MonoGame|Raylib-cs|Silk\.NET|OpenTK|Eto\.Forms|GtkSharp|Gtk4|SkiaSharp\.Views|Uno\.'

dotnet_need_sdk() {
  # TargetFramework net8.0 -> needs an 8.x SDK; install it next to the runner's if it is missing.
  local major
  major="$(grep -m1 -oE '<TargetFrameworks?>net[0-9]+' "$DOTNET_PROJ" | grep -oE '[0-9]+$')"
  [ -n "$major" ] || return 0
  if dotnet --list-sdks 2>/dev/null | grep -qE "^$major\."; then return 0; fi
  info "Installing the .NET $major SDK"
  retry_network curl -sSL https://dot.net/v1/dotnet-install.sh -o "$LN_TMP/dotnet-install.sh"
  bash "$LN_TMP/dotnet-install.sh" --channel "$major.0" --install-dir "$HOME/.dotnet" >/dev/null
  export DOTNET_ROOT="$HOME/.dotnet" PATH="$HOME/.dotnet:$PATH"
}

stack_setup() {
  has_cmd dotnet || die ".NET is not installed. Add 'actions/setup-dotnet' before LiveNiro."
  DOTNET_PROJ="$(find_files . 2 '*.csproj' '*.fsproj' | awk -F/ '{ print NF "\t" $0 }' | sort -n | head -1 | cut -f2)"
  [ -n "$DOTNET_PROJ" ] || die "No .csproj or .fsproj found."
  if grep -qE '<UseWindowsForms>true|<UseWPF>true|<UseWinUI>true' "$DOTNET_PROJ"; then
    die "This project uses WinForms, WPF or WinUI, which only run on Windows. LiveNiro records on Linux."
  fi
  info "Project: $DOTNET_PROJ"
  dotnet_need_sdk
  export DOTNET_CLI_TELEMETRY_OPTOUT=1 DOTNET_NOLOGO=1
  if grep -qE "$DOTNET_GUI" "$DOTNET_PROJ"; then
    apt_install libice6 libsm6 libfontconfig1 libx11-6 libxext6 libxrandr2 libxi6 libxcursor1 libgl1 libgl1-mesa-dri
  else
    # shellcheck disable=SC2034  # read by liveniro.sh
    STACK_TERMINAL=1
  fi
}

stack_build() { retry_network dotnet build -c Release "$DOTNET_PROJ" -v quiet -nologo; }

stack_run_command() { echo "dotnet run -c Release --no-build --project \"$DOTNET_PROJ\""; }
