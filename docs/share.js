// The page for sharing a game.
import { check, checkPublic, pack, readGame, readPacked, toText } from "./kova.js?v=6536a0a9";
import { $, REPO, el, verdict } from "./site.js?v=6536a0a9";

// list: [{path, file}]. The game is a .kova file, or the folder that has kova.cart in it.
async function take(list) {
  const out = $("result");
  try {
    const packed = list.filter(f => /\.kova$/i.test(f.path));
    if (packed.length > 1) throw new Error("Share one game at a time.");
    if (packed.length && list.length === 1) {
      if (packed[0].file.size > 1e6) throw new Error("That file is too big to be a Kova game.");
      const files = readPacked(await packed[0].file.text());
      return offer(files, readGame(files));
    }
    const carts = list.filter(f => /(^|\/)kova\.cart$/.test(f.path)).sort((a, b) => a.path.length - b.path.length);
    if (!carts.length) throw new Error("There is no kova.cart file. Choose the .kova file from Kova Dev, or the folder that has kova.cart in it.");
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
