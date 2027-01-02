# shellcheck shell=bash
# Zero-config stack detection. Prints the stack name, or nothing if unknown.
# Order matters: the most specific signals come first, and "any source file with a main()"
# fallbacks (console programs) come last.

# Imports that mean "this Python project opens a window".
PY_GUI_IMPORTS='pygame|pyglet|arcade|tkinter|Tkinter|turtle|customtkinter|ttkbootstrap|PyQt5|PyQt6|PySide2|PySide6|kivy|dearpygui|wx|pyray|raylib'
# Python web frameworks.
PY_WEB='Flask\(__name__|=\s*FastAPI\(|^\s*import\s+(streamlit|gradio)(\s|$)|^\s*from\s+(streamlit|gradio)\s+import\s'
# Includes / CMake packages that mean "this C or C++ project opens a window".
CPP_GUI_MARKERS='SFML/|SDL2?/SDL\.h|<SDL\.h>|raylib\.h|raylib-cpp\.hpp|FetchContent_Declare\(\s*raylib|GLFW/glfw3\.h|GL/glut\.h|GL/freeglut|<Q[A-Z][A-Za-z]+>|QApplication|QtWidgets|gtk/gtk\.h|<wx/|find_package\(\s*(SFML|SDL2|raylib|glfw3|GLUT|OpenGL|Qt[56]|GTK|wxWidgets)'

has_main_c() { find_files "$1" 3 '*.c' '*.cc' '*.cpp' '*.cxx' | xargs -r grep -lE '^\s*(int|void)\s+main\s*\(' 2>/dev/null | head -1 | grep -q .; }

detect_stack() {
  local dir="$1" f

  # 1. Frameworks with an unmistakable marker file.
  if [ -n "$(find_files "$dir" 2 iGraphics.h | head -1)" ]; then echo igraphics; return; fi
  # Flutter, Tauri and Compose Multiplatform before the generic Node, Rust and Gradle rules they'd also match.
  if [ -f "$dir/pubspec.yaml" ] && grep -qE '^\s+sdk:\s*flutter' "$dir/pubspec.yaml"; then echo flutter; return; fi
  if [ -n "$(find_files "$dir" 3 tauri.conf.json tauri.conf.json5 | head -1)" ]; then echo tauri; return; fi
  if find_files "$dir" 3 build.gradle.kts build.gradle | xargs -r grep -lE 'compose\.desktop|org\.jetbrains\.compose\.desktop' 2>/dev/null | head -1 | grep -q .; then
    echo kotlin; return
  fi
  for f in build.gradle build.gradle.kts pom.xml; do
    if [ -f "$dir/$f" ] && grep -qiE 'openjfx|javafx' "$dir/$f"; then echo javafx; return; fi
  done
  if [ -n "$(find_files "$dir" 2 project.godot | head -1)" ]; then echo godot; return; fi
  if [ -f "$dir/package.json" ] && grep -qE '"electron"\s*:' "$dir/package.json"; then echo electron; return; fi

  # 2. Desktop GUIs in Java and Python.
  if find_files "$dir" 6 '*.java' | xargs -r grep -lE 'javax\.swing|java\.awt' 2>/dev/null | head -1 | grep -q .; then
    echo java; return
  fi
  for f in requirements.txt pyproject.toml setup.py Pipfile; do
    if [ -f "$dir/$f" ] && grep -qiE '(^|[^a-z-])pygame' "$dir/$f"; then echo pygame; return; fi
  done
  if find_files "$dir" 2 '*.py' | xargs -r grep -lE '^\s*(import|from)\s+pygame' 2>/dev/null | head -1 | grep -q .; then
    echo pygame; return
  fi
  if ! find_files "$dir" 3 '*.py' | xargs -r grep -lE "$PY_WEB" 2>/dev/null | head -1 | grep -q .; then
    for f in requirements.txt pyproject.toml setup.py Pipfile; do
      if [ -f "$dir/$f" ] && grep -qiE "$PY_GUI_IMPORTS" "$dir/$f"; then echo python; return; fi
    done
    if find_files "$dir" 2 '*.py' | xargs -r grep -lE "^\s*(import|from)\s+($PY_GUI_IMPORTS)" 2>/dev/null | head -1 | grep -q .; then
      echo python; return
    fi
  fi

  # 3. A Docker Compose project that builds the app itself and publishes a port: run it as its author does.
  for f in docker-compose.yml docker-compose.yaml compose.yml compose.yaml; do
    if [ -f "$dir/$f" ] && grep -qE '^\s+build:' "$dir/$f" && grep -qE '^\s+ports:' "$dir/$f"; then echo compose; return; fi
  done

  # 4. Rust, Go and .NET: a web server, a GUI, or a console program (each stack decides which).
  if [ -f "$dir/Cargo.toml" ]; then
    if grep -qE '^\s*(actix-web|axum|rocket|warp|poem|tide|salvo)\s*=' "$dir/Cargo.toml"; then echo web; else echo rust; fi
    return
  fi
  if [ -f "$dir/go.mod" ]; then
    if grep -qE 'gin-gonic|labstack/echo|gofiber|go-chi|gorilla/mux' "$dir/go.mod" \
      || find_files "$dir" 3 '*.go' | xargs -r grep -lE 'http\.ListenAndServe' 2>/dev/null | grep -q .; then echo web; else echo go; fi
    return
  fi
  f="$(find_files "$dir" 2 '*.csproj' | head -1)"
  if [ -n "$f" ]; then
    if grep -q 'Microsoft.NET.Sdk.Web' "$f"; then echo web; else echo dotnet; fi
    return
  fi

  # 5. Web apps with a server: Node, Python web frameworks, Spring Boot, PHP.
  if [ -f "$dir/package.json" ]; then echo web; return; fi
  if [ -n "$(find_files "$dir" 2 manage.py | head -1)" ]; then echo web; return; fi
  if find_files "$dir" 3 '*.py' | xargs -r grep -lE "$PY_WEB" 2>/dev/null | head -1 | grep -q .; then echo web; return; fi
  for f in pom.xml build.gradle build.gradle.kts; do
    if [ -f "$dir/$f" ] && grep -q 'spring-boot' "$dir/$f"; then echo web; return; fi
  done
  if [ -f "$dir/artisan" ] || [ -n "$(find_files "$dir" 2 index.php | head -1)" ]; then echo web; return; fi

  # 6. C / C++: a CMake, qmake or Make project, or sources that include a GUI library.
  if [ -f "$dir/CMakeLists.txt" ] || [ -n "$(find_files "$dir" 1 '*.pro' | head -1)" ]; then echo cpp; return; fi
  if { [ -f "$dir/Makefile" ] || [ -f "$dir/makefile" ] || [ -f "$dir/GNUmakefile" ]; } \
    && find_files "$dir" 3 '*.c' '*.cc' '*.cpp' '*.cxx' | head -1 | grep -q .; then echo cpp; return; fi
  if find_files "$dir" 3 '*.c' '*.cc' '*.cpp' '*.cxx' '*.h' '*.hpp' | xargs -r grep -lE "$CPP_GUI_MARKERS" 2>/dev/null | head -1 | grep -q .; then
    echo cpp; return
  fi

  # 7. A static website.
  for f in . docs public site www; do
    if [ -f "$dir/$f/index.html" ]; then echo web; return; fi
  done

  # 8. Console programs: any C/C++, Java or Python program with an entry point.
  if has_main_c "$dir"; then echo cpp; return; fi
  if find_files "$dir" 6 '*.java' | xargs -r grep -lE 'static\s+void\s+main\s*\(' 2>/dev/null | head -1 | grep -q .; then
    echo java; return
  fi
  if [ -f "$dir/main.py" ] || find_files "$dir" 2 '*.py' | xargs -r grep -lE '__main__|^\s*input\(' 2>/dev/null | head -1 | grep -q .; then
    echo python; return
  fi
}

# explain_detection <dir> : what LiveNiro saw, for the "could not tell" error.
explain_detection() {
  local dir="$1" exts
  exts="$(find_files "$dir" 4 '*.*' | sed -E 's/.*\.([A-Za-z0-9]+)$/\1/' | sort | uniq -c | sort -rn | head -6 \
    | awk '{ printf "%s%s ×%s", (NR > 1 ? ", " : ""), $2, $1 }')"
  echo "Files found: ${exts:-none}."
  local markers="" f
  for f in package.json Cargo.toml go.mod pom.xml build.gradle CMakeLists.txt Makefile requirements.txt pyproject.toml \
    project.godot manage.py Dockerfile docker-compose.yml compose.yaml index.html Gemfile mix.exs; do
    [ -e "$dir/$f" ] && markers+="${markers:+, }$f"
  done
  echo "Build/marker files: ${markers:-none}."
}
