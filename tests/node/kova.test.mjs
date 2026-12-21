// The website's half of the game checks. Run by tools/test.py after the emulator tests.
import assert from "node:assert";
import { readFileSync, readdirSync } from "node:fs";
import * as kova from "../../docs/kova.js";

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
// A new version needs its notes.
const version = read("src/kova/version.txt").trim();
assert.equal(read("changelog.md").match(/^## (\S+)/m)[1], version, "changelog.md does not start with this version");
assert.ok(read("latest.md").startsWith(`# Kova ${version}`), "latest.md is about another version");
console.log("website checks: pass");
