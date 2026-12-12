"use strict";

const fs = require("node:fs");
const path = require("node:path");
const {isDeepStrictEqual} = require("node:util");
const {COLLECTION, entryHash, validateTree, plainEntry, saveEntry} = require("./service_taxonomy");
const {isStagingProject} = require("./service_billing_environment");

const DATA = path.join(__dirname, "data", "service_taxonomy_uk.json");
const PRODUCTION = "builder-jobs-app";

function counts(entries) {
  const types = {};
  const roots = {};
  for (const entry of entries) {
    types[entry.type] = (types[entry.type] || 0) + 1;
    if (!["category", "subcategory"].includes(entry.type)) {
      roots[entry.rootId] = (roots[entry.rootId] || 0) + 1;
    }
  }
  return {total: entries.length, categories: types.category || 0,
    subcategories: types.subcategory || 0, items: Object.values(roots).reduce((a, b) => a + b, 0),
    verifiedQualifications: types.qualification || 0, types, roots};
}

function load(file = DATA) {
  const entries = JSON.parse(fs.readFileSync(file, "utf8"));
  if (!Array.isArray(entries) || !entries.length) throw Error("Expected a non-empty catalogue");
  validateTree(entries);
  return entries;
}

function planSeed(entries, existing) {
  const fromSeed = new Map(entries.map((entry) => [entry.id, entry]));
  const operations = [];
  const effective = new Map();
  for (const [id, document] of existing) effective.set(id, plainEntry(document));
  for (const entry of entries) {
    const document = existing.get(entry.id);
    const before = plainEntry(document);
    let action = "insert";
    if (before) {
      if (isDeepStrictEqual(before, entry)) action = "unchanged";
      else if (!document.seedHash || document.seedHash !== entryHash(before)) {
        action = "preserve_admin";
      } else {
        action = "update";
      }
    }
    if (action === "insert" || action === "update") effective.set(entry.id, entry);
    operations.push({entry, before, action});
  }
  for (const [id, document] of existing) {
    if (!fromSeed.has(id)) operations.push({entry: plainEntry(document), action: "preserve_unlisted"});
  }
  validateTree([...effective.values()]);
  return operations;
}

async function importSeed(db, entries, apply) {
  const existing = new Map();
  // Operator-only import audit: page the stored catalogue for uniqueness and
  // parent/replacement validation. Production search never scans the collection.
  let last;
  for (;;) {
    let query = db.collection(COLLECTION).orderBy("__name__").limit(200);
    if (last) query = query.startAfter(last);
    const page = await query.get();
    for (const doc of page.docs) existing.set(doc.id, doc.data());
    if (page.size < 200) break;
    last = page.docs.at(-1);
  }
  const plan = planSeed(entries, existing);
  if (apply) {
    const writes = plan.filter(({action}) => action === "insert" || action === "update");
    const order = ({entry}) => entry.type === "category" ? (entry.active ? 0 : 5) :
      entry.type === "subcategory" ? (entry.active ? 1 : 4) : entry.active ? 2 : 3;
    for (const {entry, before} of writes.sort((a, b) => order(a) - order(b))) {
      await db.runTransaction((tx) => saveEntry(db, tx, entry, {seed: true, expected: before}));
    }
  }
  return plan.map(({entry, action}) => ({id: entry.id, action}));
}

function seedTarget(projectId, {staging = false, production = false, emulator, expectedProject} = {}) {
  if (production && !staging && !emulator && projectId === PRODUCTION &&
      expectedProject === PRODUCTION) return "production";
  if (!staging && !production && typeof projectId === "string" && /^demo-[a-z0-9-]+$/.test(projectId) &&
      /^(127\.0\.0\.1|localhost):[0-9]+$/.test(emulator || "")) return "emulator";
  if (staging && !production && !emulator && isStagingProject(projectId) &&
      projectId === expectedProject) return "staging";
  throw Error("Use a local demo emulator, isolated staging, or explicitly authorized production.");
}

function requireStagingSeedMarker(projectId, flags) {
  if (flags?.stagingProjectId !== projectId || flags?.sandboxBillingEnabled !== false) {
    throw Error("Mark the isolated project for Services staging and turn Sandbox billing off before import.");
  }
}

function requireProductionSeedMarker(flags) {
  if (flags?.catalogueImportProjectId !== PRODUCTION ||
      flags?.catalogueEnabled !== false ||
      flags?.providerOnboardingEnabled !== false ||
      flags?.publicDirectoryEnabled !== false ||
      flags?.sandboxBillingEnabled !== false) {
    throw Error("Authorize this import on builder-jobs-app and keep Services exposure and billing off.");
  }
}

async function main() {
  const args = process.argv.slice(2);
  if (args.some((arg) => !["--dry-run", "--apply", "--staging", "--production"].includes(arg) &&
      !arg.startsWith("--file=") && !arg.startsWith("--project=")) ||
      (args.includes("--dry-run") && args.includes("--apply")) ||
      (args.includes("--staging") && args.includes("--production")) ||
      ((args.includes("--staging") || args.includes("--production")) &&
        (!args.some((arg) => arg.startsWith("--project=")) ||
        !args.some((arg) => ["--dry-run", "--apply"].includes(arg)) ||
        args.some((arg) => arg.startsWith("--file="))))) throw Error("Invalid arguments");
  const entries = load(args.find((arg) => arg.startsWith("--file="))?.slice(7));
  console.log(JSON.stringify(counts(entries), null, 2));
  const projectId = args.find((arg) => arg.startsWith("--project="))?.slice(10);
  if (!projectId && !args.includes("--apply")) return;
  const target = seedTarget(projectId, {staging: args.includes("--staging"),
    production: args.includes("--production"), emulator: process.env.FIRESTORE_EMULATOR_HOST,
    expectedProject: args.includes("--production") ? process.env.STROYKA_CATALOGUE_IMPORT_APPROVAL :
      process.env.STROYKA_STAGING_PROJECT_ID});
  const {initializeApp, deleteApp} = require("firebase-admin/app");
  const {getFirestore} = require("firebase-admin/firestore");
  const app = initializeApp({projectId});
  try {
    const db = getFirestore(app);
    if (target === "staging") {
      const flags = await db.doc("feature_flags/stroyka_services").get();
      requireStagingSeedMarker(projectId, flags.data());
    }
    if (target === "production") {
      const flags = await db.doc("feature_flags/stroyka_services").get();
      requireProductionSeedMarker(flags.data());
    }
    const operations = await importSeed(db, entries, args.includes("--apply"));
    const summary = {};
    for (const {action} of operations) summary[action] = (summary[action] || 0) + 1;
    console.log(JSON.stringify({mode: args.includes("--apply") ? "apply" : "dry-run",
      projectId, summary, protectedIds: operations.filter(({action}) => action.startsWith("preserve"))}, null, 2));
  } finally {
    await deleteApp(app);
  }
}

if (require.main === module) main().catch((error) => {
  console.error(error.message);
  process.exitCode = 1;
});

module.exports = {counts, load, planSeed, importSeed, seedTarget,
  requireStagingSeedMarker, requireProductionSeedMarker};
