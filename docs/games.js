// The list of games, on the home page (only the newest) and the games page.
import { $, GAMES, cartridge, clean, el } from "./site.js?v=3b2239c9";

const search = $("search"), most = $("grid").dataset.most ?? Infinity;
let games = [];

function show() {
  const want = search?.value.trim().toLowerCase() ?? "";
  const list = games.filter(g => [g.title, g.author, String(g.id)].some(s => s.toLowerCase().includes(want))).slice(0, most);
  $("grid").replaceChildren(...list.map(g => el("a", { className: "game", href: `game.html?id=${g.id}` },
    cartridge(g.icon), el("span", { className: "id" }, String(g.id)), el("strong", {}, g.title), el("span", { className: "quiet" }, "by " + g.author),
    g.gpu ? el("span", { className: "quiet" }, "3D: needs a GPU") : null,
    g.warnings.length ? el("span", { className: "warned" }, g.warnings.length + (g.warnings.length > 1 ? " warnings" : " warning")) : null)));
  if (!list.length) $("grid").append(el("p", { className: "quiet" }, `No game matches "${search?.value ?? ""}".`));
}

try {
  const answer = await fetch(GAMES + "index.json");
  if (!answer.ok) throw 0;
  games = (await answer.json()).filter(clean).reverse(); // newest first
  show();
  if (search) search.oninput = show;
} catch { $("grid").replaceChildren(el("p", { className: "quiet" }, "The games could not be loaded. Try again in a minute.")); }
