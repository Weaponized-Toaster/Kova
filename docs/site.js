// What the pages have in common.
import { checkPublic } from "./kova.js?v=3b2239c9";

export const REPO = "Weaponized-Toaster/Kova";
// Straight from the repository, so a new game shows up without rebuilding the website.
export const GAMES = location.hostname === "localhost" ? "/games/" : `https://raw.githubusercontent.com/${REPO}/main/games/`;
const COLOURS = ["f4f4fa", "ff8a3d", "c04cf0", "6ec6ff", "ffd34e", "7ce38b", "ff6fae", "3a3f5c", "9aa3c7", "36e0d0", "8b5cf6", "232849", "8a5a3c", "2f9e62", "f0506e", "0e1022"];
export const $ = id => document.getElementById(id);

// Everything from a game goes in as text, never as HTML.
export function el(tag, props = {}, ...children) {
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
export const cartridge = icon => el("span", { className: "cartridge" }, drawIcon(icon), el("span", { className: "pins" }));

export const verdict = warnings => warnings.length
  ? el("div", {}, el("p", { className: "warned" }, "The verifier found things that could be malicious:"),
    el("ul", { className: "found" }, ...warnings.map(w => el("li", {}, w))))
  : el("p", { className: "fine" }, "The verifier found nothing suspicious.");

// Published games were already checked. This catches words added to the list later.
export function clean({ title, author, description, owner }) {
  try { checkPublic({ title, author, description, owner }); return true; } catch { return false; }
}
