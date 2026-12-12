"use strict";

const fs = require("node:fs/promises");
const http = require("node:http");
const path = require("node:path");
const {execFile} = require("node:child_process");
const {promisify} = require("node:util");
const exec = promisify(execFile);
const version = "12.19.0"; // Match the FlutterFire Web SDK pinned by pubspec.lock.
const prefix = `https://www.gstatic.com/firebasejs/${version}/`;
const modules = ["app", "auth", "firestore-pipelines", "functions", "storage"];
const port = 14557;
const file = (name) => `firebase-${name}.js`;

async function webSdk(reportDir) {
  const dir = path.resolve("build/qa/sdk", version);
  await fs.mkdir(dir, {recursive: true});
  const content = new Map();
  for (const module of modules) {
    const name = file(module);
    const location = path.join(dir, name);
    let source;
    try { source = await fs.readFile(location, "utf8"); }
    catch (error) {
      if (error.code !== "ENOENT") throw error;
      const {stdout} = await exec("curl", ["--fail", "--silent", "--show-error",
        "--max-time", "30", prefix + name], {maxBuffer: 8 * 1024 * 1024});
      source = stdout;
      await fs.writeFile(location, source);
    }
    if (!/\bexport\s*\{/.test(source)) throw Error("Invalid Firebase SDK module: " + name);
    content.set("/" + name, source.replaceAll(prefix, "./"));
  }
  const server = http.createServer(async (request, response) => {
    response.setHeader("access-control-allow-origin", "*");
    response.setHeader("access-control-allow-headers", "content-type");
    const capture = /^\/screenshot\/([a-z0-9-]{1,96})\.png$/.exec(request.url);
    if (capture && request.method === "OPTIONS") {
      response.setHeader("access-control-allow-methods", "POST");
      response.writeHead(204).end();
      return;
    }
    if (capture && request.method === "POST") {
      try {
        const data = [];
        let bytes = 0;
        for await (const chunk of request) {
          bytes += chunk.length;
          if (bytes > 8 * 1024 * 1024) throw Error("Screenshot exceeds limit");
          data.push(chunk);
        }
        const png = Buffer.concat(data);
        if (!png.subarray(0, 8).equals(Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]))) {
          throw Error("Only PNG screenshot data is allowed");
        }
        await fs.writeFile(path.join(reportDir, capture[1] + ".png"), png);
        response.writeHead(204).end();
      } catch (_) { response.writeHead(400).end(); }
      return;
    }
    const source = content.get(request.url);
    if (request.method !== "GET" || !source) { response.writeHead(404).end(); return; }
    response.writeHead(200, {"content-type": "text/javascript"});
    response.end(source);
  });
  await new Promise((resolve, reject) => {
    server.once("error", reject);
    server.listen(port, "127.0.0.1", resolve);
  });
  return server;
}

module.exports = {webSdk};
