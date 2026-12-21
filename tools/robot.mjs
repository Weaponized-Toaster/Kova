// Turns game submissions (GitHub issues made by the website) into games/<id>.json. Used by .github/workflows/games.yml.
// Submitted games are only read, never run.
//   node tools/robot.mjs check     checks the submission; writes a comment to comment.md
//   node tools/robot.mjs publish   also gives it an ID and adds it to games/
//   node tools/robot.mjs own       refreshes Kova's own games in games/
import { readFileSync, writeFileSync, readdirSync, existsSync } from "node:fs";
import { Blocked, checkPublic, encode, readGame, unpack } from "../docs/kova.js";
import { sensitive } from "../docs/words.js";

const ROOT = process.env.KOVA_ROOT ? new URL(`file:///${process.env.KOVA_ROOT}/`) : new URL("../", import.meta.url);
const OWNER = "Weaponized-Toaster", SITE = "https://weaponized-toaster.github.io/Kova/";
const at = path => new URL(path, ROOT);
const plain = s => "`" + String(s).replace(/[`\r\n]/g, " ") + "`"; // so nothing in it is a link or a mention

function add(files, description, owner) {
  checkPublic({ description, "GitHub name": owner });
  const { pictures, ...info } = readGame(files);
  const index = existsSync(at("games/index.json")) ? JSON.parse(readFileSync(at("games/index.json"), "utf8")) : [];
  const old = index.find(g => g.cart.toLowerCase() === info.cart.toLowerCase());
  if (old && old.owner !== owner) throw new Error(`The id "${info.cart}" in kova.cart already belongs to someone else's game. Choose another.`);
  if (!old && info.cart.toLowerCase().startsWith("kova.") && owner !== OWNER) throw new Error('Ids that start with "kova." are for Kova\'s own games. Choose another.');
  const id = old?.id ?? Math.max(0, ...index.map(g => g.id)) + 1;
  const game = { id, ...info, description: description.trim(), owner };
  const save = () => {
    const packed = JSON.stringify({ ...game, files: encode(files) }) + "\n";
    const path = at(`games/${id}.json`);
    if (existsSync(path) && readFileSync(path, "utf8") === packed) return;
    writeFileSync(path, packed);
    const list = [...index.filter(g => g !== old), game].sort((a, b) => a.id - b.id);
    writeFileSync(at("games/index.json"), "[\n" + list.map(g => JSON.stringify(g)).join(",\n") + "\n]\n");
  };
  return { game, old, save, pictures };
}

const mode = process.argv[2];
if (mode === "own") {
  const about = {
    snake: "The classic. Eat apples, grow longer, and don't bite yourself.",
    tunnel: "Fly down a twisting 3D tunnel and dodge the gates. Hold Space to boost for double points.",
  };
  for (const [name, description] of Object.entries(about)) {
    const dir = at(`src/kova/carts/${name}/`);
    add(Object.fromEntries(readdirSync(dir).sort().map(n => [n, readFileSync(new URL(n, dir)).toString("latin1")])), description, OWNER).save();
  }
} else {
  const { issue } = JSON.parse(readFileSync(process.env.GITHUB_EVENT_PATH, "utf8"));
  let comment, ok = false, blocked = false;
  try {
    if (sensitive(issue.title ?? "", true).length) throw new Blocked("The title has sensitive content.");
    const { files, description } = await unpack(issue.body ?? "");
    const { game, old, save, pictures } = add(files, description, issue.user.login);
    ok = true;
    if (mode === "publish") {
      save();
      comment = `Published! ${plain(game.title)} has the ID **${game.id}**.\n\n`
        + `In Kova, put in a blank floppy, choose INSTALL NEW GAME and type ${game.id}. In about 5 minutes it also gets [its own page](${SITE}game.html?id=${game.id}).\n\n`
        + "To change the game later, submit it again from the same GitHub account with the same `id` in kova.cart. It keeps its number.";
    } else {
      const warnings = game.warnings.length
        ? `**The verifier found ${game.warnings.length} thing${game.warnings.length > 1 ? "s" : ""} that could be malicious:**\n${game.warnings.map(w => "- " + plain(w)).join("\n")}\n\nPlayers will see this too.`
        : "The verifier found nothing suspicious.";
      const main = files[game.main].replace(/`{3,}/g, "'''");
      comment = `${old ? `An update of game ${old.id}` : "A new game"}: ${plain(game.title)} by ${plain(game.author)}, ${Math.ceil(game.bytes / 1000)} KB, `
        + `with the files ${Object.keys(files).map(plain).join(", ")}.\n\n${warnings}\n\n`
        + "No sensitive words were found." + (pictures.length ? ` **Pictures can't be checked: ${pictures.map(plain).join(", ")}.**` : "") + "\n\n"
        + `Waiting for @${OWNER}, who can publish it by adding the \`approved\` label.\n\n`
        + `<details><summary>${plain(game.main)}</summary>\n\n\`\`\`lua\n${main.slice(0, 40000)}\n\`\`\`\n</details>`;
    }
  } catch (e) {
    // Other mistakes can quote the game, so those must not repeat a sensitive word either.
    const why = e instanceof Blocked ? e.message : sensitive(e.message, true).length ? "It has sensitive content." : null;
    blocked = why !== null;
    comment = blocked ? `This game was blocked: ${plain(why)}\n\nIf you can take that out, submit it again from [the website](${SITE}share.html).` : `This game can't be published yet: ${plain(e.message)}\n\nFix it and submit it again from [the website](${SITE}share.html).`;
  }
  writeFileSync("comment.md", comment + "\n");
  if (process.env.GITHUB_OUTPUT) writeFileSync(process.env.GITHUB_OUTPUT, `ok=${ok}\nblocked=${blocked}\n`, { flag: "a" });
  console.log(comment);
}
