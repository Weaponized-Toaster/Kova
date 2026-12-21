// The website on this computer: node tools/serve.mjs, then open http://localhost:8460/docs/
import { createServer } from "node:http";
import { readFile } from "node:fs/promises";
const root = new URL("../", import.meta.url), types = { html: "text/html", css: "text/css", js: "text/javascript", json: "application/json", png: "image/png" };
createServer(async (q, a) => {
  const path = new URL(q.url, "http://x").pathname.replace(/\/$/, "/index.html");
  try {
    if (!/^\/(docs|games)\//.test(path)) throw 0;
    const data = await readFile(new URL("." + path, root));
    a.writeHead(200, { "content-type": types[path.split(".").pop()] ?? "text/plain" }).end(data);
  } catch { a.writeHead(404).end(); }
}).listen(8460, "127.0.0.1");
