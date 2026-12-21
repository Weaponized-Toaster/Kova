// The submission robot, on a copy of games/. Run by tools/test.py.
import assert from "node:assert";
import { execFileSync } from "node:child_process";
import { cpSync, existsSync, mkdirSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { pack } from "../../docs/kova.js";

const root = fileURLToPath(new URL("../../", import.meta.url)), work = root + ".emu/robot/";
rmSync(work, { recursive: true, force: true });
mkdirSync(work, { recursive: true });
cpSync(root + "games", work + "games", { recursive: true });
const read = p => readFileSync(work + p, "utf8");
function robot(mode, login, body) {
  writeFileSync(work + "event.json", JSON.stringify({ issue: { body, user: { login } } }));
  writeFileSync(work + "out", "");
  execFileSync("node", [root + "tools/robot.mjs", mode], { cwd: work, stdio: "pipe",
    env: { ...process.env, KOVA_ROOT: work.replaceAll("\\", "/").replace(/\/$/, ""), GITHUB_EVENT_PATH: work + "event.json", GITHUB_OUTPUT: work + "out" } });
  return { ok: read("out") === "ok=true\n", text: read("comment.md") };
}
const game = (id, code, title = "Fun") => pack({ "kova.cart": `{ id = "${id}", title = "${title}", author = "@Al\`ice", main = "main.lua" }`, "main.lua": code }, "A <b>game</b>");

let r = robot("check", "alice", "hello\n" + await game("alice.fun", "http.get()"));
assert.ok(r.ok && /1 thing that could be malicious/.test(r.text) && r.text.includes("`@Al ice`"), r.text);
assert.ok(!existsSync(work + "games/1003.json"), "checking must not publish");
r = robot("publish", "alice", await game("alice.fun", "one"));
assert.ok(r.ok && r.text.includes("**1003**"));
r = robot("publish", "bob", await game("bob.other", "two"));
assert.ok(r.text.includes("**1004**"));
r = robot("publish", "alice", await game("alice.fun", "three", "Fun 2"));
assert.ok(r.text.includes("**1003**"), "an update keeps its ID");
let index = JSON.parse(read("games/index.json"));
assert.deepEqual(index.map(g => [g.id, g.title]), [[1001, "Snake"], [1002, "Tunnel Runner"], [1003, "Fun 2"], [1004, "Fun"]]);
assert.equal(atob(JSON.parse(read("games/1003.json")).files["main.lua"]), "three");
for (const [who, body, why] of [["bob", await game("alice.fun", "x"), /someone else/], ["bob", await game("Kova.Snake", "x"), /someone else/],
  ["bob", await game("kova.new", "x"), /own games/], ["bob", "nothing here", /no game/], ["bob", null, /no game/]]) {
  r = robot("publish", who, body);
  assert.ok(!r.ok && why.test(r.text), r.text);
}
assert.equal(JSON.parse(read("games/index.json")).length, 4);
console.log("robot checks: pass");
