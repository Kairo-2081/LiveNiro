<div align="center">

<img src="./.github/assets/readme/liveniro-logo.png" alt="LiveNiro" width="96" />

# LiveNiro

**Your project, running in its README.**

A GitHub Action that builds your game, desktop app, web app or console program,
runs it on a virtual screen, plays it with a short input script (or tours it on
its own), and puts a GIF of the real thing at the top of your README. On every
push. No server, no hosting bill. And if you want visitors to play it, not just
watch it, [Run live](#run-live) opens it in their browser.

**[Website](https://kairo-2081.github.io/LiveNiro/)** · [Use it](https://kairo-2081.github.io/LiveNiro/use.html) · [Contribute](https://kairo-2081.github.io/LiveNiro/contribute.html)

[![Self-test](https://github.com/Kairo-2081/LiveNiro/actions/workflows/self-test.yml/badge.svg)](https://github.com/Kairo-2081/LiveNiro/actions/workflows/self-test.yml)
[![Version](https://img.shields.io/github/v/tag/Kairo-2081/LiveNiro?sort=semver&label=version&color=7c3aed)](https://github.com/Kairo-2081/LiveNiro/tags)
[![License: MIT](https://img.shields.io/badge/license-MIT-green.svg)](./LICENSE)
![Runs on](https://img.shields.io/badge/runs%20on-GitHub%20Actions-2088ff?logo=githubactions&logoColor=white)
![Stacks](https://img.shields.io/badge/zero--config-C%2FC%2B%2B%20%7C%20Java%20%7C%20Kotlin%20%7C%20Python%20%7C%20Rust%20%7C%20Go%20%7C%20.NET%20%7C%20Flutter%20%7C%20Tauri%20%7C%20Web%20%7C%20Godot-db2777)
![Written in](https://img.shields.io/badge/written%20in-Bash-4eaa25?logo=gnubash&logoColor=white)

[Quick start](#quick-start) ·
[Showcase](#showcase) ·
[Examples](./examples) ·
[Request a stack](https://github.com/Kairo-2081/LiveNiro/issues/new?template=stack.yml) ·
[Contribute](#contributing)

<img src="./docs/media/hero.gif" alt="Four projects recorded by LiveNiro on GitHub runners: a C++ OpenGL game being played, a website clicking through its own pages, a console C program answering a typed menu, and a Qt desktop app with a task being typed and added" width="860" />

<sub>A game, a website, a console program and a desktop app: each one detected, built, run and played by LiveNiro on a headless Linux runner, with no human and no config.</sub>

</div>

<div align="center">

[At a glance](#at-a-glance) · [Will it work?](#will-it-work-for-my-project) · [Showcase](#showcase) · [Found by LiveNiro](#found-by-liveniro) ·
[Quick start](#quick-start) · [How it works](#how-it-works) · [Stacks](#supported-stacks) ·
[Input scripts](#input-scripts) · [Web apps](#web-apps) · [Console programs](#console-programs) · [Tours](#tours-every-screen-every-level) · [Run live](#run-live) · [Options](#options) · [Recipes](#recipes) ·
[Engineering](#engineering) · [Benchmarks](#benchmarks) · [Targets](#target-benchmarks) · [Status](#project-status-and-roadmap) · [Contributing](#contributing)

</div>

Every CS student has projects like these: the game from the first-year graphics
course, the JavaFX library system from the OOP lab, the console menu from the
first programming assignment, the web app that was never deployed. They're the
most interesting things on their GitHub, and nobody ever sees them run.
Recruiters don't clone a repo, install a toolchain, run `npm install` or
double-click a `.bat` file, so the project lives and dies as two screenshots.

LiveNiro makes the README show the project actually running, whatever it is,
and re-records it every time you push, so the demo never goes stale.

## At a glance

| | |
| --- | --- |
| **One file to add** | A short workflow file. No Dockerfile, no config file, no account anywhere. |
| **Zero-config stacks** | C and C++ (CMake, Make, qmake or plain sources with SFML, SDL2, raylib, GLFW, GLUT, Qt, GTK, wxWidgets, OpenCV), Java (JavaFX, Swing, AWT), Python (pygame, tkinter, Qt, pyglet, arcade, raylib, matplotlib), Rust, Go, .NET, Electron, Tauri, Flutter, Kotlin Compose, Godot and iGraphics are detected, built and started automatically. |
| **Web apps** | Node (Vite, Next, React, Vue, Svelte, Angular, Astro, Express), Django, Flask, FastAPI, Streamlit, Gradio, Spring Boot, Laravel, PHP, Go/Rust/ASP.NET servers and static sites: the server is started, its port found, and the site recorded in Chrome, with an automatic tour of its pages if you write no script. |
| **Databases included** | Postgres, MySQL, MariaDB, MongoDB and Redis are started when the app needs them, with `DATABASE_URL` and friends set; Docker Compose projects run exactly as their author runs them. |
| **Console programs** | A C, C++, Python, Java, Rust, Go or .NET program with no GUI runs in a styled terminal window, and the script types its input: menus, quizzes and text games record too. |
| **Anything else** | Any app that opens a window on Linux, with your own `setup`, `build` and `run` commands, and a clear report of what LiveNiro found when it can't tell. |
| **It plays, not just opens** | An input script clicks, types, holds keys and switches to dialogs while it records. |
| **Whole-app tours** | Split one run into named scenes (menu, every page, every level): a GIF per scene in a README gallery, plus a full MP4 with chapters. |
| **Outputs** | A palette-optimised GIF for the README, a sharp MP4, and a poster PNG, all in `.liveniro/`. |
| **Run live** | A self-hosted launcher lets visitors use the app in their browser: one container per visitor, only your repos, with seat and time limits, sound, a lighter stream for phones, and HTTPS from one setting. |
| **Stays current** | Runs on every push and rewrites only its own block in your README. |
| **Fast after the first run** | Gradle, Maven and pip downloads are cached; rate-limited downloads are retried. |
| **Verified** | Every change is tested in CI: 2 real projects, 26 small apps (one per stack, plus raylib from C, CMake, Python, Rust and Go; databases and Compose included; each checked for a non-blank recording) and real Run live sessions through the launcher, over HTTPS too. |

## Will it work for my project?

| You built … | LiveNiro … | You add |
| --- | --- | --- |
| A **game** (iGraphics, SFML, SDL2, raylib, pygame, Godot, Rust, Go …) | builds it, opens its window, and plays it with your keys | a few lines of `hold Right 2` / `key Up` so it does more than sit on the menu |
| A **desktop app** (JavaFX, Swing, Qt, tkinter, Electron, Tauri, Flutter, Compose, .NET …) | builds it and records its window, dialogs included | optional clicks and typing (`click`, `type`, `focus` for dialogs) |
| A **website or web app** (React, Vite, Next, Django, Flask, Spring Boot, PHP, plain HTML …) | starts the server and any database it needs (Postgres, MySQL, MongoDB, Redis), finds its port, and clicks through every page on its own | nothing; or a script with selectors like `click text=Sign in` |
| A **Docker Compose** project (Rails, Phoenix, Laravel Sail, anything with a Dockerfile) | runs `docker compose up` with every service in the file and records the published port | nothing |
| A **console program** (C, C++, Python, Java, Rust, Go, .NET) | runs it in a terminal window | the answers to its prompts: `type 2`, `key Return` |
| Something else that runs on Linux | asks you how to start it, listing what it found | `run:` (and `setup:` / `build:` if needed) |

It won't work for programs that only build on Windows (WinForms, WPF, Windows-only
iGraphics templates), or apps that need a paid or external service (Stripe, a hosted
API with a secret key) to show anything; pass those keys as secrets in `env:`.

## Showcase

Real projects, recorded by the same action you'd add to yours. The two at the top can also
be played in your browser through [Run live](#run-live), served from the author's own PC:
![Run live status](https://img.shields.io/website?url=https%3A%2F%2Fdesktop-k2o54k0.tail3a969c.ts.net%2Fhealthz&label=Run%20live&up_message=online&down_message=offline&up_color=16a34a&down_color=6b7280)

<table>
<tr>
<td width="50%" valign="top">

**Bounce Classic** · C++ · iGraphics / OpenGL

<img src="./docs/media/bounce-classic.gif" alt="Bounce Classic gameplay recorded by LiveNiro" width="100%" />

**New game** → roll, jump and collect rings in level 1 of 80.
[Repo](https://github.com/Kairo-2081/Bounce-Classic) · [workflow](https://github.com/Kairo-2081/Bounce-Classic/blob/main/.github/workflows/liveniro.yml) · [**▶ Play it live**](https://desktop-k2o54k0.tail3a969c.ts.net/run?repo=Kairo-2081/Bounce-Classic)

</td>
<td width="50%" valign="top">

**BookVerse** · Java 21 · JavaFX / Gradle

<img src="./docs/media/bookverse-javafx.gif" alt="BookVerse library manager recorded by LiveNiro: the welcome screen, Try the demo library, then the dashboard, inventory and members" width="100%" />

Welcome screen → **Try the demo library** → dashboard → inventory → members.
[Repo](https://github.com/Kairo-2081/LibraryManager) · [workflow](https://github.com/Kairo-2081/LibraryManager/blob/master/.github/workflows/liveniro.yml) · [**▶ Run it live**](https://desktop-k2o54k0.tail3a969c.ts.net/run?repo=Kairo-2081/LibraryManager)

</td>
</tr>
<tr>
<td width="50%" valign="top">

**Bouncer** · Python · pygame

<img src="./docs/media/pygame-bouncer.gif" alt="A small pygame game recorded by LiveNiro, with the paddle steered by an input script" width="100%" />

The paddle is steered by `hold Left` / `hold Right`.
[Source](./test/fixtures/pygame-bouncer)

</td>
<td width="50%" valign="top">

**Your project here**

Add the workflow from [Quick start](#quick-start), push, and open a PR adding
your GIF to this table.

Stack LiveNiro doesn't recognise yet?
[Open an issue](https://github.com/Kairo-2081/LiveNiro/issues/new?template=stack.yml) with a link:
it becomes the next detector.

</td>
</tr>
</table>


### More stacks, zero config

Each of these is a small project in [`test/fixtures`](./test/fixtures), recorded by
the self-test on every change with no `build:` or `run:` given: LiveNiro finds the
build system, installs the libraries and starts the app by itself.

<table>
<tr>
<td width="33%" align="center"><img src="./docs/media/stacks/sfml-cmake.gif" alt="SFML orbits demo recorded by LiveNiro" width="100%"><br><img src="./docs/media/logos/sfml.svg" width="16" height="16" alt=""> <b>C++ · SFML · CMake</b><br><sub>arrow keys steer the ship</sub></td>
<td width="33%" align="center"><img src="./docs/media/stacks/sdl2-make.gif" alt="SDL2 falling blocks demo recorded by LiveNiro" width="100%"><br><img src="./docs/media/logos/c.svg" width="16" height="16" alt=""> <b>C · SDL2 · Makefile</b><br><sub>catch the blocks</sub></td>
<td width="33%" align="center"><img src="./docs/media/stacks/raylib-plain.gif" alt="raylib comet demo recorded by LiveNiro" width="100%"><br><img src="./docs/media/logos/raylib.svg" width="16" height="16" alt=""> <b>C · raylib · one file</b><br><sub>no build system at all</sub></td>
</tr>
<tr>
<td width="33%" align="center"><img src="./docs/media/stacks/qt-widgets.gif" alt="Qt task board recorded by LiveNiro, a task being typed and added" width="100%"><br><img src="./docs/media/logos/qt.svg" width="16" height="16" alt=""> <b>C++ · Qt 6 Widgets</b><br><sub>types a task, presses Enter</sub></td>
<td width="33%" align="center"><img src="./docs/media/stacks/swing-plain.gif" alt="Java Swing equalizer recorded by LiveNiro, the Add bar button clicked three times" width="100%"><br><img src="./docs/media/logos/openjdk.svg" width="16" height="16" alt=""> <b>Java · Swing · plain sources</b><br><sub>clicks "Add bar" three times</sub></td>
<td width="33%" align="center"><img src="./docs/media/stacks/tkinter-app.gif" alt="tkinter reading list recorded by LiveNiro, a book being added" width="100%"><br><img src="./docs/media/logos/python.svg" width="16" height="16" alt=""> <b>Python · tkinter</b><br><sub>adds a book to the list</sub></td>
</tr>
<tr>
<td width="33%" align="center"><img src="./docs/media/stacks/tauri-hello.gif" alt="A Tauri notes app recorded by LiveNiro: a note is typed and added" width="100%"><br><img src="./docs/media/logos/tauri.svg" width="16" height="16" alt=""> <b>Rust + web · Tauri 2</b><br><sub>WebKitGTK window, a note typed in</sub></td>
<td width="33%" align="center"><img src="./docs/media/stacks/flutter-counter.gif" alt="A Flutter desktop counter recorded by LiveNiro, counting up with the arrow keys" width="100%"><br><img src="./docs/media/logos/flutter.svg" width="16" height="16" alt=""> <b>Dart · Flutter desktop</b><br><sub>no <code>linux/</code> folder: it's generated</sub></td>
<td width="33%" align="center"><img src="./docs/media/stacks/kotlin-compose.gif" alt="A Kotlin Compose Multiplatform desktop app recorded by LiveNiro, books added with a button" width="100%"><br><img src="./docs/media/logos/kotlin.svg" width="16" height="16" alt=""> <b>Kotlin · Compose Multiplatform</b><br><sub><code>./gradlew run</code>, Skia in software</sub></td>
</tr>
</table>

#### Web apps and console programs

<table>
<tr>
<td width="33%" align="center"><img src="./docs/media/stacks/web-static.gif" alt="A static website toured automatically by LiveNiro: the pointer clicks through its pages" width="100%"><br><img src="./docs/media/logos/html5.svg" width="16" height="16" alt=""> <b>Static site · auto-tour</b><br><sub>no script: it follows the site's links</sub></td>
<td width="33%" align="center"><img src="./docs/media/stacks/web-flask.gif" alt="A Flask app recorded by LiveNiro: a task is typed into a form and added" width="100%"><br><img src="./docs/media/logos/flask.svg" width="16" height="16" alt=""> <b>Python · Flask</b><br><sub><code>fill #task …</code>, <code>click #add</code></sub></td>
<td width="33%" align="center"><img src="./docs/media/stacks/web-vite.gif" alt="A Vite app recorded by LiveNiro: a button is clicked three times" width="100%"><br><img src="./docs/media/logos/vite.svg" width="16" height="16" alt=""> <b>JavaScript · Vite</b><br><sub>npm install, dev server, port found</sub></td>
</tr>
<tr>
<td width="33%" align="center"><img src="./docs/media/stacks/term-c.gif" alt="A console C banking program recorded by LiveNiro: deposits and withdrawals typed into the menu" width="100%"><br><img src="./docs/media/logos/c.svg" width="16" height="16" alt=""> <b>C · console</b><br><sub>a menu program, answers typed</sub></td>
<td width="33%" align="center"><img src="./docs/media/stacks/term-python.gif" alt="A console Python quiz recorded by LiveNiro: answers typed in a terminal" width="100%"><br><img src="./docs/media/logos/python.svg" width="16" height="16" alt=""> <b>Python · console</b><br><sub>a quiz, answered in the terminal</sub></td>
<td width="33%" align="center"><img src="./docs/media/stacks/rust-macroquad.gif" alt="A Rust macroquad game recorded by LiveNiro" width="100%"><br><img src="./docs/media/logos/rust.svg" width="16" height="16" alt=""> <b>Rust · macroquad</b><br><sub><code>cargo build --release</code>, binary found</sub></td>
</tr>
</table>

Also covered by the self-test: Go (Ebitengine), .NET (console), Electron and Godot 4.

## Found by LiveNiro

Running a project somewhere other than the machine it was written on is a
test in itself. On their first recordings, LiveNiro surfaced four real bugs in
the showcase projects, none of which ever showed up on the author's Windows
machine:

| Project | What the recording showed | Cause | Fix |
| --- | --- | --- | --- |
| Bounce Classic | Every level drawn on black | Code loads `bg.jpg`, the file is `Bg.jpg`; Windows ignores case, Linux doesn't | [#4](https://github.com/Kairo-2081/Bounce-Classic/pull/4) |
| Bounce Classic | In-game text in the wrong font | Same mismatch: `game.ttf` vs `Game.ttf` | [#4](https://github.com/Kairo-2081/Bounce-Classic/pull/4) |
| Bounce Classic | HUD read *"Health: 100Score: 5"* | `"Health: 100"` needs 12 bytes, the buffer had 11: an overflow into the score text | [#5](https://github.com/Kairo-2081/Bounce-Classic/pull/5) |
| BookVerse | *"Reimagin…"*, *"Version 1.0 Now …"* | Fixed-width labels sized for Office-only fonts; any other font overflows them | [#7](https://github.com/Kairo-2081/LibraryManager/pull/7) |

## Quick start

Add `.github/workflows/liveniro.yml` to your project:

```yaml
name: LiveNiro demo

on:
  push:
    branches: [main]
    paths-ignore: [".liveniro/**"]
  workflow_dispatch:

permissions:
  contents: write   # lets LiveNiro commit the GIF back

jobs:
  demo:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v5
      - uses: Kairo-2081/LiveNiro@v0
```

Push. A minute or two later your README has a live demo under its first
heading, and `.liveniro/` holds `demo.gif`, `demo.mp4` and `demo.png`. The same
file works for a game, a desktop app, a website or a console program: LiveNiro
works out which one it is. For a website with no script, you get a gallery of
its pages instead of a single GIF.

To choose where the demo goes, put these two markers anywhere in your README.
LiveNiro owns what's between them and never touches the rest of the file:

```html
<!-- liveniro:start -->
<!-- liveniro:end -->
```

> [!TIP]
> Wrap your existing screenshot in the markers. It stays until the first
> recording replaces it, so the README never has an empty gap.

## How it works

```mermaid
flowchart LR
    A([git push]) --> B[Detect the stack]
    B --> C[Install toolchain<br/>restore cache]
    C --> D[Build<br/>retry on 429 / timeouts]
    D --> E[Start a virtual screen<br/>Xvfb + software OpenGL]
    E --> W{What is it?}
    W -->|game or desktop app| F1[Open its window]
    W -->|website| F2[Start the server, find its port,<br/>open it in Chrome]
    W -->|console program| F3[Run it in a terminal]
    F1 --> G[Record while the script plays<br/>or, for a website, tour its pages]
    F2 --> G
    F3 --> G
    G --> H[GIF + MP4 + poster]
    H --> I[Update the README block,<br/>commit with skip ci]
```

```mermaid
sequenceDiagram
    autonumber
    participant R as GitHub runner
    participant X as Xvfb screen
    participant App as Your app
    participant F as ffmpeg
    participant S as Input script

    R->>X: Start a 1600×900 virtual screen
    R->>App: Run (./gradlew run, bin/opengl, python main.py …)
    App->>X: Opens its window
    R->>X: Find the largest window (or the one whose title you named)
    R->>F: Record just that window for N seconds
    par while recording
        S->>App: click, key, hold, type, focus
    end
    F-->>R: raw.mp4
    R->>R: Encode GIF with a palette built from the clip
    R->>R: Rewrite the README block, git commit [skip ci]
```

The app is started in its own process group and the whole tree is stopped
afterwards, so Gradle daemons and child processes never outlive the run.

## Supported stacks

| Stack | Detected by | Build | Run |
| --- | --- | --- | --- |
| **iGraphics**<br/><sub>C++ / OpenGL / GLUT</sub> | `iGraphics.h` in the repo | The project's own `build.sh` if it has a Linux branch, otherwise `g++` with GLUT, SDL2_mixer and FreeType | The built binary, from the project folder so relative asset paths work |
| **JavaFX** | `openjfx` / `javafx` in `build.gradle(.kts)` or `pom.xml` | `./gradlew classes` or `mvn compile`, with the Java version read from your build file | `./gradlew run` or `mvn javafx:run` |
| **java**<br/><sub>Swing / AWT</sub> | `.java` files that use `javax.swing` or `java.awt` | A Gradle `application`, `mvn compile`, or plain `javac` when there's no build tool | `./gradlew run`, `mvn exec:java`, or `java` on the class with `main()` (a Swing file and a class called `Main` win) |
| **pygame** / **python**<br/><sub>pygame, tkinter, turtle, PyQt, PySide, pyglet, arcade, kivy, Dear PyGui, raylib (pyray)</sub> | The library in `requirements.txt` / `pyproject.toml`, or an `import` of it | A fresh virtualenv on the distro Python; `requirements.txt` if there is one, plus anything the code imports that's missing; Tk and Qt system libraries when needed | `main.py`, `game.py`, `app.py` … or the script that opens a window or starts an event loop |
| **cpp**<br/><sub>C / C++</sub> | `CMakeLists.txt`, a `.pro` file, a Makefile next to C/C++ sources, or sources that include SFML, SDL2, raylib, GLFW, GLUT or Qt | CMake, qmake or `make`; with no build system, `g++`/`gcc` on the sources with the detected libraries linked. Libraries come from Ubuntu, except raylib, and SFML when the code needs the other major version (2 vs 3); those are built from source. A project that downloads raylib itself (CMake `FetchContent`, as raylib's templates do) or bundles it (`add_subdirectory`) builds its own copy, so only raylib's system libraries are installed | The `add_executable()` target, or the newest executable the build produced; `make run` as a last resort |
| **rust** | `Cargo.toml` | `cargo build --release`; the X11/GL/ALSA libraries a GUI crate needs (bevy, egui/eframe, iced, macroquad, ggez, winit, slint, sdl2 …), plus CMake and libclang for raylib-rs, which compiles raylib itself | The first binary target. wgpu apps use its OpenGL backend. No GUI crate → terminal |
| **go** | `go.mod` | `go mod tidy` if there's no `go.sum`, then `go build` of the module root or the first `cmd/…`; cgo headers for Ebitengine, Fyne, raylib-go, Gio, GLFW, go-sdl2 | The built binary. No GUI module → terminal |
| **dotnet** | a `.csproj` / `.fsproj` | `dotnet build -c Release`, installing the SDK the project targets if the runner lacks it | `dotnet run`. Avalonia, MonoGame, Raylib-cs, Silk.NET, OpenTK, Eto → window; otherwise terminal. WinForms/WPF stop with a clear "Windows only" error |
| **electron** | `electron` in `package.json` | npm / pnpm / yarn install, then the `build` script if there is one | `npx electron .` without the sandbox or GPU |
| **tauri**<br/><sub>Tauri 2</sub> | a `tauri.conf.json` | WebKitGTK 4.1 and Tauri's Linux prerequisites, the frontend's dependencies (npm / pnpm / yarn / bun), then `tauri build --no-bundle` with the project's CLI (or `cargo tauri`), which runs your `beforeBuildCommand` | The built binary, WebKitGTK without GPU features. Tauri 1 needs WebKitGTK 4.0, which Ubuntu 24.04 no longer ships |
| **flutter**<br/><sub>Flutter desktop</sub> | `pubspec.yaml` with the Flutter SDK | The workflow's Flutter, or the stable SDK downloaded once (cached); a `linux/` runner generated if the project has none; `flutter build linux --release` | The app in `build/linux/x64/release/bundle`, on software OpenGL |
| **kotlin**<br/><sub>Compose Multiplatform</sub> | a Gradle build using `compose.desktop` | The Java version from your build file; only the desktop target is compiled (`compileKotlinDesktop`, `…Jvm` or `compileKotlin`), so Android and iOS targets are skipped | `./gradlew run`, with Skia drawing in software |
| **godot** | `project.godot` | Downloads the engine version the project names (3.x or 4.x, cached) and imports assets | The project straight from source, on the OpenGL Compatibility renderer |
| **web** | `package.json`, `manage.py`, a Flask/FastAPI/Streamlit/Gradio app, Spring Boot, `artisan`, `index.php`, a Go/Rust/ASP.NET server, or an `index.html` | Dependencies for its ecosystem (npm/pnpm/yarn, a virtualenv, Maven/Gradle, Composer …) | The dev server, found on whatever port it opens, recorded in Chrome. See [Web apps](#web-apps) |
| *any* | a C/C++, Java or Python program with a `main` and no GUI | As its language above | In a terminal window. See [Console programs](#console-programs) |
| **compose** | a `docker-compose.yml` whose app has `build:` and `ports:` | `docker compose pull` and `build` | `docker compose up`, recorded in Chrome at the published port |
| **custom** | `stack: custom` | Your `setup` and `build` | Your `run` |

Old iGraphics templates that include `<windows.h>` unconditionally can't build
on Linux; LiveNiro says so in one clear error instead of a page of compiler
output.

## Input scripts

A menu screen sitting still is not a demo. Give LiveNiro a script and it plays
while it records. Coordinates are pixels from the top-left of your app's window.

```yaml
      - uses: Kairo-2081/LiveNiro@v0
        with:
          duration: "14"
          actions: |
            wait 1.5
            click 1025 128           # the "New game" button
            move 1278 718            # park the pointer in a corner
            hold Right 2.5           # roll right
            hold Up 0.3              # jump
            hold Right 3
```

| Command | Does |
| --- | --- |
| `wait <sec>` | Pause |
| `click <x> <y> [button]` | Click (1 = left, 3 = right) |
| `move <x> <y>` | Move the pointer |
| `key <name>` | Press a key: `space`, `Return`, `Up`, `Left`, `Tab`, `ctrl+s`, `a` … (X11 key names) |
| `hold <key> <sec>` | Hold a key down |
| `type <text>` | Type text |
| `focus <title>` | Send the next keys to another window, such as a login dialog (the title is a regex) |
| `expect text=<text> [sec]` | Wait up to `<sec>` (default 5) for `<text>` to appear on screen (OCR); fails the run on timeout, so a frozen app or an error dialog fails instead of being recorded as a pass. Quote text with spaces: `expect text="Game Over" 10`. A malformed `expect` line fails the run before anything is built. Tesseract is installed during setup, never during the recording. On websites, `expect` [reads the page itself](#web-apps) |

The pointer only appears in the recording when the script uses the mouse.

> [!NOTE]
> Dialogs and popups are separate windows, and nothing gives them keyboard
> focus on a bare virtual screen. Use `focus` before typing into one:
>
> ```yaml
>           actions: |
>             click 537 403            # "Log In" opens a dialog
>             wait 1.5
>             focus Bookverse Login    # the dialog's title
>             click 468 227
>             type demo@example.com
> ```

**Finding coordinates:** run the app at its normal size, take a screenshot,
and read the pixel position of the button relative to the window's top-left
corner. Any image viewer that shows the cursor position will do.

## Web apps

Web projects need no `run:` either. LiveNiro installs the dependencies, starts
the dev server, finds the port it actually opened (`5173`, `3000`, `8000` … or
any other), and records the site in a full-screen Chrome window with no browser
UI: just the page, and a visible pointer that glides to whatever is clicked.

**With no script, it tours the site on its own:** the home page, then up to five
pages it links to, clicking each link the way a visitor would and scrolling
through every page. Each page becomes a scene in a README gallery.

### Databases and Compose

**Apps that need a database get one.** LiveNiro reads `docker-compose.yml` and
the dependencies (`pg`, `psycopg`, `mysql2`, `mongoose`, `redis`, a Prisma
provider …), starts the matching containers, and sets the variables frameworks
read: `DATABASE_URL`, `DB_HOST`/`DB_DATABASE`/… for Laravel, `SPRING_DATASOURCE_*`,
`MONGODB_URI`, `REDIS_URL`. A `.env.example` is copied to `.env` first, and
Django, Laravel and Prisma migrations run before the server starts.

| Service | Image | Credentials |
| --- | --- | --- |
| `postgres` | `postgres:16` | user, password and database all `liveniro` |
| `mysql` / `mariadb` | `mysql:8.4` / `mariadb:11` | same |
| `mongodb` | `mongo:7` | none, database `liveniro` |
| `redis` | `redis:7` | none |

Pick them yourself with `services: postgres,redis` (a tag works too:
`mysql:8.0`), or turn them off with `services: none`. Seed demo data in `build:`
so the recording has something to show.

**Projects that already run with Docker Compose** (their compose file builds the
app and publishes a port) are run exactly as their author runs them:
`docker compose up --build`, every service included, then the published port is
recorded like any other web app. This is how Rails, Phoenix, Laravel Sail or any
stack with a Dockerfile works without LiveNiro knowing it.

Scripts can use **selectors** instead of pixel positions, so they survive layout
changes:

```yaml
      - uses: Kairo-2081/LiveNiro@v0
        with:
          scenes: |
            ## Sign in
            open /login
            fill #email demo@example.com
            fill #password demo-password
            click text=Sign in
            ## Dashboard
            wait 2
            scroll 800
            ## New project
            click text=New project
            fill "input[name=title]" Thesis tracker
            key Return
```

| Command | Does |
| --- | --- |
| `open <path>` | Go to a page of the app |
| `click <selector>` | Glide to an element and click it: `#id`, `.class`, `text=Sign in`, `role=button[name="Save"]` … (or `click <x> <y>`) |
| `fill <selector> <text>` | Click a field and type into it (quote selectors with spaces) |
| `hover <selector>` | Move the pointer onto an element |
| `scroll <px> [seconds]` | Scroll smoothly (negative scrolls up) |
| `expect text=<text> [sec]` | Wait up to `<sec>` (default 5) for `<text>` in the page's visible text, including parts further down the page. Text drawn on a canvas or inside an image can't be read |
| `type`, `key`, `hold`, `wait`, `sh` | As in desktop scripts; `restart` reloads the first page |

The run fails, naming the script line, when `expect` doesn't find its text, when `click`,
`hover` or `fill` finds nothing that matches its selector within 8 seconds, or when
`open` can't load the page.

Inputs: `web-path` (the page to open first, default `/`) and `web-pages` (how
many pages the automatic tour visits, default 6).

> [!NOTE]
> Postgres, MySQL, MariaDB, MongoDB and Redis start on their own (see
> [Databases and Compose](#databases-and-compose)). Anything else the app needs,
> such as a search server or a second API, needs starting with `setup:`.

## Console programs

A program with no GUI (a menu-driven C assignment, a Python quiz, a Java bank
system) runs in a styled terminal window, and the script types its input:

```yaml
      - uses: Kairo-2081/LiveNiro@v0
        with:
          actions: |
            wait 1
            type 2                   # menu option: deposit
            key Return
            type 500
            key Return
            wait 1.5
```

LiveNiro decides by looking for GUI libraries: none means terminal. Set
`terminal: true` or `terminal: false` to override it. The window stays open
after the program exits, so its last output is in the recording.

## Tours: every screen, every level

One GIF shows one moment. A **tour** shows the whole app: one run, split into
named scenes. Each scene becomes its own short GIF in a README gallery, and the
whole run becomes one MP4 with a title card and a chapter for every scene.

<table>
<tr>
<td width="25%" align="center"><img src="./docs/media/tour-bounce/01-main-menu.gif" alt="Tour scene 1: main menu" width="100%"><br><b>1 · Main menu</b></td>
<td width="25%" align="center"><img src="./docs/media/tour-bounce/02-levels.gif" alt="Tour scene 2: level picker" width="100%"><br><b>2 · Levels</b></td>
<td width="25%" align="center"><img src="./docs/media/tour-bounce/03-leaderboard.gif" alt="Tour scene 3: leaderboard" width="100%"><br><b>3 · Leaderboard</b></td>
<td width="25%" align="center"><img src="./docs/media/tour-bounce/04-help.gif" alt="Tour scene 4: help screen" width="100%"><br><b>4 · Help</b></td>
</tr>
<tr>
<td width="25%" align="center"><img src="./docs/media/tour-bounce/05-level-1.gif" alt="Tour scene 5: level 1" width="100%"><br><b>5 · Level 1</b></td>
<td width="25%" align="center"><img src="./docs/media/tour-bounce/06-level-21.gif" alt="Tour scene 6: level 21" width="100%"><br><b>6 · Level 21</b></td>
<td width="25%" align="center"><img src="./docs/media/tour-bounce/07-level-45.gif" alt="Tour scene 7: level 45" width="100%"><br><b>7 · Level 45</b></td>
<td width="25%" align="center"><img src="./docs/media/tour-bounce/08-level-75.gif" alt="Tour scene 8: level 75" width="100%"><br><b>8 · Level 75</b></td>
</tr>
</table>

<p align="center"><sub>Bounce Classic, toured in one run: every menu screen, then levels from four of its eight worlds.</sub></p>

Write `scenes:` instead of `actions:`. A line starting with `## ` begins a new
scene and names it; everything under it is an ordinary input script:

```yaml
      - uses: Kairo-2081/LiveNiro@v0
        with:
          scenes: |
            ## Main menu
            wait 2.5

            ## Leaderboard
            click 1025 320
            wait 3
            key c                    # back to the menu

            ## Level 1
            click 1025 128           # New game
            hold Right 3
            hold Up 0.3

            ## Level 21
            sh mkdir -p data && printf '21 3 0' > data/save.txt   # a save file on level 21
            restart                                              # relaunch the game
            click 1025 128                                       # Continue
            hold Right 3
```

Two commands exist for tours:

| Command | Does |
| --- | --- |
| `restart` | Close the app and start it again. For screens with no way back, or to start a scene fresh. |
| `sh <command>` | Run a shell command in the project folder: write a save file, seed a database, reset state. |

What you get, for `name: demo`:

| File | What it is |
| --- | --- |
| `demo-01-main-menu.gif`, `demo-02-leaderboard.gif` … | One GIF per scene, named after the scene |
| `demo-01-main-menu.png` … | A poster frame per scene |
| `demo-tour.mp4` | The whole run with chapters and a title card per scene. Restarts are cut out, so it plays as one smooth walkthrough |

The README block becomes a two-column gallery of the scenes, followed by a
**▶ Watch the full walkthrough** link to the MP4.

> [!TIP]
> Keep scenes short (3–8 s each). Visitors scan a gallery; they don't watch a
> two-minute GIF. Anything long belongs in the MP4, which costs far less space.

**Reaching every level of a game.** LiveNiro presses the keys you give it; it
can't win a level by itself. If your game saves its progress, write a save file
with `sh` and load it after a `restart`, like the Level 21 scene above. Many
games also accept a level number on the command line or an environment
variable; `restart` re-runs your `run:` command, so either works.

## Run live

A GIF shows the app. **Run live** lets a visitor use it: they click a link in your
README, LiveNiro builds the project in a fresh container, and the app opens in their
browser. They can play the game, sign in to the app or type into the console
program, with no install and nothing to download.

```
README  ▶ Run it live ──▶  your launcher ──▶ one container per visitor
                            allowlist         clone, build, run (same settings as your workflow)
                            seat limit        Xvnc ──▶ noVNC in the visitor's browser
                            time limit        removed when the time is up
```

While the project builds, the visitor watches a waiting page: the build's real progress,
and the project's own LiveNiro tour playing under "What's inside". It opens the app by
itself when it's ready.

<p align="center"><img src="./docs/media/run-live-waiting.png" alt="The Run live waiting page: the project name, a ball rolling along the build steps, the elapsed time, and the project's tour playing" width="560" /></p>

Try it: [**▶ Play Bounce Classic**](https://desktop-k2o54k0.tail3a969c.ts.net/run?repo=Kairo-2081/Bounce-Classic) (a game, with
sound and touch controls) or [**▶ Run BookVerse**](https://desktop-k2o54k0.tail3a969c.ts.net/run?repo=Kairo-2081/LibraryManager) (a
JavaFX app; click **Try the demo library**). They run on the author's own PC, so they're online
only when it is: ![Run live status](https://img.shields.io/website?url=https%3A%2F%2Fdesktop-k2o54k0.tail3a969c.ts.net%2Fhealthz&label=Run%20live&up_message=online&down_message=offline&up_color=16a34a&down_color=6b7280)

It runs on a machine you control: a small server, or your own PC. Running
strangers' builds is not something a free shared service can do safely, so you
host it for your own repos. Everything (the pages, the noVNC client and the
stream) goes through the launcher's **one port**, so it works behind a tunnel or
a reverse proxy.

1. On a Linux machine with Docker and Python 3 (a small VPS, or WSL on your own
   PC), get the launcher and start it with your repos on the list:

   ```
   git clone https://github.com/Kairo-2081/LiveNiro
   cd LiveNiro/live
   docker pull ghcr.io/kairo-2081/liveniro-live:latest
   LIVE_ALLOW="your-name/*" python3 launcher.py
   ```

2. Give it an HTTPS address, one of two ways:
   - **On a server with a domain:** point the domain at the server and add
     `LIVE_DOMAIN=live.example.com` to the command above. The launcher starts
     [Caddy](https://caddyserver.com) on ports 80 and 443 with the bundled
     [`live/Caddyfile`](./live/Caddyfile): it gets a Let's Encrypt certificate on the
     first visit and renews it, sends plain HTTP to HTTPS, and the launcher itself
     listens only on `127.0.0.1`. No reverse proxy to set up.
   - **On a home PC:** publish port `8080` with a tunnel instead.
     [Tailscale Funnel](https://tailscale.com/kb/1223/funnel) is free and gives a fixed
     HTTPS address with no router setup:
     `tailscale funnel --bg 8080` → `https://your-pc.your-tailnet.ts.net`.
3. Add the link to your workflow:

   ```yaml
         - uses: Kairo-2081/LiveNiro@v0
           with:
             live-url: https://your-pc.your-tailnet.ts.net
   ```

The demo block in your README gets a **▶ Run it live** link next to the MP4.

**Smooth over slow connections.** A session's screen is TigerVNC's Xvnc, which pushes
each frame as it changes instead of waiting for the browser to ask for it. Over a
150 ms round trip (a home PC behind a tunnel, a phone on mobile data) that is 23 screen
updates a second instead of 6.

**Each repo is downloaded once.** A repo's sessions share a copy of it in its cache
volume: the first visitor downloads the project, later ones fetch only what changed, and
visitors who arrive together wait for one download instead of each starting their own.
Opening the link again (a reload, a second tap) returns to the session already running.

**Lighter on phones.** The launcher tells the app who is watching: `LN_VIEWER` is
`phone` for phones and tablets and `desktop` otherwise. A game whose whole screen moves
can draw at a smaller size for phones, so each frame is cheaper to send. Bounce Classic
draws at half size for phones: on a 1 Mbit/s link that is 11 frames a second instead of 5.

**Keep it running on your own PC.** [Uptime LiveNiro](https://github.com/Kairo-2081/Uptime-LiveNiro)
turns a Windows PC with WSL into a launcher host that looks after itself: Docker, the
launcher and the keeper run as services and start at log-on, anything that stops is
restarted, the tunnel is reopened, stuck sessions are cleared, updates are pulled nightly
when nobody is playing, and a GitHub issue emails you when the address stops answering.

**Sound.** VNC carries only the picture, so the session has its own sound path: a
virtual sound card (PulseAudio) that the app plays into, streamed to the visitor's
browser next to the picture. Visitors tap **🔈 Tap for sound**, since browsers only
play sound after a tap. It works for apps that use PulseAudio or SDL, which covers
iGraphics, pygame, raylib and SFML games.

**Safety.** The launcher only starts repos on `LIVE_ALLOW`, so nobody can use your
server to run their own code. A visitor gets the app's window and nothing else:
there is no shell, and console programs only read a line. Each session gets:

- **its own password:** the visitor's link carries it, so scanning the ports
  gets nobody into someone else's session;
- **its own container:** capped in CPU, memory and processes, with
  `no-new-privileges`, listening only on `127.0.0.1`, and deleted when the
  session ends.

| Setting | Default | |
| --- | --- | --- |
| `LIVE_ALLOW` | *(required)* | Repos it may run: `owner/repo` or `owner/*`, comma-separated |
| `LIVE_MAX_SESSIONS` | `3` | Visitors at once; the next one sees "busy, try again in a few minutes" |
| `LIVE_TIMEOUT` | `600` | Seconds each visitor gets once the app is up |
| `LIVE_BUILD_TIMEOUT` | `900` | Seconds a session may spend building |
| `LIVE_CPUS` / `LIVE_MEMORY` | `2` / `4g` | Limits per session |
| `LIVE_MAX_SCREEN` | `1280x800` | Largest screen a session gets. A workflow's larger `screen` is scaled down to fit, keeping its shape, so games draw and stream faster; `0` for no limit |
| `LIVE_PORTS` | `6100-6119` | Local ports for sessions; only the launcher talks to them |
| `LIVE_DOMAIN` | *(none)* | Serve HTTPS on this domain through the bundled Caddy (Linux server; ports 80 and 443). `localhost` uses Caddy's own test certificate |
| `LIVE_EMAIL` | *(none)* | Optional address for Let's Encrypt's expiry notices |
| `LIVE_BIND` | `0.0.0.0` | Address the launcher listens on; `127.0.0.1` when `LIVE_DOMAIN` is set |
| `LIVE_SESSION_BIND` | `127.0.0.1` | Where session ports listen; `0.0.0.0` exposes them directly |
| `LIVE_SESSION_URL` | through the launcher | Where visitors are sent once the app is up, if you serve noVNC some other way |
| `LIVE_IMAGE` | `ghcr.io/kairo-2081/liveniro-live:latest` | The session image (`live/Dockerfile`) |

A session uses the same `stack`, `path`, `setup`, `build`, `run`, `services` and
`screen` as your LiveNiro workflow step, so whatever records in CI runs live. A `screen`
larger than `LIVE_MAX_SCREEN` is scaled down for live sessions: a raylib game that draws
28-35 frames a second at 1920x1080 on 2 CPUs draws 58-60 at 1280x720.
Dependency caches (Maven, Gradle, npm, pip) are kept per repo, so later visitors skip
the downloads; the first one waits for the full build.

## Options

| Input | Default | What it does |
| --- | --- | --- |
| `path` | `.` | Project folder inside the repo |
| `stack` | `auto` | `auto`, `igraphics`, `javafx`, `java`, `pygame`, `python`, `cpp`, `rust`, `go`, `dotnet`, `electron`, `tauri`, `flutter`, `kotlin`, `godot`, `web`, `compose` or `custom`; see [Supported stacks](#supported-stacks) |
| `setup` | | Extra shell commands before the build (install packages, fetch assets) |
| `build` | detected | Override the build command |
| `run` | detected | Override the run command (required for `custom`) |
| `window` | largest window | Regex for the title of the window to record |
| `wait-timeout` | `300` | Seconds to wait for the window (first Gradle builds are slow) |
| `warmup` | `2` | Seconds between the window appearing and recording |
| `duration` | `12` | Length of the clip in seconds |
| `actions` | | [Input script](#input-scripts) |
| `scenes` | | A [tour](#tours-every-screen-every-level); replaces `actions` and `duration` |
| `scene-gif-width` | `560` | Width of each scene's GIF in a tour |
| `terminal` | `auto` | Run the program in a terminal window: `auto` (when it has no GUI), `true` or `false` |
| `terminal-frame` | `true` | Frame console recordings as an app window: a title bar with the project's name, rounded corners and a soft glow. `false` records the bare terminal |
| `web-path` | `/` | Web apps: the page to open first |
| `live-url` | | Your [Run live](#run-live) launcher; adds a **▶ Run it live** link to the README block |
| `services` | `auto` | Web apps: databases to start (`postgres`, `mysql`, `mariadb`, `mongodb`, `redis`), `auto` or `none`. See [Databases](#databases-and-compose) |
| `web-pages` | `6` | Web apps with no script: how many pages the automatic tour visits |
| `screen` | `1600x900` | Virtual screen size |
| `fps` | `15` | Recording frame rate (the GIF is capped at 12) |
| `gif-width` | `800` | GIF width in pixels |
| `output-dir` | `.liveniro` | Where the files go |
| `name` | `demo` | Base file name |
| `readme` | `README.md` | README to update; `""` leaves it alone |
| `commit` | `true` | Commit the demo back (push events only) |
| `commit-message` | `docs: update LiveNiro demo [skip ci]` | Message for that commit |
| `upload-artifact` | `true` | Also attach the files to the workflow run |
| `cache` | `true` | Keep Gradle, Maven, pip, npm, Cargo, Go, NuGet and Godot downloads between runs |

**Outputs:** `stack`, `gif`, `mp4`, `poster` (paths relative to the repo root), `mode` (`window` when the app opened its own window, `terminal` when it ran as a console program); for tours also `scenes`, the number of scenes, with `gif` and `poster` pointing at the first scene and `mp4` at the full tour.

## Recipes

<details>
<summary><b>A game that needs a click and some play</b> (iGraphics, SDL, pygame)</summary>

See [`examples/igraphics-game.yml`](./examples/igraphics-game.yml). Keep the
clip short (10–15 s) and end on the most interesting moment: the GIF loops.

</details>

<details>
<summary><b>An app with a login dialog</b> (JavaFX, Swing, Qt)</summary>

See [`examples/javafx-app.yml`](./examples/javafx-app.yml): click the button that
opens the dialog, `focus` the dialog by title, click each field and `type`.
Use a throwaway demo account, never real credentials: the workflow file is public.

</details>

<details>
<summary><b>A web app with a sign-in</b> (Vite, Next, Django, Flask, Spring Boot …)</summary>

See [`examples/web-app.yml`](./examples/web-app.yml): `open` the login page, `fill`
the fields by selector, `click text=Sign in`. With no script at all, LiveNiro
tours the site's pages on its own.

</details>

<details>
<summary><b>A console program</b> (menus, quizzes, text games)</summary>

See [`examples/console-program.yml`](./examples/console-program.yml): `type` each
answer and press `key Return`, with a `wait` wherever the program prints a lot.

</details>

<details>
<summary><b>Any other stack</b> (Rust, Go, Zig, Electron, Godot exports …)</summary>

```yaml
      - uses: Kairo-2081/LiveNiro@v0
        with:
          stack: custom
          setup: sudo apt-get install -y libxkbcommon-x11-0 libgl1-mesa-dri
          build: cargo build --release
          run: ./target/release/myapp
```

Full file: [`examples/custom-rust.yml`](./examples/custom-rust.yml).

</details>

<details>
<summary><b>A monorepo, or several demos from one repo</b></summary>

Point each step at a folder and give it its own name. Let only one of them own
the README block:

```yaml
      - uses: Kairo-2081/LiveNiro@v0
        with: { path: games/snake, name: snake }
      - uses: Kairo-2081/LiveNiro@v0
        with: { path: games/pong, name: pong, readme: "" }
```

</details>

<details>
<summary><b>Record on pull requests without committing</b></summary>

On `pull_request` events LiveNiro never commits; the GIF and MP4 are attached
to the run as an artifact instead. Add `pull_request:` to the workflow's `on:`
to preview a change's demo before merging.

</details>

## Engineering

### Decisions and trade-offs

| Decision | Why | Cost |
| --- | --- | --- |
| **Plain Bash** on Xvfb, ffmpeg and xdotool | Runs on any Ubuntu runner with no image to build, starts in seconds, and anyone can read it | Bash needs care; every script is linted with ShellCheck |
| **Windows found with `xwininfo`**, not `xdotool search` | `xdotool search` misses SDL windows when no window manager is running | One extra call per window while waiting |
| **Software OpenGL** and a **dummy audio driver** | Runners have no GPU and no sound card; apps must not crash for lack of either | Heavy 3D records at a low frame rate; no sound |
| **GIF with a per-clip palette**, plus an MP4 | GIFs play inline in every README; a palette built from the clip itself keeps them small and clean | GIFs are still larger than video, so keep clips short |
| **Commit the files** instead of only uploading an artifact | A README image needs a stable path in the repo | The repo grows by roughly 0.3–2 MB each time the demo changes |
| **Distro Python** for pygame | Runner images put a very new Python first, and pygame often has no wheel for it yet | Your project runs on the distro Python, not the newest one |
| **Tours are one run, cut afterwards** | The app keeps its state from scene to scene, like a real user's session, and launches only once unless you `restart` | A scene can't be re-recorded alone; a broken step means re-running the tour |
| **The full tour is the scene clips joined**, not the raw recording | Restarts and pauses between scenes are cut out, and chapters line up exactly with scenes | Anything between two scenes never appears in the video |
| **Web apps in Chrome's app mode, driven by Playwright** | App mode shows only the page (no tabs or address bar); Playwright clicks by selector, which survives layout changes, and uses the Chrome already on the runner, so nothing extra is downloaded | A page-drawn pointer stands in for the real one, which Playwright doesn't move |
| **Find the server's port instead of assuming it** | Frameworks disagree (5173, 3000, 8000, 8080 …) and projects override them; any port the server opens and answers on is found | A server that answers on several ports is recorded on the first one |
| **No GUI library means terminal** | Most first-year assignments are console programs; recording them in a terminal shows them working | A GUI from a library LiveNiro doesn't know is treated as console: set `terminal: false` |
| **Godot runs from source on the Compatibility renderer** | No export templates needed, and Mesa's software OpenGL can draw it | Forward+ visuals (Vulkan-only effects) look simpler in the recording |
| **HTTPS by starting Caddy, not by building it in** | Caddy gets and renews certificates by itself and proxies WebSockets with no extra config, so `LIVE_DOMAIN` is the only setting | Needs ports 80 and 443 and Docker's host network, so it's for a Linux server; a home PC uses a tunnel |
| **Flutter's SDK fetched once, Tauri built without installers** | Runners have no Flutter, and `--no-bundle` skips .deb/.AppImage packaging nobody records | The first Flutter run spends a minute downloading the SDK; later runs use the cache |
| **Retry only network-looking failures** | 429s and timeouts from package servers are transient; compile errors are not | A real outage still fails, after about 80 s of retries |

### Project layout

```text
action.yml              composite action: tools, cache, run, artifact, commit
src/
  liveniro.sh           the pipeline: detect → set up → build → run → record → encode → README
  lib/
    common.sh           logging, Action outputs, apt installs, retry_network
    detect.sh           zero-config stack detection
    java.sh             Java version detection and setup (JavaFX and Swing)
    terminal.sh         console programs in a styled terminal window
    display.sh          Xvfb, window discovery, window geometry
    input.sh            the input-script player and tour scenes
    record.sh           ffmpeg recording; GIF / MP4 / poster and tour encoding
    readme.sh           the README marker block and tour gallery
  stacks/
    igraphics.sh        each stack: stack_setup, stack_build, stack_run_command
    javafx.sh
    java.sh             Swing / AWT
    python.sh           pygame, tkinter, Qt, pyglet, arcade … (pygame.sh is an alias)
    cpp.sh              CMake, qmake, Make or plain C/C++ sources
    rust.sh, go.sh, dotnet.sh, electron.sh, godot.sh
    tauri.sh, flutter.sh, kotlin.sh   Tauri 2, Flutter desktop, Compose Multiplatform
    web.sh              web apps: install, start the server, find its port
    custom.sh
  web/
    drive.mjs           the browser driver: selector scripts, auto-tour, pointer
  live/
    live.html           the visitor's page: noVNC plus the sound player
live/
  launcher.py           Run live: allowlist, seats, one container per visitor, the waiting page
  session.sh            what runs inside a session: fetch, build, run, stream
  Caddyfile             HTTPS when LIVE_DOMAIN is set
  Dockerfile            the session image (ghcr.io/kairo-2081/liveniro-live)
test/fixtures/          small projects the self-test records
examples/               copy-paste workflows
```

### Testing

[`self-test.yml`](./.github/workflows/self-test.yml) runs on every push and pull
request. It records one real project per stack, with an input script, on a
fresh runner:

| Job | Project | Script |
| --- | --- | --- |
| pygame | [`test/fixtures/pygame-bouncer`](./test/fixtures/pygame-bouncer) | Steer the paddle left and right |
| iGraphics | [Bounce Classic](https://github.com/Kairo-2081/Bounce-Classic) | A full tour: the menu, level picker, leaderboard and help, then levels 1, 21, 45 and 75, using `restart` and `sh` |
| JavaFX | [BookVerse](https://github.com/Kairo-2081/LibraryManager) | Welcome → login dialog → dashboard |
| Every stack | 25 fixtures: SFML + CMake, SDL2 + Make, raylib (C, CMake, Python, Rust and Go), Qt 6, Swing, tkinter, Rust (macroquad), Go (Ebitengine), Electron, Tauri 2, Flutter, Kotlin Compose, Godot 4, .NET console, C and Python console programs, static, Flask and Vite web apps, a Node app on Postgres, and a Docker Compose project | Steer, click, type, fill forms, or tour on its own; each job checks LiveNiro detected the right stack and that the recording isn't a blank window, and tours check their scene count |
| Run live | The launcher with the session image built from this commit | pygame and Bounce Classic sessions; the allowlist, a reload returning to its session, the stream and sound through the one port, session passwords, and HTTPS through Caddy with the stream over `wss://` |

The log ends with the windows that were open when recording stopped, so a
scripted flow that went wrong (a dialog still open, an error alert) is visible
without downloading the GIF.

## Run it locally

LiveNiro is plain Bash, so it runs on any Ubuntu or Debian machine, or in WSL
on Windows:

```bash
sudo apt-get install xvfb ffmpeg xdotool x11-utils
git clone https://github.com/Kairo-2081/LiveNiro ~/liveniro
cd your-project
LN_DURATION=10 LN_ACTIONS=$'wait 1\nkey space' bash ~/liveniro/src/liveniro.sh
```

Every input has an `LN_` environment variable: `LN_STACK`, `LN_RUN`,
`LN_WINDOW`, `LN_README` and so on.

## Benchmarks

How long LiveNiro adds to a workflow, per stack. Each time is a whole job on GitHub's standard
Ubuntu runner, from a clean machine to a committed GIF: install the stack, build the test app,
launch it, record, encode. Measured from the [Self-test run on `main` at `d3e8c94`](https://github.com/Kairo-2081/LiveNiro/actions/runs/46798461973),
2 December 2026.

| Time | Stacks |
| --- | --- |
| **41–50 s** | Godot 4 · tkinter · C console · Vite · Swing · Qt Widgets |
| **53–68 s** | SDL2 · .NET console · Compose (web) · pygame · static site · Flask · Flask + Postgres · Go (Ebitengine) · JavaFX |
| **74–96 s** | SFML · raylib (built from source) · Flutter · Python console · Rust (macroquad) · Electron |
| **116–125 s** | Kotlin Compose Desktop · iGraphics tour of 8 scenes (Bounce Classic) |
| **208 s** | Tauri (compiles the Rust backend and WebKitGTK bindings) |

**Median 63 s across 24 recording jobs**, fastest 41 s, slowest 208 s. A second run of the same
project is usually faster: LiveNiro caches SDKs, build outputs and package downloads between runs.

### Run it yourself

```bash
./scripts/ci-timings.sh              # latest successful Self-test run on main
./scripts/ci-timings.sh <run-id>     # any run, e.g. one on your fork
REPO=you/LiveNiro ./scripts/ci-timings.sh
```

It reads the job times from the GitHub API with the `gh` CLI, so the numbers come from real runs,
not a local machine.

## Target benchmarks

Where the numbers should go next, and how. Job times are measured with `./scripts/ci-timings.sh`
on GitHub's standard runners, like [Benchmarks](#benchmarks).

| Metric | Now | Target | How to get there |
| --- | --- | --- | --- |
| Median job, clean runner to GIF | 63 s | **45 s** | Every job starts by running `sudo apt-get update` and installing Xvfb, ffmpeg and xdotool: 13–16 s in each of the five jobs checked in the measured run. Skip the update when the tools are already installed. Otherwise, cache the downloaded `.deb` files with `actions/cache`, so a repeat run installs offline. |
| Tauri job | 208 s | **90 s** | Rust compiled for 2 min 05 s even with the crate cache restored: the cache holds `~/.cargo/registry` but not the build output in `target/`. Cache `src-tauri/target` too, keyed on `Cargo.lock`. Then find out what fills the 33 s between the end of the build and the window appearing. |
| Kotlin Compose and Flutter jobs | 116 s and 86 s | **under 75 s** | Both rebuild from scratch on every run. Cache the Gradle build output for Compose, and the `build/` folder for Flutter, the same way. |
| Repository growth per re-record | about 1.8 MB on `main` | **0 on `main`** | Keep recordings on a branch of their own, replaced on each run, and point the README at it ([#30](https://github.com/Kairo-2081/LiveNiro/issues/30)). |
| Recordings that pass while the app is frozen | 1 found so far (a Compose demo stuck on its first frame) | **0** | `expect text=…` reads the screen and fails the run when the expected text never appears ([#29](https://github.com/Kairo-2081/LiveNiro/issues/29), shipped in #35). Next: use it in every fixture job. |
| Run live: click to first frame | Not measured | **under 10 s with a warm cache** | Log the time from `/run` to the first VNC frame in the launcher, then trim the container start and the project build from there. |

## Limits

- **Linux only.** The project has to build and run on Ubuntu. Windows-only code
  (WinForms, WPF, `<windows.h>`-only iGraphics) gets a clear error, not a silent failure.
- **Not every project can be identified.** When nothing matches, LiveNiro lists
  the files it found and asks for a `run:` command; it never guesses silently.
- **Web apps that need more than a common database.** Postgres, MySQL, MariaDB,
  MongoDB and Redis start on their own; other services (a search server, a second
  API) need `setup:`, unless the project's compose file runs the whole app.
- **Software rendering.** No GPU on runners, so heavy 3D scenes record slowly.
- **Some libraries are built from source**, adding about a minute: raylib always (Ubuntu doesn't package it), and SFML when your code targets a different major version than Ubuntu ships (current runners have SFML 3; most existing projects use SFML 2).
- **No sound** in the recording.
- **Run live needs a server.** The recording is free on GitHub's runners; letting
  visitors play needs the [self-hosted launcher](#run-live).
- **Coordinates are pixels.** If your layout moves, update the script (or click
  a point that stays inside the button in both layouts).

## Project status and roadmap

LiveNiro records the showcase projects above on every push. The newest version is on the
[tags page](https://github.com/Kairo-2081/LiveNiro/tags). Pin `@v0` to get fixes
automatically, or a full tag such as `@v0.8.0` to stay on one version.

- [x] **v0.1** · iGraphics, JavaFX, pygame and custom stacks; input scripts; README block; self-test on real projects
- [x] **v0.1.1** · `focus` for dialogs and popups; end-of-run window log
- [x] **v0.1.2** · dependency cache; retry on rate limits and timeouts
- [x] **v0.2.0** · tours: named scenes, a GIF per scene, a gallery in the README, a full MP4 with chapters; `restart` and `sh`
- [x] **v0.3.0** · zero-config C/C++ (CMake, Make, qmake, plain sources; SFML, SDL2, raylib, GLFW, GLUT, Qt), Java Swing/AWT, and Python GUIs beyond pygame
- [x] **v0.4.0** · web apps (Node, Python, Java, PHP, Go, Rust, .NET, static) with selector scripts and an automatic tour; console programs in a terminal; Rust, Go, .NET, Electron and Godot
- [x] **v0.5.0** · databases for web apps (Postgres, MySQL, MariaDB, MongoDB, Redis) from `docker-compose.yml` and the dependencies; Docker Compose projects run as-is
- [x] **v0.6.0** · Run live: a self-hosted launcher streams the app to visitors with noVNC (allowlist, seat and time limits, per-session passwords and containers)
- [x] **v0.7.0** · Tauri 2, Flutter desktop and Kotlin Compose Multiplatform stacks; Run live over HTTPS from one setting (`LIVE_DOMAIN`, a bundled Caddy config); each repo downloaded once per launcher; a reload returns to its session; phones told apart so apps can stream lighter
- [x] **v0.8.0** · `expect text=…` fails the run when the app isn't showing what the script expected ([#29](https://github.com/Kairo-2081/LiveNiro/issues/29), built by [@zaytrillinaudio](https://github.com/zaytrillinaudio) in [#35](https://github.com/Kairo-2081/LiveNiro/pull/35)); raylib from CMake, Python, Rust and Go; a `mode` output

Next, and open to contributions:

- [ ] Recordings on their own branch, so a project's history stops growing with every re-record ([#30](https://github.com/Kairo-2081/LiveNiro/issues/30))
- [ ] More stacks ([request one](https://github.com/Kairo-2081/LiveNiro/issues/new?template=stack.yml))

## Contributing

LiveNiro is looking for testers and developers ([#32](https://github.com/Kairo-2081/LiveNiro/issues/32)).

- **Testers:** add it to a project of yours, especially an old course project,
  and open an issue with the run link, whether it worked or not. A project it
  can't figure out is the most useful report there is.
- **Developers:** start with an issue labelled
  [`good first issue`](https://github.com/Kairo-2081/LiveNiro/labels/good%20first%20issue).
  Each one names the files to touch and how to check it works.

[CONTRIBUTING.md](./CONTRIBUTING.md) covers running LiveNiro on your own machine,
how the code is laid out, and how to add a stack (one file in
[`src/stacks/`](./src/stacks) with three functions, a rule in
[`detect.sh`](./src/lib/detect.sh), and a small fixture with a self-test job).

### Contributors

**Lead developer:** Raian Rashid Mayel ([@Kairo-2081](https://github.com/Kairo-2081))

Everyone whose pull request has been merged into LiveNiro. New faces show up on their own after a merge, usually within a day.

<a href="https://github.com/Kairo-2081/LiveNiro/graphs/contributors">
  <img src="https://contrib.rocks/image?repo=Kairo-2081/LiveNiro&max=120&columns=12" alt="LiveNiro contributors" />
</a>

## License

[MIT](./LICENSE) © Raian Rashid Mayel
