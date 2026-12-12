"use strict";

const fs = require("node:fs");
const path = require("node:path");
const {spawn} = require("node:child_process");
const {project, ports, requireHub, requireEnvironment} = require("./safety.cjs");
const {webSdk} = require("./web_sdk.cjs");
const {nativeSuite} = require("./native.cjs");
const root = path.resolve(__dirname, "../..");
process.chdir(root);
const [requested = "smoke", ...files] = process.argv.slice(2);
const mode = {full: "all", "cross-platform": "cross"}[requested] || requested;
const suites = ["smoke", "flutter", "backend", "browser", "web", "android", "ios", "cross", "all"];
const internal = mode.startsWith("_internal-");
if (!internal && !suites.includes(mode)) {
  console.error("Usage: node scripts/qa/run.cjs " + suites.join("|") + " [test files]");
  process.exit(2);
}
const id = new Date().toISOString().replace(/[:.]/g, "-") + "-" + process.pid;
const reportDir = path.resolve(process.env.STROYKA_QA_REPORT_DIR || path.join("build/qa", id));
if (!reportDir.startsWith(path.join(root, "build", "qa") + path.sep)) {
  throw Error("QA report output must be under build/qa/");
}
const childEnv = {...process.env, CI: "true", FIREBASE_CLI_DISABLE_UPDATE_CHECK: "1",
  TZ: "Europe/London", STROYKA_QA_REPORT_DIR: reportDir, FLUTTER_SUPPRESS_ANALYTICS: "true"};
const node = process.execPath;
const flutter = process.env.FLUTTER_BIN || "flutter";
const firebase = process.env.FIREBASE_BIN || "firebase";
const smoke = "test/qa/registration_smoke_test.dart";
const results = [];
fs.mkdirSync(reportDir, {recursive: true});

async function run(name, area, platform, command, args, accountRole = "all", backend = "not asserted",
  {timeoutMs = 900000} = {}) {
  const start = Date.now();
  const result = await new Promise((resolve) => {
    const logfile = fs.createWriteStream(path.join(reportDir, name + ".log"));
    const child = spawn(command, args, {env: childEnv, stdio: ["ignore", "pipe", "pipe"]});
    let tail = "";
    let deadline;
    const timeout = setTimeout(() => {
      tail += "\nQA process timed out.\n";
      child.kill("SIGTERM");
      deadline = setTimeout(() => child.kill("SIGKILL"), 7000);
    }, timeoutMs);
    for (const pipe of [child.stdout, child.stderr]) pipe.on("data", (s) => {
      logfile.write(s);
      tail = (tail + s).slice(-6000);
    });
    const finish = (code) => logfile.end(() => resolve({code, tail}));
    child.once("error", (e) => { tail = e.message; });
    child.once("close", (code) => {
      clearTimeout(timeout);
      clearTimeout(deadline);
      finish(code);
    });
  });
  const dart = [...result.tail.matchAll(/\+(\d+)(?: ~([0-9]+))?(?: -([0-9]+))?: (?:All tests passed!|Some tests failed\.)/g)].at(-1);
  const count = (n) => {
    const value = result.tail.match(new RegExp(`^(?:ℹ|#) ${n} (\\d+)$`, "m"))?.[1];
    return value == null ? null : Number(value);
  };
  const counts = dart ? {passed: Number(dart[1]), skipped: Number(dart[2] || 0),
    failed: Number(dart[3] || 0)} : {passed: count("pass"), skipped: count("skipped"), failed: count("fail")};
  const captures = name === "web-registration" || name.endsWith("-ui")
    ? fs.readdirSync(reportDir).filter((file) => file.endsWith(".png")) : [];
  results.push({name, area, platform, accountRole, durationMs: Date.now() - start,
    status: result.code === 0 ? "PASS" : "FAIL", exitCode: result.code,
    log: name + ".log", screenshots: captures, backendVerification: result.code === 0 ? backend : "not established",
    counts, errorDetails: result.code === 0 ? null : "Nonzero test exit. See the local diagnostic log."});
  console.log(`${results.at(-1).status} ${name} ${((Date.now() - start) / 1000).toFixed(1)}s`);
  if (result.code !== 0) { console.error(result.tail.slice(-2600)); process.exitCode = 1; }
  return result.code === 0;
}

function emulatorConfig(demoProject, suite) {
  const config = require("../../firebase.json");
  const work = path.join(reportDir, "emulator", suite);
  const functionsDir = path.join(work, "functions");
  fs.mkdirSync(functionsDir, {recursive: true});
  for (const name of ["firestore.rules", "firestore.indexes.json", "storage.rules"]) {
    fs.copyFileSync(name, path.join(work, name));
  }
  for (const f of ["functions.cjs", "safety.cjs"]) fs.copyFileSync(path.join(__dirname, f), path.join(functionsDir, f));
  fs.symlinkSync(path.join(root, "functions", "node_modules"), path.join(functionsDir, "node_modules"));
  const manifest = require("../../functions/package.json");
  fs.writeFileSync(path.join(functionsDir, "package.json"), JSON.stringify({...manifest, scripts: {}, main: "functions.cjs"}));
  fs.writeFileSync(path.join(functionsDir, "entry.json"),
    JSON.stringify({source: path.join(root, "functions", "index.js")}));
  fs.writeFileSync(path.join(functionsDir, ".secret.local"), [
    "ASK_STROYKA_OPENAI_API_KEY", "IDEAL_POSTCODES_API_KEY", "GOCARDLESS_ACCESS_TOKEN",
    "GOCARDLESS_WEBHOOK_SECRET", "STROYKA_SERVICES_GC_SANDBOX_TOKEN", "STROYKA_SERVICES_GC_SANDBOX_WEBHOOK_SECRET",
  ].map((s) => s + "=qa-disabled").join("\n") + "\n");
  const output = path.join(work, "firebase.json");
  fs.writeFileSync(output, JSON.stringify({firestore: config.firestore, storage: config.storage,
    functions: {source: "functions"}, emulators: {ui: {enabled: false}, singleProjectMode: false,
      ...Object.fromEntries(Object.entries(ports).map(([k, port]) => [k, {host: "127.0.0.1", port}]))}}));
  Object.assign(childEnv, {GCLOUD_PROJECT: demoProject, GOOGLE_CLOUD_PROJECT: demoProject,
    XDG_CONFIG_HOME: path.join(work, "config")});
  // Prevent inherited live credentials/config or endpoint overrides during emulation.
  for (const key of Object.keys(childEnv)) {
    if (/^(FIREBASE_|GOOGLE_APPLICATION_CREDENTIALS$|GCLOUD_ACCESS_TOKEN$|CLOUDSDK_AUTH_|.*_EMULATOR_HOST$)/.test(key) &&
        !["FIREBASE_BIN", "FIREBASE_CLI_DISABLE_UPDATE_CHECK"].includes(key)) delete childEnv[key];
  }
  return output;
}

function emulated(suite, selection = []) {
  const demoProject = suite === "backend" ? "demo-stroyka-services" : project;
  const config = emulatorConfig(demoProject, suite);
  return run(suite, suite === "backend" ? "Rules and business contracts" : "Authentication and persistence",
    suite, firebase, ["emulators:exec", "--project", demoProject, "--config", config, "--only",
      suite === "backend" ? "firestore,storage" : "auth,firestore,storage,functions",
      [node, __filename, "_internal-" + suite, ...selection].map((s) => "'" + s.replaceAll("'", "'\"'\"'") + "'").join(" ")],
    suite === "backend" ? "all" : "Worker, Employer, Provider",
    suite === "backend" ? "Firestore and Storage Rules" : "See individual integration assertions");
}

const browserDefault = fs.readdirSync("test").filter((f) => /^web.*_test\.dart$/.test(f) ||
  /^(portrait_web_auth|admin_(directory|operations)_page|service_(provider_workspace|directory|review_views|billing_panel))_test\.dart$/.test(f))
  .map((f) => "test/" + f);
const flutterBase = ["test", "--no-pub", "--reporter", "expanded"];
function flutterSuite(chrome, args) {
  return run(chrome ? "browser-widget" : "flutter", "Regression", chrome ? "Chrome widget" : "Flutter VM",
    flutter, [...flutterBase, ...(chrome ? ["--platform", "chrome"] : []), ...args]);
}

async function main() {
  if (internal) {
    const target = mode.slice(10);
    const expected = target === "backend" ? "demo-stroyka-services" : project;
    if (process.env.GCLOUD_PROJECT !== expected) throw Error("No QA emulator project");
    await requireHub({backendOnly: target === "backend"});
    if (target === "backend") {
      const paths = files.length ? files : fs.readdirSync("functions/test").filter((s) => s.endsWith(".test.js"))
        .map((s) => "functions/test/" + s);
      await run("node-suites", "Business, Firestore/Storage rules", "Node", node,
        ["--test", "--test-timeout=60000", "--test-concurrency=1", ...paths],
        "all", "Local Rules and backend assertions");
      return;
    }
    requireEnvironment();
    if (!await run("fixtures", "Seed", "Firebase emulators", node, ["scripts/qa/fixtures.cjs"])) return;
    if (!await run("emulator-probe", "Provider registration and isolation", "Firebase REST", node,
      ["scripts/qa/emulator_probe.cjs"], "Provider and Worker", "Auth, Functions, server Firestore reads and denials")) return;
    const native = (platform, phase) => nativeSuite({platform, phase, run, childEnv, reportDir, flutter});
    if (target === "android" || target === "ios") {
      await native(target, "solo");
      return;
    }
    const defs = ["--dart-define=STROYKA_QA=true", `--dart-define=STROYKA_QA_PROJECT=${project}`];
    const server = await webSdk(reportDir);
    const browser = path.join(reportDir, "chrome-local");
    try {
      fs.copyFileSync(path.join(__dirname, "chrome-local.sh"), browser);
      fs.chmodSync(browser, 0o700);
      childEnv.STROYKA_QA_CHROME_BINARY = process.env.CHROME_EXECUTABLE || (process.platform === "darwin"
        ? "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" : "google-chrome");
      childEnv.CHROME_EXECUTABLE = browser;
      const calendar = "test/qa/calendar_persistence_test.dart";
      const workspace = "test/qa/provider_handoff_test.dart";
      const web = (name, labels, paths, options = []) =>
        run(name, labels, "Chrome", flutter, [
          ...flutterBase, "--platform", "chrome", ...defs, ...options, ...paths,
        ], "Worker, Employer, Provider", "Auth, Functions and server Firestore reads");
      if (target === "cross") {
        const created = await web("web-handoff-write", "Provider draft and Worker calendar creation",
          [calendar, workspace]);
        const read = await native("android", created ? "read" : "solo");
        const edited = await native("ios", created && read ? "edit" : "solo");
        if (created && read && edited) {
          await web("web-handoff-read", "Worker calendar readback and cross-client chat history",
            [calendar, "test/qa/chat_handoff_test.dart"],
            ["--dart-define=STROYKA_QA_CALENDAR_READBACK=true"]);
        }
      } else {
        await web("web-registration", "Registration and persistence", files.length ? files :
          [smoke, calendar, "test/qa/password_reset_e2e_test.dart"],
          process.env.STROYKA_QA_TEST_NAME ? ["--name", process.env.STROYKA_QA_TEST_NAME] : []);
      }
    } finally { server.close(); }
    return;
  }
  if (mode === "all" && files.length) throw Error("Select one suite when passing test files.");
  if (mode === "flutter" || mode === "all") await flutterSuite(false, files);
  if (["smoke", "all", "web"].includes(mode)) {
    if (!await run("demo-guard", "Isolation", "Node", node, ["--test", "scripts/qa/safety.test.cjs"])) return;
  }
  if (mode === "browser" || mode === "all") await flutterSuite(true, files.length ? files : browserDefault);
  if (mode === "backend" || mode === "all") await emulated("backend", files);
  if (["smoke", "all", "web"].includes(mode)) await emulated("web", files);
  if (["android", "ios", "cross"].includes(mode)) await emulated(mode, files);
  if (mode === "all") {
    await emulated("cross");
  }
}

main().catch((e) => {
  console.error(e.message);
  results.push({name: mode, status: "BLOCKED", errorDetails: e.message});
  process.exitCode = 2;
}).finally(() => {
  const basename = internal ? mode.slice(10) + "-detail" : "report";
  const report = {project: mode.endsWith("backend") ? "demo-stroyka-services" : project,
    mode, results, untested: ["Physical devices", "External payment and AI",
    "Cross-platform employment", "Hosted Firebase"], blocked: results
    .filter((result) => result.status === "BLOCKED").map((result) => result.name)};
  fs.writeFileSync(path.join(reportDir, basename + ".json"), JSON.stringify(report, null, 2) + "\n");
  fs.writeFileSync(path.join(reportDir, basename + ".md"), "# STROYKA QA\n\n" +
    results.map((r) => {
      const count = r.counts?.passed == null ? "" :
        ` (${r.counts.passed} passed, ${r.counts.failed ?? 0} failed, ${r.counts.skipped ?? 0} skipped)`;
      const diagnostic = r.log ? ` [log](${r.log})` : "";
      const images = (r.screenshots ?? []).map((f) => ` [screenshot](${f})`).join("");
      const detail = !internal && ["web", "backend", "android", "ios", "cross"].includes(r.name)
        ? ` [details](${r.name}-detail.md)` : "";
      return `- ${r.status} ${r.name}: ${r.durationMs ?? "n/a"} ms${count}${diagnostic}${images}${detail}`;
    }).join("\n") + "\n\nBlocked: " + report.blocked.join(", ") +
    ".\n\nUntested: " + report.untested.join(", ") + ".\n");
});
