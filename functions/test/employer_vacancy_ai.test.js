"use strict";

const assert = require("node:assert/strict");
const test = require("node:test");
const {initializeApp, deleteApp} = require("firebase-admin/app");
const {getFirestore, Timestamp} = require("firebase-admin/firestore");
const {initializeTestEnvironment, assertFails} = require("@firebase/rules-unit-testing");
const {readFileSync} = require("node:fs");
const path = require("node:path");
const {validatedAudio, resolveStart, validateOutput, extractWithOpenAI, createHandlers} =
  require("../employer_vacancy_ai");
const {ukDateIso} = require("../ask_stroyka_intent");

const today = "2026-12-10";
const entry = (field, value, operation = "set", unit = null, currency = null) =>
  ({field, operation, value, unit, currency});
const response = (changes, issues = []) => ({
  status: "completed",
  output: [{type: "message", content: [{type: "output_text",
    text: JSON.stringify({changes, issues})}]}],
});

const fixtures = [
  "We need six dryliners in Manchester for three months starting Monday. £24 an hour, CIS. 7am to 5pm Monday to Friday. CSCS and own tools. Metal framing and partitions.",
  "Нужны шесть монтажников гипсокартона в Манчестере на три месяца с понедельника, 24 фунта в час, CIS. С 7 утра до 5 вечера, с понедельника по пятницу. CSCS и свои инструменты. Металлический каркас и перегородки.",
  "Потрібні шість монтажників гіпсокартону в Манчестері на три місяці з понеділка, 24 фунти за годину, CIS. З 7 ранку до 5 вечора з понеділка до п’ятниці. CSCS і власні інструменти. Металевий каркас і перегородки.",
  "Potrzebujemy sześciu monterów płyt kartonowo-gipsowych w Manchesterze na trzy miesiące od poniedziałku. 24 funty za godzinę, CIS. Od 7 do 17 od poniedziałku do piątku. CSCS i własne narzędzia. Stelaże metalowe i przegrody.",
  "Нужны six dryliners in Manchester na trzy miesiące від понеділка, £24 per hour, CIS, 07:00–17:00 Monday to Friday; CSCS, own tools, metal framing and partitions.",
];

for (const [index, transcript] of fixtures.entries()) {
  test("multilingual fixture crosses strict extraction contract: " + index, async () => {
    const changes = [entry("trade", "Dryliner"), entry("positions", "6"),
      entry("city", "Manchester"), entry("duration", "3 months"), entry("startDate", "Monday"),
      entry("pay", "24", "set", "hourly", "GBP"),
      entry("schedule", "07:00–17:00, Monday–Friday"),
      entry("additionalInformation", "CIS"), entry("requirements", "CSCS card and own tools."),
      entry("responsibilities", "Install metal framing and partitions.")];
    const result = await extractWithOpenAI({apiKey: "test-only",
      today, transcript, payContext: null, fetcher: async (url, request) => {
        assert.equal(url, "https://api.openai.com/v1/responses");
        const body = JSON.parse(request.body);
        assert.equal(body.model, "gpt-4o-mini");
        assert.equal(body.store, false);
        assert.equal(body.text.format.strict, true);
        assert.equal(JSON.parse(body.input).transcript, transcript);
        return {ok: true, json: async () => response(changes)};
      }});
    const byField = Object.fromEntries(result.changes.map((change) => [change.field, change]));
    assert.equal(byField.startDate.value, "2026-12-14");
    assert.equal(byField.pay.unit, "hourly");
    assert.equal(byField.pay.value, "24");
    assert.equal(byField.schedule.value, changes[6].value);
    assert.equal(byField.street, undefined);
    assert.equal(byField.weeklyHours, undefined);
  });
}

test("London dates are deterministic and ambiguous dates are not inferred", () => {
  const london = ukDateIso(new Date("2026-10-24T23:20:00Z"));
  assert.equal(london, "2026-10-25");
  assert.equal(resolveStart("tomorrow", london), "2026-10-26");
  assert.equal(resolveStart("next Monday", "2026-12-14"), "2026-12-21");
  assert.equal(resolveStart("in 2 weeks", today), "2026-12-24");
  assert.equal(resolveStart("14 December", "2026-12-15"), "2027-12-14");
  assert.equal(resolveStart("2026-02-30", today), null);
  assert.equal(resolveStart("4/5", today), null);
});

test("preserves pay units, currency, corrections, omissions and explicit clears", () => {
  const result = (changes, payContext = null) => validateOutput({changes, issues: []},
    {today, payContext});
  assert.deepEqual(result([entry("trade", "Dryliner"), entry("city", "Manchester")])
    .changes.map((item) => item.field), ["trade", "city"]);
  assert.deepEqual(result([entry("pay", "25", "set", "context", "GBP"),
    entry("requirements", "IPAF", "append")], "hourly").changes[0],
  {field: "pay", operation: "set", value: "25", unit: "hourly"});
  for (const [currency, value, unit] of [["GBP", "200", "day"],
    ["GBP", "1000", "week"], ["EUR", "22.50", "hourly"], [null, "24", "unknown"]]) {
    const unsupported = result([entry("pay", value, "set", unit, currency)], "hourly");
    assert.deepEqual(unsupported.issues, ["pay"]);
    assert.equal(unsupported.changes[0].field, "payNote");
    assert.match(unsupported.changes[0].value, new RegExp(value));
  }
  assert.deepEqual(result([entry("schedule", null, "clear")]).changes,
    [{field: "schedule", operation: "clear"}]);
  assert.deepEqual(result([entry("schedule", "26:50–33:00")]).issues, ["schedule"]);
  assert.throws(() => result([entry("companyId", "someone")]), /schema/);
  assert.throws(() => result([entry("trade", "Dryliner", "append")]), /schema/);
  assert.throws(() => result([entry("city", "Manchester"), entry("city", "London")]), /schema/);
});

function box(type, ...parts) {
  const data = Buffer.concat(parts);
  const header = Buffer.alloc(8);
  header.writeUInt32BE(8 + data.length);
  header.write(type, 4);
  return Buffer.concat([header, data]);
}

function audioData(duration = 2000, handler = "soun") {
  const mvhd = Buffer.alloc(20);
  mvhd.writeUInt32BE(1000, 12);
  mvhd.writeUInt32BE(duration, 16);
  const hdlr = Buffer.alloc(12);
  hdlr.write(handler, 8);
  const bytes = Buffer.concat([box("ftyp", Buffer.from("M4A ")),
    box("moov", box("mvhd", mvhd), box("trak", box("mdia", box("hdlr", hdlr)))),
    box("mdat", Buffer.alloc(100))]);
  return {durationMs: 2000, mimeType: "audio/mp4", audioBase64: bytes.toString("base64")};
}

test("audio validation rejects oversized, video, short and unfinalized recordings", () => {
  assert.equal(validatedAudio(audioData()).durationMs, 2000);
  assert.equal(validatedAudio(audioData(180000)).durationMs, 180000);
  assert.equal(validatedAudio(audioData(180001)), null);
  assert.equal(validatedAudio(audioData(999)), null);
  assert.equal(validatedAudio(audioData(2500, "vide")), null);
  assert.equal(validatedAudio({...audioData(), audioBase64: "A".repeat(3000000)}), null);
  assert.equal(validatedAudio({...audioData(), audioBase64: "==="}), null);
});

test("structured patches parse when one provider message has multiple output parts", async () => {
  const payload = response([entry("city", "Manchester")]);
  const [part] = payload.output[0].content;
  payload.output[0].content = [part.text.slice(0, 8), part.text.slice(8)]
    .map((text) => ({type: "output_text", text}));
  assert.deepEqual(await extractWithOpenAI({apiKey: "test-only", transcript: "Fixture",
    today, payContext: null, fetcher: async () => ({ok: true, json: async () => payload})}),
  {changes: [{field: "city", operation: "set", value: "Manchester"}], issues: []});
});

test("provider errors retain a bounded category without exposing output", async () => {
  await assert.rejects(() => extractWithOpenAI({apiKey: "test-only", transcript: "Fixture",
    today, payContext: null, fetcher: async () => ({ok: false, status: 503})}),
  /provider status 503/);
  const message = (content) => ({status: "completed", output: [{type: "message", content}]});
  for (const [payload, category] of [
    [{status: "incomplete", incomplete_details: {reason: "max_output_tokens"}}, "provider_output_limit"],
    [message([{type: "refusal", refusal: "private text"}]), "provider_refusal"],
    [message([{type: "output_text", text: "{private text"}]), "invalid_structured_json"],
    [response([entry("unknownField", "private text")]), "invalid_structured_output"],
  ]) {
    await assert.rejects(() => extractWithOpenAI({apiKey: "test-only", transcript: "Fixture",
      today, payContext: null, fetcher: async () => ({ok: true, json: async () => payload})}),
    (error) => error.category === category && !error.message.includes("private text"));
  }
});

test("emulator: account authorization, server quotas, duplicate IDs and transient retry", {
  skip: !process.env.FIRESTORE_EMULATOR_HOST,
}, async () => {
  const projectId = "demo-employer-vacancy-ai";
  const app = initializeApp({projectId}, projectId);
  const env = await initializeTestEnvironment({projectId, firestore: {rules:
    readFileSync(path.join(__dirname, "../../firestore.rules"), "utf8")}});
  const db = getFirestore(app);
  const id = (i) => i.toString(16).padStart(32, "0");
  const draftId = id(1);
  const audioId = id(2);
  const call = (uid, data) => ({auth: uid ? {uid} : undefined, data});
  const error = (code, reason) => Object.assign(new Error(reason), {code, details: {reason}});
  let transcripts = 0;
  let extractions = 0;
  const handlers = createHandlers({getDb: () => db, secret: () => "test-only",
    active: (profile) => profile.active !== false, error,
    timestampFromMillis: Timestamp.fromMillis, clock: () => new Date(today),
    log: (metadata) => assert.equal(JSON.stringify(metadata).includes("Manchester"), false),
    transcribe: async () => { transcripts++; return fixtures[0]; },
    extract: async () => {
      if (++extractions === 1) throw Error("Assistant provider status 503");
      return {issues: [], changes: [{field: "city", operation: "set", value: "Manchester"}]};
    }});
  const record = handlers("transcribe");
  const extract = handlers("extract");
  const data = {draftId, audioId, ...audioData()};
  try {
    await env.clearFirestore();
    await db.doc("users/employer").set({role: "employer", profileComplete: true});
    await db.doc("users/worker").set({role: "worker", profileComplete: true});
    await db.doc("users/draft").set({role: "employer", profileComplete: false});
    await db.doc("feature_flags/employer_vacancy_ai").set({callsPerCompanyDay: 3});
    await assert.rejects(record(call(null, data)), {code: "unauthenticated"});
    await assert.rejects(record(call("worker", data)), {code: "permission-denied"});
    await assert.rejects(record(call("draft", data)), {code: "permission-denied"});
    await assert.rejects(record(call("employer", {...data, companyId: "worker"})),
      {code: "invalid-argument"});
    await assert.rejects(record(call("employer", {...data, durationMs: 181000})),
      {code: "invalid-argument"});
    const recording = await record(call("employer", data));
    await assert.rejects(record(call("employer", data)), {code: "already-exists"});
    const payload = {draftId, audioId, requestId: id(3),
      transcript: recording.text, proof: recording.proof, payContext: null};
    await assert.rejects(extract(call("employer", {...payload, transcript: "changed"})),
      {code: "failed-precondition"});
    await assert.rejects(extract(call("employer", payload)), {code: "unavailable"});
    assert.deepEqual(await extract(call("employer", {...payload, requestId: id(4)})),
      {issues: [], changes: [{field: "city", operation: "set", value: "Manchester"}]});
    await assert.rejects(extract(call("employer", {...payload, requestId: id(5)})),
      {code: "failed-precondition"});
    await assert.rejects(record(call("employer", {...data, draftId: id(6)})),
      {code: "resource-exhausted"});
    assert.equal(transcripts, 1);
    assert.equal(extractions, 2);
    assert.equal((await db.collection("jobs").get()).size, 0);
    const markers = await db.collectionGroup("requests").get();
    for (const marker of markers.docs) {
      assert.ok(Object.keys(marker.data()).every((key) =>
        ["state", "expiresAt", "retryUntil"].includes(key)));
    }
    const client = env.authenticatedContext("employer").firestore();
    await assertFails(client.collection("employer_vacancy_ai_usage").get());
    await assertFails(client.doc("employer_vacancy_ai_usage/forged").set({count: 0}));
  } finally {
    await env.cleanup();
    await deleteApp(app);
  }
});
