#!/usr/bin/env python3
"""LiveNiro "Run live" launcher: one container per visitor, streaming the app with noVNC.

Everything goes through this launcher's one port: the pages, the noVNC files and the stream itself
(a WebSocket, proxied to the visitor's container). Session containers only listen on 127.0.0.1, so
the launcher can sit behind a tunnel or a reverse proxy (Tailscale Funnel, Cloudflare Tunnel, Caddy)
on a home PC or a server alike.

Only repos on the allowlist can be started, a fixed number of sessions run at once, each container
is capped in CPU, memory and processes, and every session is stopped after a time limit.
Standard library only. Configure with environment variables:

  LIVE_ALLOW         required. Comma-separated owner/repo or owner/* entries, e.g. Kairo-2081/*
  LIVE_IMAGE         session image (default ghcr.io/kairo-2081/liveniro-live:latest)
  LIVE_PORT          port of this launcher (default 8080)
  LIVE_PORTS         local ports for sessions, never exposed (default 6100-6119)
  LIVE_MAX_SESSIONS  sessions at once (default 3)
  LIVE_TIMEOUT       seconds a visitor gets once the app is up (default 600)
  LIVE_BUILD_TIMEOUT seconds a session may spend cloning and building (default 900)
  LIVE_CPUS          CPUs per session (default 2)
  LIVE_MEMORY        memory per session (default 4g)
  LIVE_MAX_SCREEN    largest screen a session gets, e.g. 1600x900 (default 1280x800; 0 for no limit).
                     A workflow's larger screen is scaled down to fit, so games draw and stream faster
  LIVE_SESSION_URL   where visitors are sent once the app is up; {sid}, {host}, {port} and
                     {password} are filled in. The default serves it through this launcher.
  LIVE_SESSION_BIND  address session ports listen on (default 127.0.0.1; 0.0.0.0 exposes them)

HTTPS without a reverse proxy of your own:

  LIVE_DOMAIN        a domain pointing at this server, e.g. live.example.com. The launcher then
                     starts Caddy (the caddy:2 image, ports 80 and 443) with live/Caddyfile, which
                     gets and renews a Let's Encrypt certificate, and listens only on 127.0.0.1
                     itself. "localhost" uses Caddy's own certificate authority, for testing.
  LIVE_EMAIL         optional address Let's Encrypt writes to about expiring certificates
  LIVE_BIND          address the launcher listens on (default 0.0.0.0, or 127.0.0.1 with LIVE_DOMAIN)
"""
import html
import http.cookies
import http.client
import json
import os
import re
import secrets
import socket
import subprocess
import sys
import threading
import time
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlparse

ALLOW = [a.strip().lower() for a in os.environ.get("LIVE_ALLOW", "").split(",") if a.strip()]
IMAGE = os.environ.get("LIVE_IMAGE", "ghcr.io/kairo-2081/liveniro-live:latest")
PORT = int(os.environ.get("LIVE_PORT", "8080"))
DOMAIN = os.environ.get("LIVE_DOMAIN", "").strip().lower()
EMAIL = os.environ.get("LIVE_EMAIL", "").strip()
BIND = os.environ.get("LIVE_BIND", "127.0.0.1" if DOMAIN else "0.0.0.0")
PUBLIC_HOST = os.environ.get("LIVE_PUBLIC_HOST", DOMAIN)
CADDY_IMAGE = os.environ.get("LIVE_CADDY_IMAGE", "caddy:2")
CADDY = "liveniro-caddy"
SESSION_BIND = os.environ.get("LIVE_SESSION_BIND", "127.0.0.1")
LO, HI = (int(x) for x in os.environ.get("LIVE_PORTS", "6100-6119").split("-"))
MAX_SESSIONS = int(os.environ.get("LIVE_MAX_SESSIONS", "3"))
TIMEOUT = int(os.environ.get("LIVE_TIMEOUT", "600"))
BUILD_TIMEOUT = int(os.environ.get("LIVE_BUILD_TIMEOUT", "900"))
CPUS = os.environ.get("LIVE_CPUS", "2")
MEMORY = os.environ.get("LIVE_MEMORY", "4g")
MAX_SCREEN = os.environ.get("LIVE_MAX_SCREEN", "").strip()
DOCKER = os.environ.get("LIVE_DOCKER", "docker")
SESSION_URL = os.environ.get(
    "LIVE_SESSION_URL",
    "/s/{sid}/live.html?autoconnect=1&resize=scale&reconnect=1&password={password}")

REPO_RE = re.compile(r"^[A-Za-z0-9-]{1,39}/[A-Za-z0-9._-]{1,100}$")
PATH_RE = re.compile(r"^[A-Za-z0-9._/-]{0,200}$")
PREFIX = "liveniro-live-"

sessions = {}  # id -> {"repo", "path", "port", "container", "started", "ready_at"}
ended = {}     # id -> (time it ended, why, last lines of its log), kept for an hour
lock = threading.Lock()


def allowed(repo):
    repo = repo.lower()
    owner = repo.split("/")[0]
    return repo in ALLOW or f"{owner}/*" in ALLOW


def docker(*args, timeout=60):
    return subprocess.run([DOCKER, *args], capture_output=True, text=True, timeout=timeout)


def running(container):
    r = docker("inspect", "-f", "{{.State.Running}}", container, timeout=15)
    return r.returncode == 0 and r.stdout.strip() == "true"


def stream_up(port):
    try:
        with urllib.request.urlopen(f"http://127.0.0.1:{port}/vnc.html", timeout=2) as r:
            return r.status == 200
    except OSError:
        return False


def free_port():
    used = {s["port"] for s in sessions.values()}
    return next((p for p in range(LO, HI + 1) if p not in used), None)


# ---- The waiting page's extras: the repo's LiveNiro tour GIFs, and build stages from the log ----

previews = {}   # repo -> (time fetched, [(url, caption), ...])


def fetch_previews(repo):
    """The repo's LiveNiro tour GIFs (.liveniro/*.gif), to show while the visitor waits."""
    hit = previews.get(repo.lower())
    if hit and time.time() - hit[0] < 3600:
        return
    found = []
    try:
        req = urllib.request.Request(f"https://api.github.com/repos/{repo}/contents/.liveniro",
                                     headers={"User-Agent": "liveniro-launcher", "Accept": "application/vnd.github+json"})
        with urllib.request.urlopen(req, timeout=10) as r:
            for item in json.load(r):
                name = item.get("name", "")
                url = item.get("download_url") or ""
                if name.endswith(".gif") and url.startswith("https://"):
                    words = re.sub(r"^.*?-\d+-", "", name[:-4]).replace("-", " ")
                    found.append((url, words[:1].upper() + words[1:]))
    except (OSError, ValueError):
        pass
    previews[repo.lower()] = (time.time(), sorted(found))


STAGES = ["Cloning", "Installing", "Building", "Starting", "Ready"]


def build_stage(log):
    """Which step the session is on, read from what LiveNiro printed."""
    stage = 0
    for line in log.splitlines():
        if "Installing" in line or "Fetching the package lists" in line or "== Set up" in line:
            stage = max(stage, 1)
        if "== Build" in line:
            stage = max(stage, 2)
        if "Virtual screen" in line or "Running:" in line or "Sound:" in line:
            stage = max(stage, 3)
        if "Live at" in line:
            stage = max(stage, 4)
    return stage


PHONE_UA = re.compile(r"Mobi|Android|iPhone|iPad|iPod", re.I)


def viewer_kind(user_agent):
    """'phone' for phones and tablets, else 'desktop' (passed to the app as LN_VIEWER)."""
    return "phone" if PHONE_UA.search(user_agent or "") else "desktop"


def start(repo, path, viewer="desktop"):
    """Start a session, or return (None, reason). viewer is "phone" or "desktop"."""
    with lock:
        if len(sessions) >= MAX_SESSIONS:
            return None, f"All {MAX_SESSIONS} live seats are in use. Try again in a few minutes."
        port = free_port()
        if port is None:
            return None, "No free port for a new session."
        sid = secrets.token_urlsafe(9)
        sessions[sid] = {"repo": repo, "path": path, "port": port, "container": PREFIX + sid,
                         "password": secrets.token_urlsafe(6),  # VNC uses 8 characters
                         "started": time.time(), "ready_at": None,
                         # Until 'docker run' returns there is no container yet; the reaper must
                         # not take that for a session that died (and remove it as it appears).
                         "starting": True}
    slug = re.sub(r"[^a-z0-9]+", "-", repo.lower())
    args = [
        # No --rm: when a session dies, its log is read before the container is removed.
        "run", "-d", "--name", PREFIX + sid,
        "--label", "liveniro.live=1",
        f"--cpus={CPUS}", f"--memory={MEMORY}", f"--memory-swap={MEMORY}", "--pids-limit=1024",
        "--security-opt", "no-new-privileges", "--shm-size=512m",
        "-p", f"{SESSION_BIND}:{port}:6080",
        # Dependency caches per repo, so the next visitor's build is faster.
        "-v", f"liveniro-cache-{slug}:/root/.cache",
        "-v", f"liveniro-m2-{slug}:/root/.m2",
        "-v", f"liveniro-gradle-{slug}:/root/.gradle",
        "-v", f"liveniro-npm-{slug}:/root/.npm",
        "-e", f"LIVE_REPO={repo}", "-e", f"LN_LIVE_TIMEOUT={TIMEOUT}",
        "-e", f"LN_LIVE_PASSWORD={sessions[sid]['password']}",
        # What the visitor is on, so an app can draw smaller for a phone on mobile data.
        "-e", f"LN_VIEWER={viewer}",
    ]
    if path:
        args += ["-e", f"LIVE_PATH={path}"]
    if MAX_SCREEN:
        args += ["-e", f"LN_LIVE_MAX_SCREEN={MAX_SCREEN}"]
    # The session script from this checkout, so a launcher update takes effect without
    # waiting for a new image.
    here = os.path.join(os.path.dirname(os.path.abspath(__file__)), "session.sh")
    if os.path.isfile(here):
        args += ["-v", f"{here}:/opt/liveniro/live/session.sh:ro"]
    try:
        r = docker(*args, IMAGE, timeout=300)
    except subprocess.TimeoutExpired:
        # A slow image pull or a busy Docker. Without this the session stayed "starting" for good:
        # the reaper skips those, so the seat was never given back and the container, if Docker
        # made it after all, was never stopped.
        r = None
    if r is None or r.returncode != 0:
        with lock:
            sessions.pop(sid, None)
        if r is None:
            print(f"[launcher] docker run for {repo} took longer than 5 minutes; giving the seat back",
                  file=sys.stderr)
            try:
                docker("rm", "-f", PREFIX + sid, timeout=60)
            except subprocess.TimeoutExpired:
                pass  # main() clears labelled leftovers on the next start
        else:
            print(r.stderr, file=sys.stderr)
        return None, "The session could not be started."
    sessions[sid]["starting"] = False
    threading.Thread(target=fetch_previews, args=(repo,), daemon=True).start()
    return sid, None


def stop(sid, why="The session's time is up."):
    with lock:
        s = sessions.pop(sid, None)
    if s:
        try:
            logs = docker("logs", "--tail", "25", s["container"], timeout=15)
            tail = (logs.stdout + logs.stderr)[-4000:]
        except subprocess.TimeoutExpired:
            tail = ""
        ended[sid] = (time.time(), why, tail)
        # The seat is free from here; the container goes even if reading its log was too slow.
        try:
            docker("rm", "-f", s["container"], timeout=60)
        except subprocess.TimeoutExpired:
            print(f"[launcher] couldn't remove {s['container']} in time; the next launcher start clears it",
                  file=sys.stderr)
    for old in [k for k, v in ended.items() if time.time() - v[0] > 3600]:
        ended.pop(old, None)


def reap(sid, s, now):
    """One reaper check of one session."""
    if s.get("starting"):
        return
    if s["ready_at"] is None and stream_up(s["port"]):
        s["ready_at"] = now
    if not running(s["container"]):
        stop(sid, "The project stopped before it could be shown: it failed to build or start."
                  if s["ready_at"] is None else "The app stopped.")
    elif s["ready_at"] is None and now - s["started"] > BUILD_TIMEOUT:
        stop(sid, f"The build took longer than {BUILD_TIMEOUT // 60} minutes.")
    elif s["ready_at"] is not None and now - s["ready_at"] > TIMEOUT + 30:
        stop(sid)


def reaper():
    """Stop sessions that ended, built for too long, or ran past their time."""
    while True:
        time.sleep(10)
        now = time.time()
        for sid, s in list(sessions.items()):
            # One slow or failed Docker call (an inspect that times out while Docker is busy) used to
            # end this thread for good: /healthz still said ok, but no session was ever stopped again,
            # so every seat stayed taken until the launcher was restarted. Now it waits for the next round.
            try:
                reap(sid, s, now)
            except Exception as e:  # noqa: BLE001 - the reaper must outlive any one bad check
                print(f"[launcher] reaper: checking {s.get('container')} failed ({e!r}); trying again",
                      file=sys.stderr)


def page(title, body, refresh=None):
    meta = f'<meta http-equiv="refresh" content="{refresh}">' if refresh else ""
    return f"""<!doctype html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width">{meta}
<title>{html.escape(title)} · LiveNiro</title>
<link href="https://fonts.googleapis.com/css2?family=Geist:wght@400;500;600&family=Geist+Mono&display=swap" rel="stylesheet">
<style>body{{font:400 16px/1.6 Geist,system-ui,sans-serif;background:radial-gradient(700px 380px at 80% -10%,#1a2350 0%,transparent 70%),#050608;color:#eceef2;max-width:720px;margin:12vh auto;padding:0 24px;min-height:70vh}}
h1{{font-size:30px;font-weight:600;letter-spacing:-0.03em}}a{{color:#9db0ff}}code,pre{{font-family:"Geist Mono",ui-monospace,monospace;background:#0f1218;border:1px solid #232833;border-radius:6px;padding:2px 6px}}
pre{{padding:14px 16px;white-space:pre-wrap;color:#c9ced8;max-height:40vh;overflow:auto}}.dim{{color:#7d8496}}</style>
</head><body>{body}</body></html>"""


WAITING_PAGE = """<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Building {{NAME}} · LiveNiro</title>
<link rel="preconnect" href="https://fonts.googleapis.com"><link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link href="https://fonts.googleapis.com/css2?family=Geist:wght@400;500;600&family=Geist+Mono&display=swap" rel="stylesheet">
<style>
  :root {
    --night: #050608; --surface: #0f1218; --line: #232833; --paper: #eceef2; --mist: #b6bccb; --quiet: #7d8496;
    --signal: #6f8cff; --mint: #7ee787;
    --sans: Geist, "Segoe UI", system-ui, sans-serif;
    --mono: "Geist Mono", ui-monospace, monospace;
  }
  * { box-sizing: border-box; }
  html { background: var(--night); }
  body { margin: 0; min-height: 100vh; color: var(--paper); font: 400 17px/1.6 var(--sans);
         background: radial-gradient(900px 520px at 85% -8%, #18214d 0%, transparent 70%), var(--night); }
  main { max-width: 760px; margin: 0 auto; padding: clamp(40px, 9vh, 96px) 28px 56px; }
  .brand { display: inline-flex; align-items: center; gap: 9px; color: var(--mist); font-weight: 600; font-size: 15px;
           text-decoration: none; }
  .brand svg { width: 18px; height: 18px; }
  .owner { margin: 44px 0 0; color: var(--quiet); font-size: 17px; font-weight: 500; }
  h1 { margin: 2px 0 0; font: 600 clamp(44px, 8vw, 80px)/1.0 var(--sans); letter-spacing: -0.045em; overflow-wrap: anywhere;
       background: linear-gradient(180deg, #ffffff 10%, #b9c0cd 60%, #7d8597 100%); -webkit-background-clip: text; background-clip: text; color: transparent; }
  .lede { margin: 20px 0 0; max-width: 34em; color: var(--mist); font-size: 18px; }

  .track { position: relative; margin: 64px 0 0; padding-top: 46px; }
  .rail { position: relative; height: 3px; border-radius: 3px; background: var(--line); }
  .fill { position: absolute; inset: 0 auto 0 0; width: 0; border-radius: 3px; background: var(--signal);
          transition: width 0.9s cubic-bezier(.3,.7,.2,1); }
  .rider { position: absolute; top: 46px; left: 0; width: 0; height: 0; transition: left 0.9s cubic-bezier(.3,.7,.2,1); }
  .ball { position: absolute; left: -13px; bottom: 3px; width: 26px; height: 26px; border-radius: 50%;
          background: radial-gradient(circle at 34% 30%, #ffffff 0%, #9db0ff 46%, #3b52c4 100%);
          box-shadow: 0 6px 18px #6f8cff55; animation: hop 1.1s cubic-bezier(.45,0,.55,1) infinite; }
  .rider::after { content: ""; position: absolute; left: -10px; top: -2px; width: 20px; height: 5px; border-radius: 50%;
                  background: #0007; animation: squash 1.1s cubic-bezier(.45,0,.55,1) infinite; }
  @keyframes hop { 0%, 100% { transform: translateY(0) scale(1.08, .92); } 50% { transform: translateY(-22px) scale(.97, 1.03); } }
  @keyframes squash { 0%, 100% { transform: scale(1); opacity: .7; } 50% { transform: scale(.55); opacity: .3; } }
  .steps { display: grid; grid-template-columns: repeat(5, 1fr); margin: 16px 0 0; padding: 0; list-style: none; }
  .steps li { font-size: 14px; color: var(--quiet); text-align: center; }
  .steps li.done { color: var(--mint); }
  .steps li.now { color: var(--paper); font-weight: 600; }

  .status { display: flex; justify-content: space-between; align-items: baseline; gap: 16px; margin: 30px 0 0; }
  .status p { margin: 0; font-size: 21px; font-weight: 600; letter-spacing: -0.02em; }
  .status time { color: var(--quiet); font-variant-numeric: tabular-nums; white-space: nowrap; }
  .tip { margin: 8px 0 0; color: var(--mist); min-height: 1.6em; transition: opacity .5s; }

  figure { margin: 56px 0 0; display: none; }
  .screen { position: relative; aspect-ratio: 16 / 9; border-radius: 14px; overflow: hidden; background: #000;
            box-shadow: 0 0 0 1px var(--line), 0 30px 80px #000000aa; }
  .screen img { position: absolute; inset: 0; width: 100%; height: 100%; object-fit: contain; opacity: 0; transition: opacity .9s; }
  .screen img.on { opacity: 1; }
  figcaption { display: flex; justify-content: space-between; align-items: center; margin-top: 14px; color: var(--quiet); font-size: 15px; }
  figcaption b { color: var(--paper); font-weight: 600; }
  .dots { display: flex; gap: 7px; }
  .dots button { width: 9px; height: 9px; padding: 0; border: 0; border-radius: 50%; background: var(--line); cursor: pointer; }
  .dots button.on { background: var(--signal); }
  .dots button:focus-visible, summary:focus-visible, a:focus-visible { outline: 2px solid var(--signal); outline-offset: 3px; }

  details { margin: 40px 0 0; color: var(--quiet); font-size: 15px; }
  summary { cursor: pointer; width: fit-content; }
  pre { margin: 12px 0 0; padding: 16px 18px; border-radius: 12px; background: var(--surface); border: 1px solid var(--line); color: var(--mist);
        font: 13px/1.6 var(--mono); white-space: pre-wrap; max-height: 32vh; overflow: auto; }
  footer { margin-top: 56px; color: var(--quiet); font-size: 14px; }
  footer a { color: var(--mist); }

  @media (max-width: 560px) {
    .steps li:not(.now) { color: transparent; }
    .status { flex-direction: column; gap: 4px; }
  }
  @media (prefers-reduced-motion: reduce) {
    .ball, .rider::after { animation: none; }
    .fill, .rider, .screen img, .tip { transition: none; }
  }
</style></head>
<body><main>
  <a class="brand" href="https://github.com/Kairo-2081/LiveNiro">
    <svg viewBox="0 0 20 20" aria-hidden="true"><circle cx="10" cy="10" r="9" fill="none" stroke="#6f8cff" stroke-width="2"/><path d="M8 6.5v7l5.5-3.5z" fill="#eceef2"/></svg>
    LiveNiro
  </a>
  <p class="owner">{{OWNER}} /</p>
  <h1>{{NAME}}</h1>
  <p class="lede">is being built from source, just for you. It opens on this page by itself, and it's yours for {{MINUTES}} minutes.</p>

  <section class="track" aria-label="Build progress">
    <div class="rail"><div class="fill" id="fill"></div></div>
    <div class="rider" id="rider"><div class="ball"></div></div>
    <ol class="steps" id="steps">
      <li>Fetch code</li><li>Install tools</li><li>Build</li><li>Start</li><li>Open</li>
    </ol>
  </section>
  <div class="status"><p id="status" aria-live="polite">Fetching the code</p><time id="timer">0:00</time></div>
  <p class="tip" id="tip"></p>

  <figure id="preview">
    <div class="screen" id="frame"></div>
    <figcaption><span>What's inside: <b id="cap"></b></span><span class="dots" id="dots"></span></figcaption>
  </figure>

  <details><summary>Build log</summary><pre id="log">Waiting for the first lines…</pre></details>
  <footer>Run live by <a href="https://github.com/Kairo-2081/LiveNiro">LiveNiro</a>. Every visitor gets a private copy that's deleted afterwards.</footer>
</main>
<script>
"use strict";
const SID = "{{SID}}";
const words = ["Fetching the code", "Installing what it needs", "Compiling", "Opening it on a virtual screen", "Ready, opening it"];
const tips = [
  "Once it opens, tap the sound button in the corner to hear it.",
  "On a phone, tap the screen during a game to bring up on-screen controls.",
  "The first start is the slowest: everything is built from source.",
  "The tab on the left edge of the app has fullscreen and an on-screen keyboard."];
const $ = (id) => document.getElementById(id);
const started = Date.now();
let base = 0, stage = -1, slides = [], slide = 0, tipN = 0, rotator = null;

function setStage(st) {
  stage = st;
  const at = (st + 0.5) / 5 * 100;
  $("fill").style.width = at + "%";
  $("rider").style.left = at + "%";
  [...$("steps").children].forEach((li, i) => li.className = i < st ? "done" : i === st ? "now" : "");
  $("status").textContent = words[st];
}
function tick() {
  const s = base + Math.floor((Date.now() - started) / 1000);
  $("timer").textContent = `${Math.floor(s / 60)}:${String(s % 60).padStart(2, "0")}`;
}
function nextTip() {
  $("tip").style.opacity = 0;
  setTimeout(() => { $("tip").textContent = tips[tipN++ % tips.length]; $("tip").style.opacity = 1; }, 500);
}
function show(i) {
  const imgs = $("frame").children, dots = $("dots").children;
  imgs[slide].classList.remove("on"); dots[slide].classList.remove("on");
  slide = i;
  imgs[slide].classList.add("on"); dots[slide].classList.add("on");
  $("cap").textContent = slides[slide].caption;
}
function showSlides(list) {
  if (slides.length || !list.length) return;
  slides = list;
  // Captions come from file names in the repo, so they go in as text, never as HTML.
  list.forEach((p, i) => {
    const img = document.createElement("img");
    img.src = p.url; img.alt = p.caption;
    if (!i) img.className = "on";
    $("frame").appendChild(img);
    const b = document.createElement("button");
    b.setAttribute("aria-label", "Show " + p.caption);
    if (!i) b.className = "on";
    b.onclick = () => { show(i); clearInterval(rotator); rotator = setInterval(() => show((slide + 1) % slides.length), 6000); };
    $("dots").appendChild(b);
  });
  $("cap").textContent = list[0].caption;
  $("preview").style.display = "block";
  rotator = setInterval(() => show((slide + 1) % slides.length), 6000);
}
async function poll() {
  try {
    const r = await (await fetch(`/api/${SID}`, { cache: "no-store" })).json();
    if (r.state === "ready") { setStage(4); location.href = `/s/${SID}`; return; }
    if (r.state === "ended") { location.reload(); return; }
    if (typeof r.elapsed === "number") base = r.elapsed - Math.floor((Date.now() - started) / 1000);
    if (typeof r.stage === "number" && r.stage !== stage) setStage(r.stage);
    if (r.log) $("log").textContent = r.log;
    if (r.previews) showSlides(r.previews);
  } catch (e) { /* a missed poll is fine */ }
  setTimeout(poll, 1500);
}
setStage(0); nextTip(); setInterval(nextTip, 8000); tick(); setInterval(tick, 1000); poll();
</script>
</body></html>
"""


class Handler(BaseHTTPRequestHandler):
    server_version = "LiveNiro"

    def send(self, code, text, kind="text/html; charset=utf-8", headers=None):
        data = text.encode()
        self.send_response(code)
        self.send_header("Content-Type", kind)
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Cache-Control", "no-store")
        for k, v in (headers or {}).items():
            self.send_header(k, v)
        self.end_headers()
        self.wfile.write(data)

    def host(self):
        return PUBLIC_HOST or (self.headers.get("Host") or "localhost").rsplit(":", 1)[0]

    def proxy(self, s, rest, query):
        """Pass /s/<id>/<rest> to the session's noVNC server: files over HTTP, the stream as a WebSocket."""
        target = "/" + rest + (f"?{query}" if query else "")
        if self.headers.get("Upgrade", "").lower() == "websocket":
            return self.splice(s["port"], target)
        conn = http.client.HTTPConnection("127.0.0.1", s["port"], timeout=15)
        try:
            conn.request("GET", target, headers={"Accept-Encoding": "identity"})
            r = conn.getresponse()
            body = r.read()
        except OSError:
            return self.send(502, page("Not ready", "<h1>The session isn't answering yet.</h1>", refresh=3))
        finally:
            conn.close()
        self.send_response(r.status)
        for k in ("Content-Type", "Last-Modified", "ETag"):
            if r.getheader(k):
                self.send_header(k, r.getheader(k))
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def splice(self, port, target):
        """Hand the visitor's WebSocket to the session as raw bytes, both ways, until either side closes."""
        try:
            up = socket.create_connection(("127.0.0.1", port), timeout=10)
        except OSError:
            return self.send(502, "session unavailable", "text/plain")
        head = [f"GET {target} HTTP/1.1", f"Host: 127.0.0.1:{port}"]
        head += [f"{k}: {v}" for k, v in self.headers.items() if k.lower() != "host"]
        up.sendall(("\r\n".join(head) + "\r\n\r\n").encode("latin-1"))
        client = self.connection
        up.settimeout(None)
        client.settimeout(None)

        def pump(src, dst):
            try:
                while True:
                    data = src.recv(65536)
                    if not data:
                        break
                    dst.sendall(data)
            except OSError:
                pass
            finally:
                for sock in (src, dst):
                    try:
                        sock.shutdown(socket.SHUT_RDWR)
                    except OSError:
                        pass

        back = threading.Thread(target=pump, args=(up, client), daemon=True)
        back.start()
        pump(client, up)
        back.join()
        up.close()
        self.close_connection = True

    def do_GET(self):
        url = urlparse(self.path)
        q = {k: v[0] for k, v in parse_qs(url.query).items()}
        if url.path == "/":
            seats = f"{len(sessions)} of {MAX_SESSIONS} live seats in use."
            return self.send(200, page("Run live", f"<h1>▶ LiveNiro · Run live</h1><p>{seats}</p>"
                                       "<p class=dim>Open a project with <code>/run?repo=owner/name</code>.</p>"))
        if url.path == "/healthz":
            return self.send(200, "ok", "text/plain", headers={"Access-Control-Allow-Origin": "*"})
        if url.path == "/run":
            repo, path = q.get("repo", ""), q.get("path", "").strip("/")
            if not REPO_RE.match(repo) or not PATH_RE.match(path) or ".." in path:
                return self.send(400, page("Bad request", "<h1>That isn't a repository name.</h1>"))
            if not allowed(repo):
                return self.send(403, page("Not allowed", f"<h1>{html.escape(repo)} isn't on this launcher's list.</h1>"
                                           "<p class=dim>Its owner can run their own launcher; see LiveNiro's README.</p>"))
            # Opening the link again (a reload, a second tap) returns to the visitor's own
            # session instead of building another one that takes a seat and the bandwidth.
            name = "ln_" + re.sub(r"[^a-z0-9]+", "_", f"{repo}/{path}".lower()).strip("_")
            jar = http.cookies.SimpleCookie(self.headers.get("Cookie", ""))
            mine = jar[name].value if name in jar else ""
            if mine in sessions and sessions[mine]["repo"] == repo and sessions[mine]["path"] == path:
                return self.send(303, "", headers={"Location": f"/s/{mine}"})
            sid, reason = start(repo, path, viewer_kind(self.headers.get("User-Agent", "")))
            if not sid:
                return self.send(503, page("Busy", f"<h1>Busy</h1><p>{html.escape(reason)}</p>", refresh=30))
            cookie = f"{name}={sid}; Path=/; Max-Age={TIMEOUT + BUILD_TIMEOUT}; HttpOnly; SameSite=Lax"
            return self.send(303, "", headers={"Location": f"/s/{sid}", "Set-Cookie": cookie})
        p = re.match(r"^/s/([A-Za-z0-9_-]+)/(.*)$", url.path)
        if p:
            s = sessions.get(p.group(1))
            if not s:
                return self.send(410, page("Session over", "<h1>This session is over.</h1>"))
            return self.proxy(s, p.group(2), url.query)
        m = re.match(r"^/(s|api)/([A-Za-z0-9_-]+)$", url.path)
        if m:
            kind, sid = m.groups()
            s = sessions.get(sid)
            state = "ended" if not s else ("ready" if (s["ready_at"] or stream_up(s["port"])) else "building")
            if s and state == "ready" and not s["ready_at"]:
                s["ready_at"] = time.time()
            if kind == "api":
                info = {"state": state}
                if s and state == "building":
                    logs = docker("logs", "--tail", "200", s["container"], timeout=15)
                    text = logs.stdout + logs.stderr
                    info.update(stage=build_stage(text), stages=STAGES,
                                elapsed=int(time.time() - s["started"]),
                                log="\n".join(text.strip().splitlines()[-14:])[-3000:],
                                previews=[{"url": u, "caption": c} for u, c in previews.get(s["repo"].lower(), (0, []))[1]])
                return self.send(200, json.dumps(info), "application/json")
            if state == "ended":
                why, tail = (ended.get(sid) or (0, "This session is over.", ""))[1:]
                body = f"<h1>Session over</h1><p>{html.escape(why)}</p>"
                if tail.strip():
                    body += f"<p class=dim>The last lines it printed:</p><pre>{html.escape(tail)}</pre>"
                return self.send(410, page("Session over", body))
            if state == "ready":
                vnc = SESSION_URL.format(sid=sid, host=self.host(), port=s["port"], password=s["password"])
                return self.send(303, "", headers={"Location": vnc})
            owner, name = s["repo"].split("/", 1)
            return self.send(200, WAITING_PAGE.replace("{{OWNER}}", html.escape(owner)).replace("{{NAME}}", html.escape(name))
                             .replace("{{SID}}", sid).replace("{{MINUTES}}", str(TIMEOUT // 60)))
        return self.send(404, page("Not found", "<h1>Not found</h1>"))

    def do_HEAD(self):
        """Answer HEAD on the health check: uptime monitors and status badges (shields.io among them)
        check with HEAD, and without this they got 501 and showed the launcher as offline."""
        if urlparse(self.path).path == "/healthz":
            self.send_response(200)
            self.send_header("Content-Type", "text/plain")
            self.send_header("Content-Length", "2")
            self.send_header("Cache-Control", "no-store")
            self.send_header("Access-Control-Allow-Origin", "*")
            self.end_headers()
            return
        self.send_response(405)
        self.send_header("Allow", "GET")
        self.send_header("Content-Length", "0")
        self.end_headers()

    def log_message(self, fmt, *args):
        sys.stderr.write("[launcher] " + (fmt % args) + "\n")


def caddyfile():
    """live/Caddyfile, without the email line when LIVE_EMAIL isn't set (Caddy refuses an empty one)."""
    here = os.path.join(os.path.dirname(os.path.abspath(__file__)), "Caddyfile")
    with open(here) as f:
        text = f.read()
    if not EMAIL:
        text = re.sub(r"\{\n\s*email \{\$LIVE_EMAIL\}\n\}\n", "", text)
    return text


def start_caddy():
    """Serve the launcher over HTTPS on LIVE_DOMAIN: Caddy in a container, on the host's network."""
    if not re.fullmatch(r"[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)*", DOMAIN):
        sys.exit(f"LIVE_DOMAIN must be a host name like live.example.com, not {DOMAIN!r}")
    state = os.path.join(os.path.expanduser("~"), ".cache", "liveniro")
    os.makedirs(state, exist_ok=True)
    path = os.path.join(state, "Caddyfile")
    with open(path, "w") as f:
        f.write(caddyfile())
    docker("rm", "-f", CADDY, timeout=60)
    r = docker("run", "-d", "--name", CADDY, "--restart", "unless-stopped", "--network", "host",
               "-v", f"{path}:/etc/caddy/Caddyfile:ro",
               "-v", "liveniro-caddy-data:/data", "-v", "liveniro-caddy-config:/config",
               "-e", f"LIVE_DOMAIN={DOMAIN}", "-e", f"LIVE_PORT={PORT}", "-e", f"LIVE_EMAIL={EMAIL}",
               CADDY_IMAGE, timeout=600)
    if r.returncode != 0:
        sys.exit("Couldn't start Caddy for HTTPS:\n" + (r.stderr or r.stdout).strip()
                 + "\nPorts 80 and 443 must be free (stop any other web server) and Docker must run on Linux.")
    time.sleep(2)
    state_ = docker("inspect", "-f", "{{.State.Running}}", CADDY, timeout=30).stdout.strip()
    if state_ != "true":
        logs = docker("logs", "--tail", "15", CADDY, timeout=30)
        sys.exit("Caddy stopped right after starting:\n" + (logs.stdout + logs.stderr).strip())
    if DOMAIN == "localhost":
        print("[launcher] HTTPS: https://localhost, with Caddy's own test certificate", file=sys.stderr)
    else:
        print(f"[launcher] HTTPS: https://{DOMAIN} (Caddy gets the certificate on the first visit;"
              f" DNS for {DOMAIN} must point here and ports 80 and 443 must be open)", file=sys.stderr)


def main():
    if not ALLOW:
        sys.exit("LIVE_ALLOW is required: the repos this launcher may run, e.g. LIVE_ALLOW=your-name/*")
    # Containers left by an earlier run of the launcher are orphans now.
    left = docker("ps", "-aq", "--filter", "label=liveniro.live=1").stdout.split()
    if left:
        docker("rm", "-f", *left)
    if DOMAIN:
        start_caddy()
    threading.Thread(target=reaper, daemon=True).start()
    print(f"[launcher] Listening on {BIND}:{PORT}; allowed: {', '.join(ALLOW)}; {MAX_SESSIONS} seats", file=sys.stderr)
    ThreadingHTTPServer((BIND, PORT), Handler).serve_forever()


if __name__ == "__main__":
    main()
