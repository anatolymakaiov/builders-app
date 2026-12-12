"use strict";

const path = require("node:path");
const os = require("node:os");
const fs = require("node:fs");
const {execFileSync} = require("node:child_process");
const {project} = require("./safety.cjs");
const bundle = "com.makaiov.builderjob.qa";
const entry = "integration_test/qa_native_test.dart";
const xcrun = (args) => execute("xcrun", args);
const sdk = process.env.ANDROID_HOME || path.join(os.homedir(), "Library/Android/sdk");
const adb = path.join(sdk, "platform-tools", "adb");
const define = (phase) => ["STROYKA_QA=true", "STROYKA_QA_PROJECT=" + project, "STROYKA_QA_PHASE=" + phase];

function execute(binary, args, env = process.env) {
  return execFileSync(binary, args, {env, encoding: "utf8", timeout: 60000, maxBuffer: 16 * 1024 * 1024});
}

function device(platform) {
  if (platform === "android") {
    const avds = execute(adb, ["devices"]).split("\n")
      .map((line) => /^\s*(emulator-\d+)\s+device\s*$/.exec(line)?.[1]).filter(Boolean);
    const id = process.env.STROYKA_QA_ANDROID_DEVICE || avds[0];
    if (!avds.includes(id)) throw Error("Start a local Android Emulator (physical devices are prohibited).");
    return id;
  }
  const booted = Object.values(JSON.parse(xcrun(["simctl", "list", "devices", "booted", "-j"])).devices).flat();
  const id = process.env.STROYKA_QA_IOS_DEVICE || booted.find((d) => d.isAvailable)?.udid;
  if (!booted.some((d) => d.udid === id && d.isAvailable)) throw Error("Boot an iOS Simulator (physical devices are prohibited).");
  return id;
}

function verifyAndroid(artifact) {
  const version = fs.readdirSync(path.join(sdk, "build-tools")).sort().at(-1);
  const aapt = path.join(sdk, "build-tools", version, "aapt");
  const pkg = execute(aapt, ["dump", "badging", artifact]);
  const resources = execute(aapt, ["dump", "resources", artifact]);
  if (!pkg.includes("package: name='" + bundle + "'") ||
      /string\/(google_app_id|gcm_defaultSenderId|project_id|google_storage_bucket|default_web_client_id)\b/.test(resources)) {
    throw Error("Unsafe QA APK package or production Firebase resources.");
  }
  const manifest = execute(aapt, ["dump", "xmltree", artifact, "AndroidManifest.xml"]);
  if (!/usesCleartextTraffic[^\n]*0xffffffff/.test(manifest)) {
    throw Error("QA APK cannot use the required HTTP emulator routes.");
  }
}

function prepareIosApp(reportDir) {
  const original = path.resolve("build/qa-native-ios", "Build", "Products", "Debug-iphonesimulator", "Runner.app");
  const app = path.join(reportDir, "Runner.app");
  fs.cpSync(original, app, {recursive: true, verbatimSymlinks: true});
  const info = path.join(app, "Info.plist");
  for (const config of fs.readdirSync(app, {recursive: true})) {
    if (path.basename(config) === "GoogleService-Info.plist") fs.unlinkSync(path.join(app, config));
  }
  execute("/usr/libexec/PlistBuddy", ["-c", "Set :CFBundleIdentifier " + bundle, info]);
  for (const key of ["CFBundleURLTypes", "FacebookAppID", "FacebookClientToken", "GIDClientID", "GIDServerClientID"]) {
    try { execute("/usr/libexec/PlistBuddy", ["-c", "Delete :" + key, info]); }
    catch (error) { if (!String(error.stderr).includes("Does Not Exist")) throw error; }
  }
  const id = execute("/usr/libexec/PlistBuddy", ["-c", "Print :CFBundleIdentifier", info]).trim();
  if (id !== bundle || fs.readdirSync(app, {recursive: true}).some((f) => path.basename(f) === "GoogleService-Info.plist")) {
    throw Error("Unsafe iOS Simulator QA app.");
  }
  execute("codesign", ["--force", "--sign", "-", app]);
  execute("codesign", ["--verify", app]);
  return app;
}

function simulatorEntitlements() {
  // Link the entitlement section used by Xcode for Simulator executables.
  const identity = "LOCALQA000." + bundle;
  const entitlements = path.resolve("build/qa-native-ios", "ios-qa.entitlements");
  const data = `<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>application-identifier</key><string>${identity}</string>
<key>keychain-access-groups</key><array><string>${identity}</string></array>
</dict></plist>`;
  fs.mkdirSync(path.dirname(entitlements), {recursive: true});
  if (!fs.existsSync(entitlements) || fs.readFileSync(entitlements, "utf8") !== data) {
    fs.writeFileSync(entitlements, data);
  }
  return entitlements;
}

async function nativeSuite({platform, phase, run, childEnv, reportDir, flutter}) {
  const target = device(platform);
  const append = phase === "solo" ? platform : platform + "-" + phase;
  const defs = define(phase);
  let artifact;
  if (platform === "android") {
    const emulatorJava = childEnv.JAVA_HOME;
    const emulatorPath = childEnv.PATH;
    const gradleJava = process.env.STROYKA_QA_GRADLE_JAVA_HOME ||
      (process.platform === "darwin" ? execute("/usr/libexec/java_home", ["-v", "17"]).trim() : emulatorJava);
    if (!gradleJava) throw Error("Set STROYKA_QA_GRADLE_JAVA_HOME to a Gradle-compatible JDK (17 or 21).");
    childEnv.JAVA_HOME = gradleJava;
    childEnv.PATH = path.join(gradleJava, "bin") + path.delimiter + emulatorPath;
    try {
      if (!await run(append + "-gradle-jdk", "QA JDK", platform, flutter,
        ["config", "--jdk-dir=" + gradleJava])) return false;
      if (!await run(append + "-build", "QA build", platform, flutter,
        ["build", "apk", "--debug", "--no-pub", "-t", entry,
          ...defs.map((v) => "--dart-define=" + v)])) return false;
    } finally {
      childEnv.JAVA_HOME = emulatorJava;
      childEnv.PATH = emulatorPath;
    }
    artifact = path.resolve("build/app/outputs/flutter-apk/app-debug.apk");
    verifyAndroid(artifact);
  } else {
    const args = ["-workspace", "ios/Runner.xcworkspace", "-scheme", "Runner", "-configuration", "Debug",
      "-sdk", "iphonesimulator", "-destination", "id=" + target,
      "-derivedDataPath", path.resolve("build/qa-native-ios"),
      "ARCHS=" + (process.arch === "arm64" ? "arm64" : "x86_64"), "ONLY_ACTIVE_ARCH=YES",
      "CODE_SIGNING_ALLOWED=NO", "LD_ENTITLEMENTS_SECTION=" + simulatorEntitlements(),
      "FLUTTER_TARGET=" + entry,
      "DART_DEFINES=" + defs.map((v) => Buffer.from(v).toString("base64")).join(","), "build"];
    if (!await run(append + "-pods", "QA dependencies", platform, flutter,
      ["build", "ios", "--simulator", "--config-only", "--debug", "--no-pub", "-t", entry,
        ...defs.map((v) => "--dart-define=" + v)])) return false;
    if (!await run(append + "-build", "QA build", platform, "xcodebuild", args)) return false;
    artifact = prepareIosApp(reportDir);
  }
  childEnv.STROYKA_QA_DEVICE_PLATFORM = append;
  const result = await run(append + "-ui", "Authenticated Provider UI", platform, flutter,
    ["drive", "--no-pub", "--debug", "-d", target, "--driver=test_driver/qa_driver.dart",
      "--target=" + entry, "--use-application-binary=" + artifact,
      ...defs.map((v) => "--dart-define=" + v)], "Service Provider",
    "Synthetic Firebase SDK + Firestore Source.server", {timeoutMs: 220000});
  if (!result) {
    const screenshot = path.join(reportDir, append + "-device-failure.png");
    try {
      if (platform === "android") fs.writeFileSync(screenshot, execFileSync(adb,
        ["-s", target, "exec-out", "screencap", "-p"], {timeout: 10000, maxBuffer: 8 * 1024 * 1024}));
      else xcrun(["simctl", "io", target, "screenshot", screenshot]);
    } catch (_) { /* The simulator may not have launched. */ }
  }
  if (platform === "android") {
    try {
      const pid = execute(adb, ["-s", target, "shell", "pidof", bundle]).trim();
      if (/^\d+$/.test(pid)) fs.writeFileSync(path.join(reportDir, append + "-logcat.log"),
        execute(adb, ["-s", target, "logcat", "-d", "--pid=" + pid, "-t", "700"]));
    } catch (_) { /* flutter drive already captured the app log. */ }
  }
  return result;
}

module.exports = {nativeSuite};
