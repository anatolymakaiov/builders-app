"use strict";

const assert = require("node:assert/strict");
const test = require("node:test");
const fs = require("node:fs");
const path = require("node:path");
const {initializeTestEnvironment, assertSucceeds, assertFails} = require("@firebase/rules-unit-testing");
const {initializeApp, deleteApp} = require("firebase-admin/app");
const {getFirestore, Timestamp} = require("firebase-admin/firestore");
const {load, counts, planSeed, importSeed, seedTarget, requireStagingSeedMarker,
  requireProductionSeedMarker} = require("../service_taxonomy_seed");
const {validateTree, indexEntry, entryHash, normalize, saveEntry} = require("../service_taxonomy");
const {createTaxonomyHandlers} = require("../service_taxonomy_api");

const seed = load();
const byId = new Map(seed.map((item) => [item.id, item]));
const get = (id) => byId.get(id);

test("all seed entries are sourced, bounded and uniquely identified", () => {
  assert.deepEqual(Object.keys(counts(seed).roots),
    ["accounting_tax", "legal_support", "training_certification"]);
  assert.equal(counts(seed).items, 363);
  assert.equal(counts(seed).verifiedQualifications, 69);
  assert.ok(seed.filter((entry) => !["category", "subcategory"].includes(entry.type))
    .every((entry) => entry.sourceUrl && entry.lastChecked));
  assert.ok(seed.every((entry) => indexEntry(entry).lookup.length < 6000));
  assert.equal(normalize("Księgowość i płace"), "ksiegowosc i place");
  assert.ok(indexEntry(get("ofqual_603_0809_6")).lookup.includes("a|s|60308096"));
  assert.ok(indexEntry(get("self_employed_accounting")).lookup.includes("a|s|sole trader"));
  assert.equal(get("immigration_advice").policy, "authorisation_required");
  assert.equal(get("immigration_signposting").policy, "administrative_only");
  assert.equal(get("nrswa_england_o1").type, "assessment");
  assert.equal(get("cisrs_card_renewal").type, "card_renewal_assistance");
});

test("invalid names, codes, hierarchy and replacements fail closed", () => {
  const good = [get("training_certification"), get("trade_qualifications"), get("ofqual_603_0809_6")];
  assert.throws(() => validateTree([...good, {...good[2], id: "another"}]), /Duplicate/);
  assert.throws(() => validateTree([...good, {...good[2], id: "another", name: "Other"}]), /Duplicate/);
  assert.throws(() => validateTree([good[0], {...good[1], active: false}, good[2]]), /hierarchy/);
  assert.throws(() => validateTree([good[0], good[1], {...good[2], lastChecked: "2026-02-31"}]), /provenance/);
  assert.throws(() => validateTree([good[0], good[1], {...good[2],
    active: false, replacementId: "not_here"}]), /replacement/);
  assert.throws(() => validateTree([good[0], good[1], {...good[2],
    sourceUrl: "javascript:alert(1)"}]), /provenance/);
});

test("seed dry-run preserves curated edits, accepts managed updates, never deletes", () => {
  const root = get("accounting_tax");
  const group = get("self_employed_cis");
  const old = get("self_assessment");
  const stored = {...old, seedHash: entryHash(old)};
  const reordered = Object.fromEntries(Object.entries(stored).reverse());
  const revised = {...old, aliases: [...old.aliases, "tax declaration"]};
  const expected = (existing) => planSeed([root, group, revised], existing)
    .find((step) => step.entry.id === old.id).action;
  assert.equal(expected(new Map([[old.id, reordered]])), "update");
  assert.equal(expected(new Map([[old.id, {...stored, displayOrder: 999}]])), "preserve_admin");
  const plan = planSeed([root, group], new Map([[old.id, stored]]));
  assert.ok(plan.some((step) => step.action === "preserve_unlisted"));
});

test("catalogue import requires a matching isolated staging target or a loopback demo emulator", () => {
  const staging = {staging: true, expectedProject: "stroyka-staging"};
  assert.equal(seedTarget("stroyka-staging", staging), "staging");
  assert.equal(seedTarget("demo-stroyka-services", {emulator: "localhost:8080"}), "emulator");
  for (const [id, options] of [["builder-jobs-app", {...staging, expectedProject: "builder-jobs-app"}],
    ["stroyka-staging", {}], ["another-staging", staging],
    ["stroyka-staging", {...staging, emulator: "127.0.0.1:8080"}],
    ["demo-staging", {...staging, expectedProject: "demo-staging"}],
    ["demo-stroyka-services", {emulator: "remote.example:8080"}]]) {
    assert.throws(() => seedTarget(id, options), /isolated staging/);
  }
  const flags = {stagingProjectId: "stroyka-staging", sandboxBillingEnabled: false};
  assert.doesNotThrow(() => requireStagingSeedMarker("stroyka-staging", flags));
  for (const invalid of [undefined, {...flags, stagingProjectId: "another-staging"},
    {...flags, sandboxBillingEnabled: true}, {stagingProjectId: "stroyka-staging"}]) {
    assert.throws(() => requireStagingSeedMarker("stroyka-staging", invalid), /turn Sandbox billing off/);
  }
});

test("production catalogue import requires both explicit targeting and closed feature flags", () => {
  const target = {production: true, expectedProject: "builder-jobs-app"};
  assert.equal(seedTarget("builder-jobs-app", target), "production");
  assert.throws(() => seedTarget("builder-jobs-app", {...target, expectedProject: undefined}));
  assert.throws(() => seedTarget("stroyka-staging", target));
  assert.throws(() => seedTarget("builder-jobs-app", {...target, staging: true}));
  assert.throws(() => seedTarget("builder-jobs-app", {...target, emulator: "localhost:8080"}));
  const flags = {catalogueImportProjectId: "builder-jobs-app",
    catalogueEnabled: false, providerOnboardingEnabled: false,
    publicDirectoryEnabled: false, sandboxBillingEnabled: false};
  assert.doesNotThrow(() => requireProductionSeedMarker(flags));
  assert.throws(() => requireProductionSeedMarker({...flags, publicDirectoryEnabled: true}));
  assert.throws(() => requireProductionSeedMarker({...flags, catalogueImportProjectId: undefined}));
});

test("emulator: bounded search, admin catalogue, request privacy, approvals and seed updates", {
  skip: !process.env.FIRESTORE_EMULATOR_HOST,
}, async () => {
  const projectId = "demo-service-taxonomy-test";
  const app = initializeApp({projectId}, projectId);
  const db = getFirestore(app);
  const env = await initializeTestEnvironment({projectId, firestore: {rules: fs.readFileSync(
    path.join(__dirname, "../../firestore.rules"), "utf8")}});
  const error = (code, message) => Object.assign(new Error(message), {code});
  const api = createTaxonomyHandlers(() => db, error, Timestamp.fromDate, () => new Date("2026-12-10"));
  const call = (method, who, fields) => api[method]({auth: who ? {uid: who, token: {admin: true}} : null, data: fields});
  const worker = "worker";
  const provider = "provider";
  const admin = "admin";
  const id = get("self_assessment").id;
  const testSeed = ["accounting_tax", "self_employed_cis", "self_employed_accounting",
    "self_assessment", "tax_advice", "training_certification", "trade_qualifications",
    "ofqual_603_0809_6"].map(get);
  try {
    await env.clearFirestore();
    await Promise.all([
      db.doc("users/" + worker).set({role: "worker"}),
      db.doc("users/" + admin).set({role: "admin"}),
      db.doc("users/" + provider).set({role: "service_provider"}),
      db.doc("service_provider_accounts/" + provider).set({providerId: provider, publicationState: "draft"}),
    ]);
    let plan = await importSeed(db, testSeed, false);
    assert.ok(plan.every((step) => step.action === "insert"));
    assert.equal((await db.collection("service_taxonomy").limit(1).get()).empty, true);
    await importSeed(db, testSeed, true);
    assert.ok((await importSeed(db, testSeed, true)).every((step) => step.action === "unchanged"));
    await assert.rejects(call("browse", worker, {}), {code: "permission-denied"});
    await assert.rejects(call("browse", null, {}), {code: "unauthenticated"});
    await assert.rejects(call("snapshot", null, {}), {code: "unauthenticated"});
    const snapshot = await call("snapshot", admin, {});
    assert.ok(snapshot.items.length > 1 && snapshot.items.every(entry => entry.active));
    await assert.rejects(call("snapshot", worker, {}), {code: "permission-denied"});
    const first = await call("browse", admin, {limit: 1});
    assert.equal(first.items.length, 1);
    const next = await call("browse", admin, {limit: 1, cursor: first.nextCursor});
    assert.notEqual(first.items[0].id, next.items[0].id);
    assert.equal(next.nextCursor, null);
    await assert.rejects(call("browse", admin, {parentId: "self_employed_cis", cursor: first.nextCursor}),
      {code: "invalid-argument"});
    await assert.rejects(call("browse", admin, {limit: 100}), {code: "invalid-argument"});
    assert.equal((await call("browse", admin, {query: "sole trader", rootId: "accounting_tax"}))
      .items[0].id, "self_employed_accounting");
    assert.equal((await call("browse", admin, {query: "Księgowość"})).items[0].id, "accounting_tax");
    assert.equal((await call("browse", admin, {query: "60308096"})).items[0].id, "ofqual_603_0809_6");
    assert.equal((await call("browse", admin, {query: "603/0809/6"})).items[0].officialCode, "603/0809/6");
    await db.doc("feature_flags/stroyka_services").set({catalogueEnabled: true, catalogueProposalsEnabled: true});
    await assert.rejects(call("get", worker, {id, includeInactive: true}), {code: "permission-denied"});

    const proposal = {name: "Financial Forecasting", categoryId: "self_employed_cis",
      sourceUrl: "https://example.org/evidence", explanation: "Draft proposal"};
    await assert.rejects(call("propose", worker, proposal), {code: "permission-denied"});
    await assert.rejects(call("propose", provider, {...proposal, providerId: worker}),
      {code: "invalid-argument"});
    const received = await call("propose", provider, proposal);
    assert.equal(received.status, "pending");
    assert.equal((await call("propose", provider, {...proposal, name: "FINANCIAL forecasting!"})).id, received.id);
    const own = env.authenticatedContext(provider).firestore();
    const outsider = env.authenticatedContext(worker).firestore();
    const requestPath = "service_taxonomy_requests/" + received.id;
    await assertSucceeds(own.doc(requestPath).get());
    await assertSucceeds(own.collection("service_taxonomy_requests")
      .where("providerId", "==", provider).limit(5).get());
    await assertFails(own.collection("service_taxonomy_requests").get());
    await assertFails(outsider.doc(requestPath).get());
    await assertFails(own.doc(requestPath).update({status: "approved"}));
    await assertFails(own.doc("service_taxonomy/" + id).get());
    const newItem = {...get(id), id: "financial_forecasting", name: proposal.name, aliases: []};
    const approval = {requestId: received.id, status: "approved", entry: newItem};
    await assert.rejects(call("review", provider, approval), {code: "permission-denied"});
    await assert.rejects(call("review", admin, {...approval,
      entry: {...newItem, name: get(id).name}}), {code: "already-exists"});
    await call("review", admin, approval);
    assert.equal((await call("get", worker, {id: newItem.id})).item.name, proposal.name);
    assert.equal((await call("browse", worker, {query: "financial forecasting"})).items[0].id, newItem.id);
    await assert.rejects(call("review", admin, approval), {code: "failed-precondition"});

    const merge = await call("propose", provider, {...proposal, name: "Duplicate forecasting"});
    assert.equal((await call("review", admin, {requestId: merge.id, status: "merged", targetId: newItem.id}))
      .catalogEntryId, newItem.id);
    const rejected = await call("propose", provider, {...proposal, name: "Not a catalogue service"});
    await assert.rejects(call("review", admin, {requestId: rejected.id, status: "rejected"}),
      {code: "invalid-argument"});
    await call("review", admin, {requestId: rejected.id, status: "rejected", reason: "Not a service."});
    await call("propose", provider, {...proposal, name: "Fourth proposal"});
    await call("propose", provider, {...proposal, name: "Fifth proposal"});
    await assert.rejects(call("propose", provider, {...proposal, name: "Sixth proposal"}),
      {code: "resource-exhausted"});

    const extra = {...get("accounting_tax"), id: "equipment", rootId: "equipment", name: "Equipment",
      labels: {en: "Equipment", ru: "Оборудование", uk: "Обладнання", pl: "Sprzęt"}};
    await assert.rejects(call("put", provider, {entry: extra, createOnly: true}),
      {code: "permission-denied"});
    await call("put", admin, {entry: extra, createOnly: true});
    assert.ok((await call("browse", worker, {})).items.some((item) => item.id === extra.id));
    await assert.rejects(call("put", admin, {entry: {...get("self_employed_cis"), active: false},
      createOnly: false}), {code: "invalid-argument"});
    await call("put", admin, {entry: {...get(id), active: false, replacementId: newItem.id},
      createOnly: false});
    assert.equal((await call("get", worker, {id})).item, null);
    assert.equal((await call("get", admin, {id, includeInactive: true})).item.replacementId, newItem.id);
    assert.ok((await importSeed(db, testSeed, true)).some((step) =>
      step.id === id && step.action === "preserve_admin"));
    await assert.rejects(db.runTransaction((tx) => saveEntry(db, tx,
      {...newItem, active: false})), /active children or replacements/);
  } finally {
    await env.clearFirestore();
    await env.cleanup();
    await deleteApp(app);
  }
});
