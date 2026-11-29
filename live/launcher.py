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
    "/s/{sid}/vnc.html?autoconnect=1&resize=scale&reconnect=1&path=s/{sid}/websockify&password={password}")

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
                return self.send(200, json.dumps({"state": state}), "application/json")
            if state == "ended":
                why, tail = (ended.get(sid) or (0, "This session is over.", ""))[1:]
                body = f"<h1>Session over</h1><p>{html.escape(why)}</p>"
                if tail.strip():
                    body += f"<p class=dim>The last lines it printed:</p><pre>{html.escape(tail)}</pre>"
                return self.send(410, page("Session over", body))
            if state == "ready":
                vnc = SESSION_URL.format(sid=sid, host=self.host(), port=s["port"], password=s["password"])
                return self.send(303, "", headers={"Location": vnc})
            logs = docker("logs", "--tail", "12", s["container"], timeout=15)
            tail = html.escape((logs.stdout + logs.stderr)[-3000:])
            mins = int((time.time() - s["started"]) // 60)
            return self.send(200, page("Starting", f"<h1>Building {html.escape(s['repo'])} …</h1>"
                                       f"<p class=dim>{mins} min so far. The first start of a big project can take a few minutes;"
                                       f" this page opens the app by itself. You get {TIMEOUT // 60} minutes with it.</p>"
                                       f"<pre>{tail}</pre>", refresh=5))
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
