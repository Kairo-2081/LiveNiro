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
  LIVE_SESSION_URL   where visitors are sent once the app is up; {sid}, {host}, {port} and
                     {password} are filled in. The default serves it through this launcher.
  LIVE_SESSION_BIND  address session ports listen on (default 127.0.0.1; 0.0.0.0 exposes them)
"""
import html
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
PUBLIC_HOST = os.environ.get("LIVE_PUBLIC_HOST", "")
SESSION_BIND = os.environ.get("LIVE_SESSION_BIND", "127.0.0.1")
LO, HI = (int(x) for x in os.environ.get("LIVE_PORTS", "6100-6119").split("-"))
MAX_SESSIONS = int(os.environ.get("LIVE_MAX_SESSIONS", "3"))
TIMEOUT = int(os.environ.get("LIVE_TIMEOUT", "600"))
BUILD_TIMEOUT = int(os.environ.get("LIVE_BUILD_TIMEOUT", "900"))
CPUS = os.environ.get("LIVE_CPUS", "2")
MEMORY = os.environ.get("LIVE_MEMORY", "4g")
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
                if name.endswith(".gif") and item.get("download_url"):
                    words = re.sub(r"^.*?-\d+-", "", name[:-4]).replace("-", " ")
                    found.append((item["download_url"], words[:1].upper() + words[1:]))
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


def start(repo, path):
    """Start a session, or return (None, reason)."""
    with lock:
        if len(sessions) >= MAX_SESSIONS:
            return None, f"All {MAX_SESSIONS} live seats are in use. Try again in a few minutes."
        port = free_port()
        if port is None:
            return None, "No free port for a new session."
        sid = secrets.token_urlsafe(9)
        sessions[sid] = {"repo": repo, "path": path, "port": port, "container": PREFIX + sid,
                         "password": secrets.token_urlsafe(6),  # VNC uses 8 characters
                         "started": time.time(), "ready_at": None}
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
    ]
    if path:
        args += ["-e", f"LIVE_PATH={path}"]
    r = docker(*args, IMAGE, timeout=300)
    if r.returncode != 0:
        with lock:
            sessions.pop(sid, None)
        print(r.stderr, file=sys.stderr)
        return None, "The session could not be started."
    threading.Thread(target=fetch_previews, args=(repo,), daemon=True).start()
    return sid, None


def stop(sid, why="The session's time is up."):
    with lock:
        s = sessions.pop(sid, None)
    if s:
        logs = docker("logs", "--tail", "25", s["container"], timeout=15)
        ended[sid] = (time.time(), why, (logs.stdout + logs.stderr)[-4000:])
        docker("rm", "-f", s["container"], timeout=60)
    for old in [k for k, v in ended.items() if time.time() - v[0] > 3600]:
        ended.pop(old, None)


def reaper():
    """Stop sessions that ended, built for too long, or ran past their time."""
    while True:
        time.sleep(10)
        now = time.time()
        for sid, s in list(sessions.items()):
            if s["ready_at"] is None and stream_up(s["port"]):
                s["ready_at"] = now
            if not running(s["container"]):
                stop(sid, "The project stopped before it could be shown: it failed to build or start."
                          if s["ready_at"] is None else "The app stopped.")
            elif s["ready_at"] is None and now - s["started"] > BUILD_TIMEOUT:
                stop(sid, f"The build took longer than {BUILD_TIMEOUT // 60} minutes.")
            elif s["ready_at"] is not None and now - s["ready_at"] > TIMEOUT + 30:
                stop(sid)


def page(title, body, refresh=None):
    meta = f'<meta http-equiv="refresh" content="{refresh}">' if refresh else ""
    return f"""<!doctype html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width">{meta}
<title>{html.escape(title)} · LiveNiro</title>
<style>body{{font-family:system-ui,sans-serif;background:#0d0a1a;color:#ede9fe;max-width:720px;margin:12vh auto;padding:0 24px}}
h1{{font-size:28px}}a{{color:#f472b6}}code,pre{{background:#1c1633;border-radius:6px;padding:2px 6px}}
pre{{padding:12px;white-space:pre-wrap;color:#c4b5fd;max-height:40vh;overflow:auto}}.dim{{color:#a5a0c0}}</style>
</head><body>{body}</body></html>"""


WAITING_PAGE = """<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Starting {{REPO}} · LiveNiro</title>
<style>
  :root { --bg:#0d0a1a; --card:#1a1530; --ink:#ede9fe; --dim:#a5a0c0; --pink:#f472b6; --violet:#8b5cf6; --teal:#2dd4bf; }
  * { box-sizing: border-box; }
  body { margin:0; min-height:100vh; background: radial-gradient(1200px 600px at 80% -10%, #2a1650 0%, var(--bg) 60%); color:var(--ink);
         font-family: system-ui, -apple-system, "Segoe UI", sans-serif; display:flex; justify-content:center; }
  main { width:min(960px, 100%); padding: 6vh 22px 40px; }
  .eyebrow { color:var(--pink); font-weight:700; letter-spacing:.12em; font-size:13px; text-transform:uppercase; }
  h1 { font-size: clamp(26px, 4vw, 40px); margin:6px 0 4px; overflow-wrap:anywhere; }
  .sub { color:var(--dim); margin:0 0 26px; }
  .stage-wrap { display:grid; grid-template-columns: 140px 1fr; gap:26px; align-items:center; background:var(--card);
                border-radius:22px; padding:22px 26px; box-shadow:0 20px 60px #0007; }
  .ballbox { position:relative; height:120px; }
  .ball { position:absolute; left:50%; width:42px; height:42px; margin-left:-21px; border-radius:50%;
          background: radial-gradient(circle at 32% 30%, #ffb4dc, var(--pink) 45%, #b8327a);
          animation: bounce 0.9s cubic-bezier(.5,0,.5,1) infinite; }
  .shadow { position:absolute; left:50%; bottom:4px; width:46px; height:10px; margin-left:-23px; border-radius:50%;
            background:#0008; animation: shadow 0.9s cubic-bezier(.5,0,.5,1) infinite; }
  @keyframes bounce { 0%,100% { top:0; transform:scale(1,1); } 45% { transform:scale(.95,1.06); }
                      88% { top:72px; transform:scale(1.14,.86); } }
  @keyframes shadow { 0%,100% { transform:scale(.45); opacity:.35; } 88% { transform:scale(1); opacity:.8; } }
  .steps { display:flex; gap:6px; margin-bottom:14px; flex-wrap:wrap; }
  .step { flex:1; min-width:84px; font-size:13px; color:var(--dim); }
  .step i { display:block; height:6px; border-radius:6px; background:#2b2547; margin-bottom:7px; overflow:hidden; position:relative; }
  .step.done i { background:var(--teal); }
  .step.now i::after { content:""; position:absolute; inset:0; background:linear-gradient(90deg, transparent, var(--pink), transparent);
                       animation: sweep 1.2s linear infinite; }
  .step.now { color:var(--ink); font-weight:700; }
  .step.done { color:var(--teal); }
  @keyframes sweep { from { transform:translateX(-100%); } to { transform:translateX(100%); } }
  .status { font-size:20px; font-weight:700; margin:0; }
  .timer { color:var(--dim); font-variant-numeric: tabular-nums; margin-top:4px; }
  .tip { margin-top:14px; color:#c4b5fd; min-height:1.4em; transition:opacity .4s; }
  .preview { margin-top:22px; background:var(--card); border-radius:22px; overflow:hidden; box-shadow:0 20px 60px #0007; display:none; }
  .preview .head { display:flex; justify-content:space-between; align-items:center; padding:14px 20px; color:var(--dim); font-size:14px; }
  .preview .head b { color:var(--ink); font-size:16px; }
  .preview .frame { position:relative; aspect-ratio:16/9; background:#000; }
  .preview img { position:absolute; inset:0; width:100%; height:100%; object-fit:contain; opacity:0; transition:opacity .8s; }
  .preview img.on { opacity:1; }
  .dots { display:flex; gap:6px; }
  .dots span { width:8px; height:8px; border-radius:50%; background:#3b335e; }
  .dots span.on { background:var(--pink); }
  details { margin-top:18px; color:var(--dim); }
  summary { cursor:pointer; }
  pre { background:#120e22; border-radius:12px; padding:14px; white-space:pre-wrap; color:#c4b5fd; font-size:12.5px; max-height:34vh; overflow:auto; }
  @media (max-width:560px) { .stage-wrap { grid-template-columns:1fr; } .ballbox { height:100px; } }
  @media (prefers-reduced-motion: reduce) { .ball, .shadow, .step.now i::after { animation:none; } }
</style></head>
<body><main>
  <div class="eyebrow">▶ Run live · LiveNiro</div>
  <h1>Starting {{REPO}}</h1>
  <p class="sub">The real project is being built just for you. This page opens it by itself; you'll get {{MINUTES}} minutes with it.</p>
  <section class="stage-wrap">
    <div class="ballbox"><div class="ball"></div><div class="shadow"></div></div>
    <div>
      <div class="steps" id="steps"></div>
      <p class="status" id="status">Getting ready…</p>
      <div class="timer" id="timer">0:00</div>
      <div class="tip" id="tip"></div>
    </div>
  </section>
  <section class="preview" id="preview">
    <div class="head"><span>While you wait · <b id="cap"></b></span><div class="dots" id="dots"></div></div>
    <div class="frame" id="frame"></div>
  </section>
  <details><summary>Show build log</summary><pre id="log"></pre></details>
</main>
<script>
"use strict";
const SID = "{{SID}}";
const words = ["Fetching the code", "Installing what it needs", "Compiling", "Opening it on a virtual screen", "Ready! Opening it…"];
const tips = [
  "Tip: tap 🔈 Tap for sound once it opens; browsers only play sound after a tap.",
  "Tip: on a phone, tap the screen during a game for on-screen controls.",
  "The first start takes longest; the app is built from source, the way its author runs it.",
  "This runs in its own sandbox, made just for you and deleted afterwards.",
  "Tip: the noVNC tab on the left edge has fullscreen and an on-screen keyboard.",
  "Made with LiveNiro: any GitHub project, live in the browser."];
const start = Date.now();
let elapsedBase = 0, stage = -1, slides = [], slide = 0, tipN = 0;
const $ = (id) => document.getElementById(id);

function drawSteps(st, names) {
  $("steps").innerHTML = names.map((n, i) => `<div class="step ${i < st ? "done" : i === st ? "now" : ""}"><i></i>${n}</div>`).join("");
}
function tick() {
  const s = elapsedBase + Math.floor((Date.now() - start) / 1000);
  $("timer").textContent = `${Math.floor(s / 60)}:${String(s % 60).padStart(2, "0")} so far`;
}
function nextTip() {
  $("tip").style.opacity = 0;
  setTimeout(() => { $("tip").textContent = tips[tipN++ % tips.length]; $("tip").style.opacity = 1; }, 400);
}
function showSlides(list) {
  if (slides.length || !list.length) return;
  slides = list;
  $("frame").innerHTML = list.map((p, i) => `<img src="${p.url}" alt="${p.caption}" class="${i ? "" : "on"}">`).join("");
  $("dots").innerHTML = list.map((_, i) => `<span class="${i ? "" : "on"}"></span>`).join("");
  $("cap").textContent = list[0].caption;
  $("preview").style.display = "block";
  setInterval(() => {
    const imgs = $("frame").querySelectorAll("img"), dots = $("dots").querySelectorAll("span");
    imgs[slide].classList.remove("on"); dots[slide].classList.remove("on");
    slide = (slide + 1) % slides.length;
    imgs[slide].classList.add("on"); dots[slide].classList.add("on");
    $("cap").textContent = slides[slide].caption;
  }, 6000);
}
async function poll() {
  try {
    const r = await (await fetch(`/api/${SID}`, { cache: "no-store" })).json();
    if (r.state === "ready") { $("status").textContent = words[4]; drawSteps(5, ["Cloning", "Installing", "Building", "Starting", "Ready"]); location.href = `/s/${SID}`; return; }
    if (r.state === "ended") { location.reload(); return; }
    if (typeof r.elapsed === "number") elapsedBase = r.elapsed - Math.floor((Date.now() - start) / 1000);
    if (r.stages && r.stage !== stage) { stage = r.stage; drawSteps(stage, r.stages); $("status").textContent = words[stage]; }
    if (r.log !== undefined) $("log").textContent = r.log;
    if (r.previews) showSlides(r.previews);
  } catch (e) { /* a missed poll is fine; try again */ }
  setTimeout(poll, 1500);
}
drawSteps(0, ["Cloning", "Installing", "Building", "Starting", "Ready"]);
nextTip(); setInterval(nextTip, 7000);
tick(); setInterval(tick, 1000);
poll();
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
            return self.send(200, "ok", "text/plain")
        if url.path == "/run":
            repo, path = q.get("repo", ""), q.get("path", "").strip("/")
            if not REPO_RE.match(repo) or not PATH_RE.match(path) or ".." in path:
                return self.send(400, page("Bad request", "<h1>That isn't a repository name.</h1>"))
            if not allowed(repo):
                return self.send(403, page("Not allowed", f"<h1>{html.escape(repo)} isn't on this launcher's list.</h1>"
                                           "<p class=dim>Its owner can run their own launcher; see LiveNiro's README.</p>"))
            sid, reason = start(repo, path)
            if not sid:
                return self.send(503, page("Busy", f"<h1>Busy</h1><p>{html.escape(reason)}</p>", refresh=30))
            return self.send(303, "", headers={"Location": f"/s/{sid}"})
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
            return self.send(200, WAITING_PAGE.replace("{{REPO}}", html.escape(s["repo"]))
                             .replace("{{SID}}", sid).replace("{{MINUTES}}", str(TIMEOUT // 60)))
        return self.send(404, page("Not found", "<h1>Not found</h1>"))

    def log_message(self, fmt, *args):
        sys.stderr.write("[launcher] " + (fmt % args) + "\n")


def main():
    if not ALLOW:
        sys.exit("LIVE_ALLOW is required: the repos this launcher may run, e.g. LIVE_ALLOW=your-name/*")
    # Containers left by an earlier run of the launcher are orphans now.
    left = docker("ps", "-aq", "--filter", "label=liveniro.live=1").stdout.split()
    if left:
        docker("rm", "-f", *left)
    threading.Thread(target=reaper, daemon=True).start()
    print(f"[launcher] Listening on :{PORT}; allowed: {', '.join(ALLOW)}; {MAX_SESSIONS} seats", file=sys.stderr)
    ThreadingHTTPServer(("0.0.0.0", PORT), Handler).serve_forever()


if __name__ == "__main__":
    main()
