# shellcheck shell=bash
# Web apps: started on the runner and recorded in a full-screen Chrome, driven by src/web/drive.mjs.
#   node      package.json: Vite, Next, React, Vue, Svelte, Angular, Astro, Express … (npm, pnpm or yarn)
#   django    manage.py
#   flask     Flask(__name__)
#   fastapi   FastAPI()
#   streamlit / gradio
#   spring    Spring Boot (Maven or Gradle)
#   laravel   artisan
#   php       index.php
#   go / rust / dotnet   a web server written in Go, Rust (actix, axum, rocket …) or ASP.NET
#   static    index.html in the repo, docs/, public/, site/, dist/, build/ or www/
# With no script, the driver tours the site: the home page and up to 'web-pages' linked pages.

# shellcheck disable=SC2034  # read by liveniro.sh, which sources this file
STACK_DRIVER=1
WEB_KIND=""
WEB_SERVER=""      # command that starts the server
WEB_PORTS=""       # ports to try first; any new listening port is tried too
WEB_VENV="$LN_TMP/web-venv"
WEB_NODE="$LN_TMP/web-node"

# web_kind : which kind of web app this is (same order as detection).
web_kind() {
  local f
  if [ -f Cargo.toml ] && grep -qE '^\s*(actix-web|axum|rocket|warp|poem|tide|salvo|leptos|dioxus-fullstack)\s*=' Cargo.toml; then echo rust; return; fi
  if [ -f go.mod ] && { grep -qE 'gin-gonic|labstack/echo|gofiber|go-chi|gorilla/mux' go.mod \
      || find_files . 3 '*.go' | xargs -r grep -lE 'http\.ListenAndServe|\.Run\(":' 2>/dev/null | grep -q .; }; then echo go; return; fi
  f="$(find_files . 2 '*.csproj' | head -1)"
  if [ -n "$f" ] && grep -q 'Microsoft.NET.Sdk.Web' "$f"; then echo dotnet; return; fi
  if [ -f package.json ]; then echo node; return; fi
  if [ -n "$(find_files . 2 manage.py | head -1)" ]; then echo django; return; fi
  if find_files . 3 '*.py' | xargs -r grep -lE 'Flask\(__name__' 2>/dev/null | grep -q .; then echo flask; return; fi
  if find_files . 3 '*.py' | xargs -r grep -lE '=\s*FastAPI\(' 2>/dev/null | grep -q .; then echo fastapi; return; fi
  if find_files . 3 '*.py' | xargs -r grep -lE '^\s*(import\s+streamlit(\s|$)|from\s+streamlit\s+import\s)' 2>/dev/null | grep -q .; then echo streamlit; return; fi
  if find_files . 3 '*.py' | xargs -r grep -lE '^\s*(import\s+gradio(\s|$)|from\s+gradio\s+import\s)' 2>/dev/null | grep -q .; then echo gradio; return; fi
  for f in pom.xml build.gradle build.gradle.kts; do
    if [ -f "$f" ] && grep -q 'spring-boot' "$f"; then echo spring; return; fi
  done
  if [ -f artisan ]; then echo laravel; return; fi
  if [ -n "$(find_files . 2 index.php | head -1)" ]; then echo php; return; fi
  echo static
}

web_python_env() {
  apt_install python3 python3-venv python3-pip
  local py=python3
  [ -x /usr/bin/python3 ] && py=/usr/bin/python3
  rm -rf "$WEB_VENV"
  "$py" -m venv "$WEB_VENV"
  retry_network "$WEB_VENV/bin/python" -m pip install -q --upgrade pip
  if [ -f requirements.txt ]; then retry_network "$WEB_VENV/bin/python" -m pip install -q -r requirements.txt
  elif [ -f pyproject.toml ] || [ -f setup.py ]; then retry_network "$WEB_VENV/bin/python" -m pip install -q . || true
  fi
  local m
  for m in "$@"; do
    "$WEB_VENV/bin/python" -c "import ${m%%:*}" 2>/dev/null || retry_network "$WEB_VENV/bin/python" -m pip install -q "${m#*:}"
  done
}

# py_file_with <regex> : first Python file (shallowest) matching the regex.
py_file_with() { find_files . 3 '*.py' | awk -F/ '{ print NF "\t" $0 }' | sort -n | cut -f2 | xargs -r grep -lE "$1" 2>/dev/null | head -1; }

web_node_setup() {
  has_cmd node || apt_install nodejs npm
  local pm=npm
  if [ -f pnpm-lock.yaml ]; then pm=pnpm; elif [ -f yarn.lock ]; then pm=yarn; fi
  if [ "$pm" != npm ]; then corepack enable >/dev/null 2>&1 || sudo_if_needed corepack enable || retry_network npm install -g "$pm"; fi
  info "Installing dependencies with $pm"
  case "$pm" in
    npm)  if [ -f package-lock.json ]; then retry_network npm ci --no-audit --no-fund || retry_network npm install --no-audit --no-fund
          else retry_network npm install --no-audit --no-fund; fi ;;
    pnpm) retry_network pnpm install ;;
    yarn) retry_network yarn install ;;
  esac
  local scripts dev start
  scripts="$(node -e 'const p=require("./package.json");const s=p.scripts||{};console.log([s.dev||"",s.start||"",s.serve||""].join("\n"))')"
  dev="$(sed -n 1p <<<"$scripts")"; start="$(sed -n 2p <<<"$scripts")"
  if [ -n "$dev" ]; then WEB_SERVER="$pm run dev"
  elif [ -n "$start" ]; then WEB_SERVER="$pm start"
  elif [ -n "$(sed -n 3p <<<"$scripts")" ]; then WEB_SERVER="$pm run serve"
  else
    local main; main="$(node -e 'console.log(require("./package.json").main||"")')"
    for f in "$main" server.js index.js app.js src/server.js src/index.js; do
      if [ -n "$f" ] && [ -f "$f" ]; then WEB_SERVER="node $f"; break; fi
    done
    [ -n "$WEB_SERVER" ] || die "package.json has no dev/start script and no server file. Set 'run:'."
  fi
  # Default ports of common dev servers; whatever the server actually opens is found anyway.
  local all="$dev $start"
  case "$all" in
    *vite*|*svelte-kit*) WEB_PORTS="5173" ;;
    *"ng serve"*) WEB_PORTS="4200" ;;
    *astro*) WEB_PORTS="4321" ;;
    *gatsby*) WEB_PORTS="8000" ;;
    *parcel*) WEB_PORTS="1234" ;;
    *webpack*) WEB_PORTS="8080" ;;
    *) WEB_PORTS="3000" ;;
  esac
  WEB_SERVER="BROWSER=none PORT=${WEB_PORTS%% *} $WEB_SERVER"
  # Prisma apps need their schema in the database before they can serve a page.
  if [ -f prisma/schema.prisma ] && [ -n "${DATABASE_URL:-}" ]; then
    WEB_SERVER="(npx prisma migrate deploy || npx prisma db push --skip-generate) >/dev/null 2>&1; $WEB_SERVER"
  fi
}

# The driver: Node + playwright-core (no browser download: it drives the runner's Chrome).
web_driver_setup() {
  has_cmd node || apt_install nodejs npm
  mkdir -p "$WEB_NODE"
  cp "$LN_HOME/web/drive.mjs" "$WEB_NODE/"
  printf '{ "name": "liveniro-web", "private": true, "type": "module", "dependencies": { "playwright-core": "1.65.1" } }\n' \
    >"$WEB_NODE/package.json"
  (cd "$WEB_NODE" && retry_network npm install --no-audit --no-fund --silent)
  if ! has_cmd google-chrome && ! has_cmd google-chrome-stable && ! has_cmd chromium; then
    info "No Chrome on this machine: downloading Playwright's Chromium"
    (cd "$WEB_NODE" && retry_network npx -y playwright@1.65.1 install --with-deps chromium)
  fi
  apt_install fonts-dejavu-core fonts-noto-color-emoji fonts-liberation2
}

stack_setup() {
  WEB_KIND="$(web_kind)"
  info "Web app: $WEB_KIND"
  web_driver_setup
  case "$WEB_KIND" in
    node) web_node_setup ;;
    django)
      web_python_env django:django
      local mp; mp="$(find_files . 2 manage.py | head -1)"
      WEB_SERVER="cd $(dirname "$mp") && \"$WEB_VENV/bin/python\" manage.py migrate --noinput >/dev/null 2>&1; exec \"$WEB_VENV/bin/python\" manage.py runserver 127.0.0.1:8000 --noreload"
      WEB_PORTS=8000 ;;
    flask)
      web_python_env flask:flask
      local f; f="$(py_file_with 'Flask\(__name__')"
      WEB_SERVER="cd $(dirname "$f") && exec \"$WEB_VENV/bin/python\" -m flask --app $(basename "$f" .py) run --port 5000 --no-reload"
      WEB_PORTS=5000 ;;
    fastapi)
      web_python_env fastapi:fastapi uvicorn:uvicorn
      local f var; f="$(py_file_with '=\s*FastAPI\(')"
      var="$(grep -m1 -oE '^\s*[A-Za-z_][A-Za-z0-9_]*\s*=\s*FastAPI\(' "$f" | sed -E 's/^\s*([A-Za-z_0-9]+).*/\1/')"
      WEB_SERVER="cd $(dirname "$f") && exec \"$WEB_VENV/bin/python\" -m uvicorn $(basename "$f" .py):${var:-app} --port 8000"
      WEB_PORTS=8000 ;;
    streamlit)
      web_python_env streamlit:streamlit
      local f; f="$(py_file_with '^\s*(import\s+streamlit(\s|$)|from\s+streamlit\s+import\s)')"
      WEB_SERVER="exec \"$WEB_VENV/bin/python\" -m streamlit run $f --server.headless true --server.port 8501 --browser.gatherUsageStats false"
      WEB_PORTS=8501 ;;
    gradio)
      web_python_env gradio:gradio
      local f; f="$(py_file_with '^\s*(import\s+gradio(\s|$)|from\s+gradio\s+import\s)')"
      WEB_SERVER="GRADIO_SERVER_PORT=7860 exec \"$WEB_VENV/bin/python\" $f"
      WEB_PORTS=7860 ;;
    spring)
      java_use "$(java_version)"
      if [ -f pom.xml ]; then WEB_SERVER="$( [ -f mvnw ] && echo ./mvnw || echo mvn ) -q -B spring-boot:run"
      else WEB_SERVER="$( [ -f gradlew ] && echo ./gradlew || echo gradle ) --no-daemon -q bootRun"; fi
      chmod +x mvnw gradlew 2>/dev/null || true
      WEB_SERVER="SERVER_PORT=8080 $WEB_SERVER"; WEB_PORTS=8080 ;;
    laravel)
      has_cmd php || apt_install php-cli php-sqlite3 php-mbstring php-xml php-curl unzip
      has_cmd composer || apt_install composer
      retry_network composer install --no-interaction --no-progress -q
      [ -f .env ] || cp .env.example .env 2>/dev/null || true
      touch "$LN_TMP/laravel.sqlite"
      # SQLite unless a database service was started (it exports DB_CONNECTION).
      local db=""
      [ -n "${DB_CONNECTION:-}" ] || db="export DB_CONNECTION=sqlite DB_DATABASE=$LN_TMP/laravel.sqlite; "
      WEB_SERVER="${db}php artisan key:generate --force >/dev/null; php artisan migrate --force >/dev/null 2>&1; exec php artisan serve --host 127.0.0.1 --port 8000"
      WEB_PORTS=8000 ;;
    php)
      has_cmd php || apt_install php-cli php-sqlite3 php-mbstring
      local root=.; [ -f public/index.php ] && root=public
      WEB_SERVER="exec php -S 127.0.0.1:8000 -t $root"; WEB_PORTS=8000 ;;
    go)
      WEB_SERVER="PORT=8080 exec go run ."; WEB_PORTS="8080 3000 8000" ;;
    rust)
      apt_install pkg-config libssl-dev
      WEB_SERVER="PORT=8080 exec cargo run --release"; WEB_PORTS="8080 3000 8000" ;;
    dotnet)
      WEB_SERVER="ASPNETCORE_URLS=http://127.0.0.1:5000 exec dotnet run -c Release"; WEB_PORTS=5000 ;;
    static)
      local d
      for d in . docs public site dist build www; do
        if [ -f "$d/index.html" ]; then
          WEB_SERVER="exec python3 -m http.server 8000 --bind 127.0.0.1 -d $d"; WEB_PORTS=8000; break
        fi
      done
      [ -n "$WEB_SERVER" ] || die "No index.html found for a static site." ;;
  esac
}

stack_build() {
  case "$WEB_KIND" in
    spring) if [ -f pom.xml ]; then retry_network bash -c "$( [ -f mvnw ] && echo ./mvnw || echo mvn ) -q -B -DskipTests compile"
            else retry_network bash -c "$( [ -f gradlew ] && echo ./gradlew || echo gradle ) --no-daemon -q classes"; fi ;;
    go)     retry_network go build ./... ;;
    rust)   retry_network cargo build --release ;;
    dotnet) retry_network dotnet build -c Release ;;
    *)      info "Nothing to build before starting the server" ;;
  esac
}

stack_run_command() {
  local run="$LN_TMP/web-run.sh"
  rm -rf "$LN_TMP/web-profile"   # a fresh browser profile per run: no restored tabs or cached logins
  # Started under setsid by liveniro.sh: the server, then the driver once the server answers.
  cat >"$run" <<EOF
#!/usr/bin/env bash
cd $(printf '%q' "$PROJECT_DIR") || exit 1
listening() { ss -ltnH 2>/dev/null | awk '{ print \$4 }' | sed 's/.*://' | sort -un; }
before="\$(listening)"
bash -c $(printf '%q' "$WEB_SERVER") &
server=\$!
url=""
for _ in \$(seq 1 ${LN_WAIT_TIMEOUT}); do
  kill -0 "\$server" 2>/dev/null || { echo "[liveniro] The web server exited before it answered."; exit 1; }
  for p in ${WEB_PORTS} \$(comm -13 <(echo "\$before") <(listening)); do
    code="\$(curl -s -o /dev/null -m 3 -w '%{http_code}' "http://localhost:\$p/")"
    if [ "\$code" != "000" ]; then url="http://localhost:\$p${LN_WEB_PATH:-/}"; break 2; fi
  done
  sleep 1
done
[ -n "\$url" ] || { echo "[liveniro] The web server did not answer within ${LN_WAIT_TIMEOUT}s."; exit 1; }
echo "[liveniro] Web app is up at \$url"
export LN_URL="\$url" LN_TMP=$(printf '%q' "$LN_TMP") LN_WEB_PAGES=${LN_WEB_PAGES} SCREEN_W=\${SCREEN_W} SCREEN_H=\${SCREEN_H} PROJECT_DIR=$(printf '%q' "$PROJECT_DIR")
exec node $(printf '%q' "$WEB_NODE/drive.mjs")
EOF
  chmod +x "$run"
  echo "bash \"$run\""
}
