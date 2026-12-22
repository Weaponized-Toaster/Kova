// The website's half of the game checks. Run by tools/test.py after the emulator tests.
import assert from "node:assert";
import { existsSync, readFileSync, readdirSync } from "node:fs";
import * as kova from "../../docs/kova.js";
import { sensitive } from "../../docs/words.js";

const root = new URL("../../", import.meta.url);
const read = p => readFileSync(new URL(p, root)).toString("latin1");
const cases = [...read("tests/verify/cases.txt").replaceAll("\r", "").matchAll(/### ([^\n]+)\n([^]*?)\n=== (\d+)/g)];
assert.equal(cases.length, 13);
const found = cases.map(([, name, code]) => kova.check({ [name]: code }).join("\n")).join("\n");
assert.equal(found, read(".emu/work/verify/computer/found.txt"), "the website and Kova disagree");

for (const game of ["snake", "tunnel"]) {
  const files = Object.fromEntries(readdirSync(new URL(`src/kova/carts/${game}`, root)).map(n => [n, read(`src/kova/carts/${game}/${n}`)]));
  const info = kova.readGame(files);
  assert.equal(info.author, "Kova");
  assert.ok(info.icon.length > 5 && info.warnings.length === 0);
  const back = await kova.unpack("hi\r\n" + (await kova.pack(files, "Fun!")).replaceAll("\n", "\r\n") + "\r\nbye");
  assert.deepEqual(back, { description: "Fun!", files });
}
const cart = '{ id = "a.b", title = "T", author = "A", main = "m.lua" }';
const no = (files, why) => assert.throws(() => kova.readGame(files), e => why.test(e.message), String(why));
kova.readGame({ "kova.cart": cart, "m.lua": "" });
no({ "m.lua": "" }, /no kova.cart/);
no({ "kova.cart": cart }, /missing/);
for (const bad of ["../x", "a/../b", "/x", "a\\b", ".hidden"]) no({ "kova.cart": cart, "m.lua": "", [bad]: "" }, /not allowed/);
no({ "kova.cart": cart, "m.lua": "", "Startup.lua": "" }, /startup/);
no({ "kova.cart": cart, "m.lua": "x".repeat(110001) }, /KB/);
no({ "kova.cart": "{ id = f() }", "m.lua": "" }, /line 1/);
no({ "kova.cart": cart.replace('"T"', '"<this title is much too long>"'), "m.lua": "" }, /at most 19/);
await assert.rejects(kova.unpack("nothing"), /no game/);
await assert.rejects(kova.unpack("```kova-game\nAAAA\n```"), /damaged/);
// A game that Kova Dev packed into one file.
const packed = JSON.stringify({ title: "T", files: kova.encode({ "kova.cart": cart, "m.lua": "\xff\0x", "save.dat": "mine" }) });
assert.deepEqual(kova.readPacked(packed), { "kova.cart": cart, "m.lua": "\xff\0x" }, "saves are left out");
for (const bad of ["", "{}", "[1]", '{"files":{"a":"%"}}', '{"files":{"a":5e400}}']) assert.throws(() => kova.readGame(kova.readPacked(bad)));
// The real one, if the devdisk test has made it.
const made = ".emu/work/devdisk/computer/Snake Copy.kova";
if (existsSync(new URL(made, root))) assert.equal(kova.readGame(kova.readPacked(read(made))).cart, "al.snakecopy");
// KovaLink files are read like code, so that pictures made of letters are not mistaken for words.
const linked = read("dev/link/example.link");
assert.deepEqual(kova.checkContent({ "main.link": linked }), []);
assert.deepEqual(kova.check({ "main.link": linked }), []);
assert.equal(kova.checkContent({ "main.link": linked.replace("Catch the stars!", "what the fuck") }).length, 1);
// Sensitive content. The words here are in ROT13, like in docs/words.js.
const rot13 = s => s.replace(/[a-z]/gi, c => String.fromCharCode((c.charCodeAt(0) - (c < "a" ? 65 : 97) + 13) % 26 + (c < "a" ? 65 : 97)));
const word = rot13("shpx");
for (const t of [word, word.toUpperCase(), rot13("fuvvvg"), [...word].join(" "), [...word].join("."), word.replace("u", "*"), word.replace("u", "\u200bu"),
  rot13("frk").replace("e", "3"), rot13("frk").replace("e", "\u0435"), rot13("FrkTnzr"), rot13("nff").replace("a", "@"), rot13("Xvyy Lbhefrys")]) {
  assert.ok(sensitive(t, true).length, "missed " + rot13(t));
}
for (const t of "Scunthorpe assassin classes cocktail peacock analysis therapist grape Essex cucumber cumin document titles constitution raccoon Uranus cockpit heroine method retardant snigger spice monkeys skeletons hell damn kill die blood gun bomb zombie hoe booby 455 S.T.A.L.K.E.R. Q*bert".split(" ").concat("G A M E  O V E R", "sum = a * s * s")) {
  assert.ok(!sensitive(t, true).length, "false alarm for " + t);
}
for (const code of [`-- ${word}`, `x = "a ${word}"`, `x = "${word.slice(0, 2)}" .. '${word.slice(2)}'`, `x = "${[...word].map(c => "\\" + c.charCodeAt()).join("")}"`,
  `local ${word}er`, `x = [[\n${word}]]`, `-- \0${word}`]) no({ "kova.cart": cart, "m.lua": code }, /m.lua line [12]: strong swearing/);
kova.readGame({ "kova.cart": cart, "m.lua": 'local cum, s = 1, "a55" -- a*s*s 455' });
no({ "kova.cart": cart, "m.lua": "", "story.txt": word }, /story.txt line 1/);
no({ "kova.cart": cart, "m.lua": "", [word + ".lua"]: "" }, /a file name/);
no({ "kova.cart": cart, "m.lua": "\x1bLua" }, /compiled/);
no({ "kova.cart": cart.replace('"T"', `"${word}"`), "m.lua": "" }, /sensitive/);
no({ "kova.cart": cart.replace('"A"', '"a@b.com"'), "m.lua": "" }, /links or email/);
assert.deepEqual(kova.readGame({ "kova.cart": cart, "m.lua": "", "a.png": "\x89PNG\0" }).pictures, ["a.png"]);
// a 3D game says it needs a GPU, and the site keeps that
assert.equal(kova.readGame({ "kova.cart": cart.replace("{", "{ gpu = true,"), "m.lua": "" }).gpu, true);
assert.equal(kova.readGame({ "kova.cart": cart, "m.lua": "" }).gpu, undefined);
const slow = Date.now();
sensitive("s5$".repeat(37000), true);
assert.ok(Date.now() - slow < 3000, "the word filter can be made to hang");
for (const g of JSON.parse(read("games/index.json"))) kova.checkContent(kova.decode(JSON.parse(read(`games/${g.id}.json`)).files)).forEach(f => assert.fail(`game ${g.id}: ${f}`));
// Every page has the same header and footer, and links only to things that exist.
const frames = new Set(), pages = readdirSync(new URL("docs", root)).filter(n => n.endsWith(".html"));
for (const page of pages) {
  const html = read("docs/" + page);
  frames.add([/<header>[^]*<\/header>/, /<footer>[^]*<\/footer>/].map(r => r.exec(html)[0]).join("").replace(' aria-current="page"', ""));
  for (const [, link] of html.matchAll(/(?:href|src)="(?!https?:|data:)([^"]+)"/g)) assert.ok(link === "./" || existsSync(new URL("docs/" + link.split("?")[0], root)), `${page} links to ${link}`);
  for (const [, link] of html.matchAll(/Weaponized-Toaster\/Kova\/(?:blob|raw)\/main\/([^"]+)"/g)) assert.ok(existsSync(new URL(link, root)), `${page} links to ${link}`);
}
// Browsers must never mix old and new scripts.
const versions = readdirSync(new URL("docs", root)).filter(n => /\.(html|js)$/.test(n))
  .flatMap(n => [...read("docs/" + n).matchAll(/["'](?:\.\/)?[a-z]+\.(?:js|css)(\?v=[0-9a-f]{8})?["']/g)].map(m => m[1]));
assert.ok(versions.length > 12 && versions[0] && new Set(versions).size === 1, "run tools/manifest.py: the website's files have different versions");
assert.ok(pages.length === 5 && frames.size === 1, "the pages' headers or footers differ");
// A new version needs its notes.
const version = read("src/kova/version.txt").trim();
assert.equal(read("changelog.md").match(/^## (\S+)/m)[1], version, "changelog.md does not start with this version");
assert.ok(read("latest.md").startsWith(`# Kova ${version}`), "latest.md is about another version");
console.log("website checks: pass");
