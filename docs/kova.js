// Shared by the website and the submission robot (tools/robot.mjs): reading, checking and packing Kova games.
// check() must find the same things as src/kova/verify.lua. tests/verify/cases.txt keeps the two in step.

const FILES = "tries to use this computer's files", NET = "tries to use the internet", RUN = "tries to run other programs";
const OUT = "tries to control other devices", CODE = "tries to load hidden code", AROUND = "tries to get around Kova's protection";
const NAMES = new Map(Object.entries({
  fs: FILES, io: FILES, http: NET, socket: NET, shell: RUN, multishell: RUN, os: "tries to control the computer",
  peripheral: OUT, rednet: OUT, redstone: OUT, rs: OUT, disk: OUT, turtle: OUT, pocket: OUT, commands: OUT, gps: OUT,
  settings: "tries to change the computer's settings",
  load: CODE, loadstring: CODE, loadfile: CODE, dofile: CODE, require: CODE, package: CODE,
  getfenv: AROUND, setfenv: AROUND, debug: AROUND,
}));
const HARMLESS_OS = new Set(["clock", "time", "date", "day", "epoch"]);

// Text here has one character per byte, like in Lua.
export const toText = bytes => { let s = ""; for (let i = 0; i < bytes.length; i += 8192) s += String.fromCharCode(...bytes.subarray(i, i + 8192)); return s; };
export const toBytes = text => Uint8Array.from(text, c => c.charCodeAt(0));

function tokens(src) {
  const list = [];
  let at = 0, line = 1;
  const match = re => { re.lastIndex = at; const m = re.exec(src); return m; };
  const longEnd = m => { const e = src.indexOf("]" + m[1] + "]", at + m[0].length); return e < 0 ? src.length : e + m[1].length + 2; };
  while (at < src.length) {
    let kind = null, end, m;
    if ((m = match(/[ \t\n\v\f\r]+/y))) end = at + m[0].length;
    else if (src.startsWith("--", at)) {
      if ((m = match(/--\[(=*)\[/y))) end = longEnd(m);
      else { end = src.indexOf("\n", at); if (end < 0) end = src.length; }
    } else if ((m = match(/\[(=*)\[/y))) { kind = "string"; end = longEnd(m); }
    else if (src[at] === '"' || src[at] === "'") {
      kind = "string";
      end = at + 1;
      while (end < src.length && src[end] !== src[at] && src[end] !== "\n") end += src[end] === "\\" ? 2 : 1;
      end = Math.min(end + 1, src.length);
    } else if ((m = match(/[A-Za-z_][A-Za-z0-9_]*/y))) { kind = "name"; end = at + m[0].length; }
    else if ((m = match(/[0-9][A-Za-z0-9.]*/y))) { kind = "number"; end = at + m[0].length; }
    else { kind = "symbol"; m = match(/\.\.\.?|[=~<>]=/y); end = at + (m ? m[0].length : 1); }
    const text = src.slice(at, end);
    if (kind) list.push({ kind, text, line });
    line += text.split("\n").length - 1;
    at = end;
  }
  return list;
}

function checkCode(src, report) {
  const list = tokens(src), own = new Set();
  const text = i => list[i]?.text, isName = i => list[i]?.kind === "name";
  const names = (j, unlessSame) => {
    while (isName(j)) {
      if (!(unlessSame && text(j + 1) === "=" && text(j + 2) === text(j))) own.add(text(j));
      if (text(j + 1) !== ",") break;
      j += 2;
    }
  };
  list.forEach(({ kind, text: word, line }, i) => {
    if (kind === "string") {
      if (/https?:\/\//i.test(word)) report(line, "contains a web address");
      const codes = (word.match(/\\[0-9x]/g) ?? []).length;
      if (codes > 50 && codes * 8 > word.length) report(line, "contains scrambled text");
      return;
    }
    if (kind !== "name") return;
    const before = text(i - 1), after = text(i + 1);
    if (word === "local" && after !== "function") names(i + 1, true);
    else if (word === "for") names(i + 1);
    else if (word === "function") {
      let j = i + 1;
      if (isName(j) && text(j + 1) === "(") own.add(text(j));
      while (list[j] && text(j) !== "(") j++;
      names(j + 1);
    } else if (word === "while" && after === "true" && text(i + 2) === "do") {
      let depth = 1, ends = false;
      for (let j = i + 3; list[j] && depth > 0; j++) {
        const w = isName(j) && text(j);
        if (["do", "function", "if", "repeat"].includes(w)) depth++;
        else if (w === "end" || w === "until") depth--;
        else if (["break", "return", "goto", "error"].includes(w)) ends = true;
      }
      if (!ends) report(line, "has a loop that never ends, which freezes Kova");
    } else if (before !== "." && before !== ":") {
      const field = after === "=" && ["{", ",", ";"].includes(before);
      if (word === "_G" || word === "_ENV") {
        const name = after === "." && text(i + 2);
        if (!name) report(line, `hides which functions it uses (${word})`);
        else if (NAMES.has(name)) report(line, `${NAMES.get(name)} (${name})`);
      } else if (NAMES.has(word) && !own.has(word) && !field) {
        if (after === "=" && text(i + 2) !== word) own.add(word);
        else if (word === "os" && after === ".") {
          if (!HARMLESS_OS.has(text(i + 2))) report(line, `${NAMES.get("os")} (os.${text(i + 2) ?? "nil"})`);
        } else report(line, `${NAMES.get(word)} (${word})`);
      }
    }
  });
}

/** files: {name: text}. Returns a list of lines to show, empty if nothing was found. */
export function check(files) {
  const found = [];
  for (const name of Object.keys(files).sort()) {
    const data = files[name], seen = new Set();
    const report = (line, what) => {
      if (seen.has(what)) return;
      seen.add(what);
      found.push(`${name}${line ? " line " + line : ""}: ${what}`);
    };
    if (/^startup(\.lua$|\/|$)/i.test(name)) report(0, "runs by itself, unprotected, if the computer turns on with this disk in");
    if (data.startsWith("\x1bLua")) report(0, "is compiled, so it cannot be checked");
    else if (name !== "kova.cart" && name !== "save.dat" && !data.includes("\0")) checkCode(data, report);
  }
  return found;
}

/** Reads kova.cart: a Lua table of plain values. Throws an Error that says what is wrong. */
export function readCart(src) {
  const list = tokens(src);
  let i = 0;
  const bad = () => { throw new Error(`kova.cart has a mistake on line ${list[Math.min(i, list.length - 1)]?.line ?? 1}.`); };
  const take = text => { if (list[i]?.text !== text) bad(); i++; };
  const unquote = s => {
    if (s[0] === "[") return s.replace(/^\[(=*)\[\r?\n?/, "").replace(/\](=*)\]$/, "");
    if (s.length < 2 || s.at(-1) !== s[0]) bad();
    return s.slice(1, -1).replace(/\\(\d{1,3}|x[0-9a-fA-F]{2}|[^])/g, (_, c) =>
      /^\d/.test(c) ? String.fromCharCode(+c & 255) : /^x./.test(c) ? String.fromCharCode(parseInt(c.slice(1), 16)) : ({ n: "\n", t: "\t", r: "\r" })[c] ?? c);
  };
  const value = depth => {
    const t = list[i];
    if (!t || depth > 20) bad();
    if (t.kind === "string") { i++; return unquote(t.text); }
    if (t.text === "-" && list[i + 1]?.kind === "number") { i++; return -value(depth); }
    if (t.kind === "number") { i++; const n = Number(t.text); return Number.isNaN(n) ? bad() : n; }
    if (["true", "false", "nil"].includes(t.text)) { i++; return t.text === "nil" ? undefined : t.text === "true"; }
    take("{");
    const table = new Map();
    let next = 1;
    while (list[i]?.text !== "}") {
      let key;
      if (list[i]?.kind === "name" && list[i + 1]?.text === "=") { key = list[i].text; i += 2; }
      else if (list[i]?.text === "[") { i++; key = value(depth + 1); take("]"); take("="); }
      else key = next++;
      table.set(key, value(depth + 1));
      if ([",", ";"].includes(list[i]?.text)) i++; else break;
    }
    take("}");
    return table;
  };
  const m = value(0);
  if (!(m instanceof Map) || i < list.length) bad();
  const string = (key, most, what) => {
    const s = m.get(key);
    if (typeof s !== "string" || !s.trim()) throw new Error(`kova.cart needs ${what}.`);
    if (s.length > most) throw new Error(`The ${key} can be at most ${most} characters.`);
    if (/[^\x20-\x7e]/.test(s)) throw new Error(`The ${key} can only have plain English letters, numbers and symbols.`);
    return s;
  };
  const cart = {
    cart: string("id", 60, 'an id, such as id = "yourname.mygame"'),
    title: string("title", 19, "a title"),
    author: string("author", 40, "an author"),
    main: string("main", 60, 'main = "main.lua"'),
    version: typeof m.get("version") === "number" ? m.get("version") : 0,
  };
  const icon = m.get("icon");
  if (icon instanceof Map) {
    const rows = [...icon.values()];
    if (rows.length <= 36 && rows.every(r => typeof r === "string" && r.length <= 38 && /^[0-9a-f. ]*$/i.test(r))) cart.icon = rows;
  }
  return cart;
}

export const MOST_BYTES = 110000; // a floppy holds 125,000, and saves need room
const NAME = /^[A-Za-z0-9_-][A-Za-z0-9_. -]*(\/[A-Za-z0-9_-][A-Za-z0-9_. -]*)*$/;

/** Checks that files ({name: text}) are a game that can be shared. Returns its details, or throws an Error. */
export function readGame(files) {
  const names = Object.keys(files);
  if (!names.includes("kova.cart")) throw new Error("There is no kova.cart file.");
  if (names.length > 40) throw new Error("A game can have at most 40 files.");
  const lower = new Set(names.map(n => n.toLowerCase()));
  if (lower.size < names.length) throw new Error("Two files have the same name.");
  for (const n of names) {
    if (!NAME.test(n) || n.includes("..") || n.length > 80) throw new Error(`The file name "${n}" is not allowed.`);
    if (/^startup(\.lua$|\/|$)/i.test(n)) throw new Error("A shared game cannot have a startup file, because it would run outside Kova's protection.");
  }
  const bytes = names.reduce((sum, n) => sum + files[n].length, 0);
  if (bytes > MOST_BYTES) throw new Error(`The game is ${Math.ceil(bytes / 1000)} KB. It can be at most ${MOST_BYTES / 1000} KB to fit on a floppy.`);
  const cart = readCart(files["kova.cart"]);
  if (!names.includes(cart.main)) throw new Error(`kova.cart says the game starts with ${cart.main}, but that file is missing.`);
  return { ...cart, bytes, warnings: check(files) };
}

/* A submission is the game as compressed JSON in base64, inside a GitHub issue. */
const squeeze = async (bytes, stream) => new Uint8Array(await new Response(new Blob([bytes]).stream().pipeThrough(stream)).arrayBuffer());
export const encode = files => Object.fromEntries(Object.entries(files).map(([n, t]) => [n, btoa(t)]));
export const decode = files => Object.fromEntries(Object.entries(files).map(([n, t]) => [n, atob(t)]));

export async function pack(files, description) {
  const json = new TextEncoder().encode(JSON.stringify({ description, files: encode(files) }));
  const code = btoa(toText(await squeeze(json, new CompressionStream("deflate"))));
  return "```kova-game\n" + code.replace(/.{100}/g, "$&\n") + "\n```";
}

export async function unpack(body) {
  const code = /```kova-game\s+([A-Za-z0-9+\/=\s]+)```/.exec(body)?.[1];
  if (!code) throw new Error("There is no game in this submission. Copy the whole code from the website.");
  let parts = [], size = 0;
  try {
    const reader = new Blob([toBytes(atob(code.replace(/\s/g, "")))]).stream().pipeThrough(new DecompressionStream("deflate")).getReader();
    for (let r; !(r = await reader.read()).done;) {
      size += r.value.length;
      if (size > 400000) { reader.cancel(); break; } // far more than a floppy holds
      parts.push(r.value);
    }
  } catch { throw new Error("The game's code is damaged. Copy the whole code from the website."); }
  if (size > 400000) throw new Error("The game is too big.");
  let data;
  try {
    data = JSON.parse(await new Blob(parts).text());
    data = { description: String(data.description ?? "").slice(0, 300), files: decode(data.files) };
  } catch { throw new Error("The game's code is damaged. Copy the whole code from the website."); }
  return data;
}
