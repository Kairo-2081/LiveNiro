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
  try { shout = await getJSON("data/shoutouts.json"); } catch {}
  try {
    const people = await getJSON(`https://api.github.com/repos/${REPO}/contributors?per_page=100`);
    for (const p of people.filter((p) => p.type === "User")) {
      const note = shout[p.login] || `${p.contributions} commit${p.contributions === 1 ? "" : "s"} to LiveNiro.`;
      box.append(el("div", { class: "person" },
        el("img", { src: p.avatar_url + "&s=112", alt: "", width: "56", height: "56", loading: "lazy" }),
        el("div", {}, el("a", { href: p.html_url, text: p.login }), el("p", { text: note }))));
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
    const issues = await getJSON(`https://api.github.com/repos/${REPO}/issues?labels=good%20first%20issue&state=open&per_page=20`);
    const open = issues.filter((i) => !i.pull_request);
    if (!open.length) throw new Error("none");
    for (const i of open) {
      box.append(el("li", {}, el("a", { href: i.html_url }, el("span", { class: "num", text: "#" + i.number }), i.title)));
    }
  } catch {
    box.append(el("li", {}, el("a", { href: all, text: "See the good first issues on GitHub" })));
  }
}

loadReels();
loadPeople();
loadIssues();
