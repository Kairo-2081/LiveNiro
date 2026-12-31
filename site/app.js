// LiveNiro site: copy buttons, the reels from data/videos.json, contributors from GitHub
// with the shout-outs in data/shoutouts.json, and the open good-first-issues.
const REPO = "Kairo-2081/LiveNiro";

function el(tag, attrs = {}, ...kids) {
  const n = document.createElement(tag);
  for (const [k, v] of Object.entries(attrs)) {
    if (k === "text") n.textContent = v;
    else n.setAttribute(k, v);
  }
  for (const k of kids) if (k) n.append(k);
  return n;
}

async function getJSON(url) {
  const r = await fetch(url);
  if (!r.ok) throw new Error(url + " " + r.status);
  return r.json();
}

// Copy buttons on code blocks
document.querySelectorAll(".code").forEach((box) => {
  const btn = box.querySelector(".copy");
  const pre = box.querySelector("pre");
  if (!btn || !pre) return;
  btn.addEventListener("click", async () => {
    try {
      await navigator.clipboard.writeText(pre.innerText);
      btn.textContent = "Copied";
    } catch {
      btn.textContent = "Select and copy";
    }
    setTimeout(() => (btn.textContent = "Copy"), 1800);
  });
});

// Reels: add a video by dropping it in media/ and adding a line to data/videos.json
async function loadReels() {
  const box = document.getElementById("reels");
  if (!box) return;
  try {
    const vids = await getJSON("data/videos.json");
    for (const v of vids) {
      const video = el("video", { src: v.src, poster: v.poster || "", controls: "", preload: "none", playsinline: "" });
      box.append(el("article", { class: "reel" }, video, el("div", {}, el("b", { text: v.title }), el("p", { class: "muted", text: v.note || "" }))));
    }
  } catch {
    box.append(el("p", { class: "muted", text: "The videos couldn't load. Try reloading the page." }));
  }
}

// Contributors: everyone with a merged commit, plus the shout-out written for them
async function loadPeople() {
  const box = document.getElementById("people");
  if (!box) return;
  let shout = {};
  let roles = {};
  try { shout = await getJSON("data/shoutouts.json"); } catch {}
  try { roles = await getJSON("data/roles.json"); } catch {}
  try {
    // data/contributors.json is written by the Website workflow; the live API is the fallback
    // for a local preview, where that file doesn't exist.
    let people;
    try { people = await getJSON("data/contributors.json"); }
    catch { people = (await getJSON(`https://api.github.com/repos/${REPO}/contributors?per_page=100`)).filter((p) => p.type === "User"); }
    if (!people.length) throw new Error("none");
    // People with a role (the lead developer) come first
    people.sort((a, b) => (roles[b.login] ? 1 : 0) - (roles[a.login] ? 1 : 0));
    for (const p of people) {
      const note = shout[p.login] || `${p.contributions} commit${p.contributions === 1 ? "" : "s"} to LiveNiro.`;
      const r = roles[p.login];
      const head = el("div", { class: "who" }, el("a", { href: p.html_url, text: r && r.name ? r.name : p.login }));
      if (r) head.append(el("span", { class: "role", text: r.role }));
      box.append(el("div", { class: r ? "person lead" : "person" },
        el("img", { src: p.avatar_url + "&s=112", alt: "", width: "56", height: "56", loading: "lazy" }),
        el("div", {}, head, r && r.name ? el("span", { class: "handle", text: "@" + p.login }) : null, el("p", { text: note })),
        r ? el("div", { class: "count" }, el("b", { text: String(p.contributions) }), p.contributions === 1 ? "commit" : "commits") : null));
    }
  } catch {
    box.append(el("p", { class: "muted" }, "See everyone who has helped on ", el("a", { href: `https://github.com/${REPO}/graphs/contributors`, text: "GitHub" }), "."));
  }
  box.append(el("a", { class: "person you", href: "contribute.html", style: "text-decoration:none" },
    el("span", { class: "plus", text: "+" }),
    el("div", {}, el("b", { text: "Your name here", style: "color:var(--ink)" }), el("p", { text: "Merge one PR and you're on this wall." }))));
}

// Open good-first-issues, live from GitHub
async function loadIssues() {
  const box = document.getElementById("issues");
  if (!box) return;
  const all = `https://github.com/${REPO}/labels/good%20first%20issue`;
  try {
    let open;
    try { open = await getJSON("data/issues.json"); }
    catch { open = (await getJSON(`https://api.github.com/repos/${REPO}/issues?labels=good%20first%20issue&state=open&per_page=20`)).filter((i) => !i.pull_request); }
    if (!open.length) throw new Error("none");
    for (const i of open) {
      box.append(el("li", {}, el("a", { href: i.html_url }, el("span", { class: "num", text: "#" + i.number }), i.title)));
    }
  } catch {
    box.append(el("li", {}, el("a", { href: all, text: "See the good first issues on GitHub" })));
  }
}

// Hero player: the chapter under the video follows the recording, and a click jumps to it
(function () {
  const v = document.getElementById("hero-video");
  const box = document.getElementById("chapters");
  if (!v || !box) return;
  const btns = [...box.querySelectorAll("button")];
  btns.forEach((b) => b.addEventListener("click", () => { v.currentTime = parseFloat(b.dataset.start) + 0.05; v.play().catch(() => {}); }));
  v.addEventListener("timeupdate", () => {
    const t = v.currentTime;
    btns.forEach((b) => {
      const s = parseFloat(b.dataset.start), e = parseFloat(b.dataset.end);
      const on = t >= s && t < e;
      b.setAttribute("aria-current", on ? "true" : "false");
      b.querySelector("i").style.width = on ? ((t - s) / (e - s)) * 100 + "%" : "0";
    });
  });
})();

// On-this-page list: mark the section being read
(function () {
  const links = [...document.querySelectorAll(".toc a")];
  if (!links.length || !("IntersectionObserver" in window)) return;
  const byId = new Map(links.map((l) => [l.getAttribute("href").slice(1), l]));
  const io = new IntersectionObserver((es) => {
    es.forEach((e) => { if (e.isIntersecting) { links.forEach((l) => l.classList.remove("on")); byId.get(e.target.id)?.classList.add("on"); } });
  }, { rootMargin: "-30% 0px -60% 0px" });
  byId.forEach((_, id) => { const s = document.getElementById(id); if (s) io.observe(s); });
})();

loadReels();
loadPeople();
loadIssues();

// How it works: the three steps drive one window. It moves on by itself while it's on screen,
// stops for good once someone picks a step, and never moves for reduced motion.
(function () {
  const root = document.getElementById("pipeline");
  if (!root) return;
  const tabs = [...root.querySelectorAll('[role="tab"]')];
  const panes = tabs.map((t) => document.getElementById(t.getAttribute("aria-controls")));
  const title = document.getElementById("pipe-title");
  const STEP = [5200, 5600, 6400]; // the log needs about 4 s to print, the README a moment to play
  const still = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
  let i = 0, timer = null, auto = !still, visible = false;

  function show(n, focus) {
    i = n;
    tabs.forEach((t, k) => {
      const on = k === n;
      t.setAttribute("aria-selected", on ? "true" : "false");
      t.tabIndex = on ? 0 : -1;
      panes[k].hidden = !on;
    });
    title.textContent = panes[n].dataset.title;
    root.style.setProperty("--step", STEP[n] + "ms");
    // restart the progress bar
    const bar = tabs[n].querySelector(".bar");
    bar.style.display = "none"; void bar.offsetWidth; bar.style.display = "";
    if (focus) tabs[n].focus();
    schedule();
  }
  function schedule() {
    clearTimeout(timer);
    const run = auto && visible;
    root.classList.toggle("playing", run);
    if (run) timer = setTimeout(() => show((i + 1) % tabs.length), STEP[i]);
  }
  function stop() { auto = false; schedule(); }

  tabs.forEach((t, k) => {
    t.addEventListener("click", () => { stop(); show(k); });
    t.addEventListener("keydown", (e) => {
      const d = { ArrowDown: 1, ArrowRight: 1, ArrowUp: -1, ArrowLeft: -1 }[e.key];
      if (!d) return;
      e.preventDefault(); stop(); show((i + d + tabs.length) % tabs.length, true);
    });
  });
  new IntersectionObserver(([e]) => {
    const was = visible;
    visible = e.isIntersecting;
    if (visible && !was && auto) show(i); else schedule();
  }, { threshold: 0.35 }).observe(root);
  show(0);
})();
