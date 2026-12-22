// The page of one game: game.html?id=2
import { checkContent, decode } from "./kova.js?v=3b2239c9";
import { $, GAMES, cartridge, clean, el, verdict } from "./site.js?v=3b2239c9";

function code(game, files) {
  if (checkContent(files).length) return [el("p", { className: "warned" }, "Its files are hidden, because they have sensitive content.")];
  const pre = el("pre", { tabIndex: 0 }), tabs = el("div", { className: "tabs" });
  for (const name of [game.main, ...Object.keys(files).filter(n => n !== game.main)]) {
    const b = el("button", { className: "button plain", type: "button" }, name);
    b.onclick = () => {
      for (const t of tabs.children) t.setAttribute("aria-pressed", t === b);
      pre.textContent = files[name].includes("\0") ? "This file is not text." : files[name];
      pre.scrollTop = 0;
    };
    tabs.append(b);
  }
  tabs.firstChild.click();
  return [tabs, pre];
}

const id = new URLSearchParams(location.search).get("id") ?? "";
const say = text => $("game").replaceChildren(el("h1", {}, "No game here"), el("p", { className: "quiet" }, text));
try {
  const answer = /^\d{1,15}$/.test(id) && await fetch(`${GAMES}${id}.json`);
  const game = answer?.ok && await answer.json();
  if (answer && !answer.ok && answer.status !== 404) throw 0;
  if (!game || !clean(game)) say("There is no game with this ID.");
  else {
    document.title = `${game.title} for Kova`;
    $("game").replaceChildren(
      el("div", { className: "about" }, cartridge(game.icon), el("div", {},
        el("h1", {}, game.title),
        el("p", { className: "quiet" }, `by ${game.author}. ${Math.ceil(game.bytes / 1000)} KB. Shared by ${game.owner} on GitHub.`),
        game.description ? el("p", {}, game.description) : null,
        game.gpu ? el("p", {}, "It draws in 3D, so it needs Tom's GPU and its monitors. It can't be played on an Advanced Monitor.") : null,
        el("p", {}, "To play, put in a blank floppy, choose Install New Game and type"),
        el("p", { className: "id" }, String(game.id)))),
      el("h2", {}, "Safety check"), verdict(game.warnings),
      el("h2", {}, "Its files"), ...code(game, decode(game.files)));
  }
} catch { say("The game could not be loaded. Try again in a minute."); }
