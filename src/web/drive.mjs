// LiveNiro web driver: opens the app in a full-screen Chrome on the virtual screen, waits for the
// recording to start, then plays the input script (or tours the site's pages on its own) and marks
// where each scene starts. liveniro.sh does the recording; this file only drives the browser.
//
// Environment: LN_URL, LN_TMP, LN_WEB_PAGES, SCREEN_W, SCREEN_H, LN_CHROME (optional), PROJECT_DIR.
// Files in LN_TMP: web-script.txt / web-script-kind (in), web-go (in), web-marks.tsv / web-done (out),
// web-failed (out: why the script failed; liveniro.sh then fails the run).
import { chromium } from "playwright-core";
import { execSync } from "node:child_process";
import fs from "node:fs";
import path from "node:path";

const TMP = process.env.LN_TMP;
const BASE = process.env.LN_URL;
const W = Number(process.env.SCREEN_W || 1600);
const H = Number(process.env.SCREEN_H || 900);
const MAX_PAGES = Number(process.env.LN_WEB_PAGES || 6);
const script = fs.readFileSync(path.join(TMP, "web-script.txt"), "utf8");
const kind = fs.readFileSync(path.join(TMP, "web-script-kind"), "utf8").trim();
const marks = path.join(TMP, "web-marks.tsv");
const log = (...a) => console.log("[liveniro-web]", ...a);
const sleep = (s) => new Promise((r) => setTimeout(r, s * 1000));
const now = () => (Date.now() / 1000).toFixed(3);
const mark = (title) => { fs.appendFileSync(marks, `${title.replace(/\t|\n/g, " ").slice(0, 60)}\t${now()}\n`); log("scene:", title); };

function chromePath() {
  if (process.env.LN_CHROME) return process.env.LN_CHROME;
  for (const p of ["/usr/bin/google-chrome", "/usr/bin/google-chrome-stable", "/usr/bin/chromium", "/usr/bin/chromium-browser"]) {
    if (fs.existsSync(p)) return p;
  }
  return undefined; // let Playwright use its own download, if one was installed
}

// A visible pointer: Playwright's mouse moves are real page events but draw nothing on screen.
const POINTER = `
  window.addEventListener('DOMContentLoaded', () => {
    const d = document.createElement('div');
    d.id = '__liveniro_pointer';
    Object.assign(d.style, { position: 'fixed', left: '0', top: '0', width: '22px', height: '22px', marginLeft: '-11px',
      marginTop: '-11px', borderRadius: '50%', background: 'rgba(236,72,153,0.35)', border: '2px solid #ec4899',
      zIndex: '2147483647', pointerEvents: 'none', transition: 'transform 60ms linear, width 120ms, height 120ms',
      transform: 'translate(-100px,-100px)', boxShadow: '0 0 0 2px rgba(255,255,255,0.6)' });
    document.documentElement.appendChild(d);
    addEventListener('mousemove', e => { d.style.transform = 'translate(' + e.clientX + 'px,' + e.clientY + 'px)'; }, true);
    addEventListener('mousedown', () => { d.style.background = 'rgba(236,72,153,0.8)'; }, true);
    addEventListener('mouseup', () => { d.style.background = 'rgba(236,72,153,0.35)'; }, true);
  });`;

const KEYS = { Return: "Enter", Up: "ArrowUp", Down: "ArrowDown", Left: "ArrowLeft", Right: "ArrowRight",
  space: "Space", BackSpace: "Backspace", Escape: "Escape", Tab: "Tab", Delete: "Delete", Home: "Home", End: "End",
  Page_Up: "PageUp", Page_Down: "PageDown" };
const key = (k) => k.split("+").map((p) => ({ ctrl: "Control", alt: "Alt", shift: "Shift", super: "Meta" }[p] || KEYS[p] || p)).join("+");

let mouse = { x: W / 2, y: H / 2 };
async function glide(page, x, y) {
  const steps = Math.max(8, Math.round(Math.hypot(x - mouse.x, y - mouse.y) / 18));
  await page.mouse.move(x, y, { steps });
  mouse = { x, y };
}
async function target(page, sel) {
  const loc = page.locator(sel).first();
  await loc.scrollIntoViewIfNeeded({ timeout: 8000 }).catch((e) => {
    throw e.name === "TimeoutError" ? new Error(`nothing on the page matches "${sel}" after 8 s`) : e;
  });
  const b = await loc.boundingBox();
  if (!b) throw new Error(`no visible element for "${sel}"`);
  return { x: b.x + b.width / 2, y: b.y + b.height / 2 };
}
async function smoothScroll(page, px, seconds = 2) {
  const steps = Math.max(1, Math.round(seconds * 30));
  for (let i = 0; i < steps; i++) { await page.mouse.wheel(0, px / steps); await sleep(seconds / steps); }
}
async function scrollThrough(page) {
  const room = await page.evaluate(() => document.documentElement.scrollHeight - innerHeight);
  if (room > 40) { await smoothScroll(page, Math.min(room, 2400), Math.min(3.5, 1 + room / 900)); await sleep(0.6); }
}
const url = (p) => new URL(p, BASE).toString();

// The text a visitor can read on the page, frames included. It comes from the page itself rather
// than from OCR, so small or styled text is never misread.
async function pageText(page) {
  const parts = await Promise.all(page.frames().map((f) => f.evaluate(() => document.body?.innerText || "").catch(() => "")));
  return parts.join(" ").replace(/\s+/g, " ").trim();
}
// expect text=<text> [seconds]: same form as in desktop scripts. liveniro.sh has already refused
// malformed lines (expect_setup in input.sh).
async function expectText(page, arg) {
  const m = arg.match(/^text=(?:"([^"]+)"|(\S+))(?:\s+(\d+(?:\.\d+)?))?$/);
  if (!m) throw new Error(`can't read "expect ${arg}"`);
  const want = (m[1] ?? m[2]).replace(/\s+/g, " "), seconds = Number(m[3] ?? 5);
  const deadline = Date.now() + seconds * 1000;
  for (;;) {
    const text = await pageText(page);
    if (text.includes(want)) return want;
    if (Date.now() >= deadline) throw new Error(`"${want}" was not on the page within ${seconds} s; read: "${text.slice(0, 200)}"`);
    await sleep(0.25);
  }
}

// Steps that must work: when one can't, the recording doesn't show what the script describes.
const MUST_WORK = new Set(["open", "click", "hover", "fill", "expect"]);
async function fail(message) {
  log(message);
  fs.writeFileSync(path.join(TMP, "web-failed"), message);
  await new Promise(() => {});   // liveniro.sh reads the file and stops the browser
}

async function run(page, line, n) {
  // Comments are "# text" at the start of a line or " # text" after a command. A '#' with no space
  // after it is content, not a comment: CSS selectors (#email) and text (C#) keep it.
  line = line.replace(/\s#\s.*$/, "").trim();
  if (!line || /^#(\s|$)/.test(line)) return;
  const [cmd, ...rest] = line.split(/\s+/);
  const arg = line.slice(cmd.length).trim();
  try {
    switch (cmd) {
      case "wait": await sleep(Number(rest[0])); break;
      case "open": await page.goto(url(arg), { waitUntil: "load", timeout: 60000 }); await sleep(0.4); break;
      case "click":
        if (/^\d+\s+\d+$/.test(arg)) { await glide(page, +rest[0], +rest[1]); await page.mouse.click(+rest[0], +rest[1]); }
        else { const p = await target(page, arg); await glide(page, p.x, p.y); await sleep(0.15); await page.mouse.click(p.x, p.y); }
        await sleep(0.3); break;
      case "hover": { const p = await target(page, arg); await glide(page, p.x, p.y); break; }
      case "move": await glide(page, +rest[0], +rest[1]); break;
      case "fill": {
        // fill <selector> <text>: the selector is the first word, or a quoted string.
        const m = arg.match(/^"([^"]+)"\s+(.*)$|^'([^']+)'\s+(.*)$|^(\S+)\s+(.*)$/);
        if (!m) throw new Error("fill needs a selector and text");
        const sel = m[1] || m[3] || m[5], text = m[2] ?? m[4] ?? m[6];
        const p = await target(page, sel); await glide(page, p.x, p.y); await page.mouse.click(p.x, p.y);
        await page.keyboard.type(text, { delay: 55 }); break;
      }
      case "type": await page.keyboard.type(arg, { delay: 55 }); break;
      case "key": await page.keyboard.press(key(rest[0])); await sleep(0.2); break;
      case "hold": await page.keyboard.down(key(rest[0])); await sleep(Number(rest[1])); await page.keyboard.up(key(rest[0])); break;
      case "expect": log(`line ${n}: saw "${await expectText(page, arg)}" on the page`); break;
      case "scroll": await smoothScroll(page, Number(rest[0] || 600), Number(rest[1] || 1.5)); break;
      case "restart": await page.goto(BASE, { waitUntil: "load", timeout: 60000 }); break;
      case "sh": execSync(arg, { cwd: process.env.PROJECT_DIR, stdio: "inherit", shell: "/bin/bash" }); break;
      case "focus": break; // one browser window: nothing to switch to
      default: log(`line ${n}: unknown command "${cmd}" (ignored)`);
    }
  } catch (e) {
    const why = `${cmd} failed: ${e.message.split("\n")[0]}`;
    if (MUST_WORK.has(cmd)) await fail(`Input script line ${n}: ${why}`);
    log(`line ${n}: ${why}`);
  }
}

// "/", "/index.html" and "/index.php" are the same page; so are "/about" and "/about/".
const norm = (u) => { const x = new URL(u); return x.pathname.replace(/\/index\.(html?|php)$/, "/").replace(/(.)\/$/, "$1") + x.search; };

// Same-origin pages linked from the home page, for the automatic tour.
async function discover(page) {
  const origin = new URL(BASE).origin;
  const links = await page.$$eval("a[href]", (as) => as.map((a) => ({ href: a.href, text: (a.innerText || a.title || "").trim() })));
  const seen = new Set([norm(page.url())]);
  const out = [];
  for (const { href, text } of links) {
    let u; try { u = new URL(href); } catch { continue; }
    if (u.origin !== origin || /\.(pdf|zip|png|jpe?g|gif|svg|mp4|webm|tar|gz|exe|dmg)$/i.test(u.pathname)) continue;
    const key = norm(u.toString());
    if (seen.has(key)) continue;
    seen.add(key);
    out.push({ href: u.toString(), text: text.split("\n")[0].slice(0, 40) });
    if (out.length >= MAX_PAGES - 1) break;
  }
  return out;
}
const pageTitle = async (page, fallback) => {
  const t = (await page.title().catch(() => "")).trim();
  return fallback || t || new URL(page.url()).pathname;
};

// App mode (--app=URL) opens a window with no tabs, address bar or menus: just the page.
// It needs a persistent context, whose first page is that app window.
const context = await chromium.launchPersistentContext(path.join(TMP, "web-profile"), {
  executablePath: chromePath(),
  headless: false,
  viewport: null,
  colorScheme: "light",
  ignoreDefaultArgs: ["--enable-automation"],
  args: [`--app=${BASE}`, `--window-size=${W},${H}`, "--window-position=0,0", "--no-first-run", "--no-default-browser-check",
    "--disable-infobars", "--disable-session-crashed-bubble", "--force-device-scale-factor=1", "--disable-gpu",
    "--hide-scrollbars", "--disable-features=Translate,MediaRouter", "--password-store=basic"],
});
await context.addInitScript(POINTER);
const page = context.pages()[0] || (await context.newPage());
page.on("dialog", (d) => d.accept().catch(() => {}));
log("opening", BASE);
// Reload once the pointer script is registered (the app window opened before it was).
await page.goto(BASE, { waitUntil: "load", timeout: 120000 });
await sleep(1.2);

// Wait until liveniro.sh has started recording.
while (!fs.existsSync(path.join(TMP, "web-go"))) await sleep(0.1);

const lines = script.split("\n");
if (kind === "live") {
  // Run live: the visitor drives the page through noVNC; keep the browser open until stopped.
  log("live: the page is the visitor's now");
  await new Promise(() => {});
}

if (kind === "auto") {
  const pages = await discover(page);
  log(`auto tour: home + ${pages.length} linked page(s)`);
  mark(await pageTitle(page, "Home"));
  await sleep(1);
  await scrollThrough(page);
  await sleep(0.5);
  for (const p of pages) {
    // Like a visitor: glide to the link on the current page and click it; open the URL directly
    // only if the link isn't visible here. Mark after the load, so scenes open on a finished page.
    let clicked = false;
    try {
      await page.evaluate(() => scrollTo({ top: 0, behavior: "smooth" }));
      await sleep(0.5);
      const handle = await page.evaluateHandle((target) => {
        const norm = (u) => { const x = new URL(u); return x.pathname.replace(/\/index\.(html?|php)$/, "/").replace(/(.)\/$/, "$1") + x.search; };
        return [...document.querySelectorAll("a[href]")].find((a) => {
          const r = a.getBoundingClientRect();
          return norm(a.href) === norm(target) && r.width > 0 && r.top >= 0 && r.bottom <= innerHeight;
        }) || null;
      }, p.href);
      const el = handle.asElement();
      if (el) {
        const b = await el.boundingBox();
        await glide(page, b.x + b.width / 2, b.y + b.height / 2);
        await sleep(0.2);
        await Promise.all([page.waitForLoadState("load").catch(() => {}), page.mouse.click(b.x + b.width / 2, b.y + b.height / 2)]);
        await page.waitForURL((u) => norm(u.toString()) === norm(p.href), { timeout: 15000 });
        clicked = true;
      }
    } catch { /* fall back to opening the URL */ }
    if (!clicked) await page.goto(p.href, { waitUntil: "load", timeout: 60000 }).catch((e) => log("open failed:", e.message));
    await page.waitForLoadState("load").catch(() => {});
    await sleep(0.4);
    const started = Date.now();
    mark(p.text || (await pageTitle(page)));
    await sleep(0.8);
    await scrollThrough(page);
    const left = 3 - (Date.now() - started) / 1000;   // every page stays on screen for at least 3 s
    if (left > 0) await sleep(left);
  }
} else if (kind === "scenes") {
  let n = 0, started = false;
  for (const line of lines) {
    n++;
    const m = line.match(/^\s*##\s+(.+?)\s*$/);
    if (m) { mark(m[1]); started = true; continue; }
    if (!started && line.trim()) { mark("Start"); started = true; }
    await run(page, line, n);
  }
} else {
  mark("Demo");
  let n = 0;
  for (const line of lines) await run(page, line, ++n);
}
await sleep(0.8);
fs.writeFileSync(path.join(TMP, "web-done"), now());
log("done");
setInterval(() => {}, 1 << 30); // keep the browser open until liveniro.sh stops the recording
