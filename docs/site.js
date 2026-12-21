import { check, checkContent, checkPublic, decode, pack, readGame, toText } from "./kova.js";

const REPO = "Weaponized-Toaster/Kova";
// Straight from the repository, so a new game shows up without rebuilding the website.
const GAMES = location.hostname === "localhost" ? "/games/" : `https://raw.githubusercontent.com/${REPO}/main/games/`;
const COLOURS = ["f4f4fa", "ff8a3d", "c04cf0", "6ec6ff", "ffd34e", "7ce38b", "ff6fae", "3a3f5c", "9aa3c7", "36e0d0", "8b5cf6", "232849", "8a5a3c", "2f9e62", "f0506e", "0e1022"];
const $ = id => document.getElementById(id);

// Everything from a game goes in as text, never as HTML.
function el(tag, props = {}, ...children) {
  const e = Object.assign(document.createElement(tag), props);
  e.append(...children.filter(c => c != null));
  return e;
}

function drawIcon(icon) {
  const c = el("canvas", { width: 42, height: 39 });
  if (!icon?.length) return c;
  const g = c.getContext("2d"), w = Math.max(...icon.map(r => r.length)), h = icon.length;
  const scale = Math.max(1, Math.floor(Math.min(38 / w, 36 / h)));
  const left = Math.floor((42 - w * scale) / 2), top = Math.floor((39 - h * scale) / 2);
  icon.forEach((row, y) => [...row].forEach((d, x) => {
    const colour = COLOURS[parseInt(d, 16)];
    if (!colour) return;
    g.fillStyle = "#" + colour;
    g.fillRect(left + x * scale, top + y * scale, scale, scale);
  }));
  return c;
}
const cartridge = icon => el("span", { className: "cartridge" }, drawIcon(icon), el("span", { className: "pins" }));

const verdict = warnings => warnings.length
  ? el("div", {}, el("p", { className: "warned" }, "The verifier found things that could be malicious:"),
    el("ul", { className: "found" }, ...warnings.map(w => el("li", {}, w))))
  : el("p", { className: "fine" }, "The verifier found nothing suspicious.");

/* ---- games ---- */

let games = [];

// Published games were already checked. This catches words added to the list later.
const clean = ({ title, author, description, owner }) => { try { checkPublic({ title, author, description, owner }); return true; } catch { return false; } };

function show() {
  const want = $("search").value.trim().toLowerCase();
  const list = games.filter(g => [g.title, g.author, String(g.id)].some(s => s.toLowerCase().includes(want)));
  $("grid").replaceChildren(...list.map(g => {
    const b = el("button", { className: "game", type: "button" }, cartridge(g.icon), el("span", { className: "id" }, String(g.id)),
      el("strong", {}, g.title), el("span", { className: "quiet" }, "by " + g.author),
      g.warnings.length ? el("span", { className: "warned" }, g.warnings.length + (g.warnings.length > 1 ? " warnings" : " warning")) : null);
    b.onclick = () => details(g);
    return b;
  }));
  if (!list.length) $("grid").append(el("p", { className: "quiet" }, `No game matches "${$("search").value}".`));
}

async function details(game) {
  const d = $("details"), code = el("div", {}, el("p", { className: "quiet" }, "Loading its files…"));
  const close = el("button", { className: "button plain close", type: "button" }, "Close");
  close.onclick = () => d.close();
  d.replaceChildren(close, el("h2", { id: "detailsTitle" }, game.title),
    el("p", { className: "quiet" }, `by ${game.author}. ${Math.ceil(game.bytes / 1000)} KB. Shared by ${game.owner} on GitHub.`),
    game.description ? el("p", {}, game.description) : null,
    el("p", {}, "To play, put in a blank floppy, choose Install New Game and type ", el("span", { className: "id" }, String(game.id))),
    verdict(game.warnings), code);
  d.showModal();
  try {
    const answer = await fetch(`${GAMES}${game.id}.json`);
    if (!answer.ok) throw 0;
    const files = decode((await answer.json()).files);
    if (checkContent(files).length) {
      code.replaceChildren(el("p", { className: "warned" }, "Its files are hidden, because they have sensitive content."));
      return;
    }
    const pre = el("pre"), tabs = el("div", { className: "tabs" });
    for (const name of [game.main, ...Object.keys(files).filter(n => n !== game.main)]) {
      const b = el("button", { className: "button plain", type: "button" }, name);
      b.onclick = () => {
        for (const t of tabs.children) t.setAttribute("aria-pressed", t === b);
        pre.textContent = files[name].includes("\0") ? "This file is not text." : files[name];
        pre.scrollTop = 0;
      };
      tabs.append(b);
    }
    code.replaceChildren(tabs, pre);
    tabs.firstChild.click();
  } catch { code.replaceChildren(el("p", { className: "quiet" }, "Its files could not be loaded.")); }
}
$("details").onclick = e => { if (e.target === $("details")) $("details").close(); };
$("search").oninput = show;

try {
  const answer = await fetch(GAMES + "index.json");
  if (!answer.ok) throw 0;
  games = (await answer.json()).filter(clean).reverse(); // newest first
  show();
} catch { $("grid").replaceChildren(el("p", { className: "quiet" }, "The games could not be loaded. Try again in a minute.")); }

/* ---- sharing ---- */

// list: [{path, file}]. The game is the folder that has kova.cart in it.
async function take(list) {
  const out = $("result");
  try {
    const carts = list.filter(f => /(^|\/)kova\.cart$/.test(f.path)).sort((a, b) => a.path.length - b.path.length);
    if (!carts.length) throw new Error("There is no kova.cart file. Choose the folder that has it.");
    const root = carts[0].path.slice(0, -"kova.cart".length);
    const inside = list.filter(f => f.path.startsWith(root)).map(f => ({ name: f.path.slice(root.length), file: f.file }))
      .filter(f => f.name !== "save.dat" && !/(^|\/)(\.|Thumbs\.db$|desktop\.ini$)/.test(f.name));
    if (inside.reduce((sum, f) => sum + f.file.size, 0) > 2e6) throw new Error("That folder is too big to be a Kova game.");
    const files = {};
    for (const f of inside) files[f.name] = toText(new Uint8Array(await f.file.arrayBuffer()));
    offer(files, readGame(files));
  } catch (e) {
    out.replaceChildren(el("div", { className: "panel" }, el("p", { className: "warned" }, e.message)));
  }
}

function offer(files, info) {
  const about = el("textarea", { id: "about", maxLength: 300, placeholder: "What do you do in it?" });
  const send = el("button", { className: "button", type: "button" }, "Continue on GitHub");
  const note = el("p", { className: "quiet" }, "You can look it over there before you send it. Everyone will be able to see the game's code.");
  send.onclick = async () => {
    try { checkPublic({ description: about.value }); } catch (e) { note.textContent = e.message; note.className = "warned"; return; }
    note.className = "quiet";
    const body = await pack(files, about.value);
    if (body.length > 65000) {
      note.textContent = "This game is too big to send through GitHub. Smaller pictures would help.";
      return;
    }
    const url = text => `https://github.com/${REPO}/issues/new?title=${encodeURIComponent("[Game] " + info.title)}&body=${encodeURIComponent(text)}`;
    let link = url(body);
    if (link.length > 7000) { // too long for a web address, so it goes by clipboard, which only works before GitHub is in front
      link = url("Click here, press Ctrl+A, then Ctrl+V to paste your game. Then create the issue.");
      try {
        await navigator.clipboard.writeText(body);
        note.textContent = "Your game's code is copied. On GitHub, paste it into the description and create the issue.";
      } catch { note.textContent = "Copy this code into the description on GitHub, then create the issue."; }
      if (!$("code")) note.after(el("textarea", { id: "code", readOnly: true, value: body, onfocus: e => e.target.select() }));
      $("code").value = body;
    } else note.textContent = "GitHub opened in a new tab. Create the issue there to send your game.";
    if (!window.open(link, "_blank")) note.append(" ", el("a", { href: link, target: "_blank" }, "Open GitHub"));
  };
  $("result").replaceChildren(el("div", { className: "panel" },
    el("h3", {}, `${info.title} by ${info.author}`),
    el("p", { className: "quiet" }, `${Object.keys(files).join(", ")}. ${Math.ceil(info.bytes / 1000)} KB.`),
    verdict(check(files)), info.warnings.length ? el("p", {}, "You can still share it, but players will see these warnings.") : null,
    el("label", { htmlFor: "about" }, "Describe your game (optional)"), about, el("p", {}, send), note));
}

async function walk(entry, path = "") {
  if (entry.isFile) return [{ path: path + entry.name, file: await new Promise((ok, no) => entry.file(ok, no)) }];
  const reader = entry.createReader(), found = [];
  for (let some; (some = await new Promise((ok, no) => reader.readEntries(ok, no))).length;) {
    for (const e of some) found.push(...await walk(e, path + entry.name + "/"));
    if (found.length > 400) break;
  }
  return found;
}

const drop = $("drop");
addEventListener("dragover", e => { e.preventDefault(); drop.classList.toggle("over", drop.contains(e.target)); });
addEventListener("dragleave", () => drop.classList.remove("over"));
addEventListener("drop", async e => {
  e.preventDefault();
  drop.classList.remove("over");
  const entries = [...e.dataTransfer.items].map(i => i.webkitGetAsEntry?.()).filter(Boolean);
  if (entries.length) take((await Promise.all(entries.map(x => walk(x)))).flat());
});
for (const kind of ["folder", "files"]) {
  $(kind).onclick = () => $(kind + "Input").click();
  $(kind + "Input").onchange = e => {
    take([...e.target.files].map(file => ({ path: file.webkitRelativePath || file.name, file })));
    e.target.value = "";
  };
}
