"use strict";

const {includesChatParticipant} = require("./chat_media_access");

const scalarFields = ["workerId", "employerId", "senderId", "receiverId", "targetProfileId"];
const membershipFields = ["participants", "participantIds", "members", "userIds"];
const fields = [...scalarFields, ...membershipFields];
const validId = (value) => typeof value === "string" && value.length > 0 &&
  value.length <= 128 && value.trim() === value && !value.includes("/");

function planMembership(chat) {
  const queryable = new Set();
  const mapIds = new Set();
  for (const field of scalarFields) {
    const value = chat[field];
    if (value == null || value === "") continue;
    if (!validId(value)) return {state: "ambiguous"};
    queryable.add(value);
  }
  for (const field of membershipFields) {
    const value = chat[field];
    if (value == null) continue;
    if (Array.isArray(value) && value.every(validId)) {
      for (const id of value) queryable.add(id);
    } else if (Object.getPrototypeOf(value) === Object.prototype &&
        Object.entries(value).every(([id, member]) => validId(id) && member === true)) {
      for (const id of Object.keys(value)) mapIds.add(id);
    } else {
      return {state: "ambiguous"};
    }
  }
  if (!queryable.size && !mapIds.size) return {state: "empty"};
  if ([...mapIds].every((id) => queryable.has(id))) return {state: "queryable"};
  // Never replace an existing map: older clients may depend on its shape.
  if (chat.participantIds != null && !Array.isArray(chat.participantIds)) {
    return {state: "mapNeedsReview"};
  }
  const participantIds = [...new Set([...(chat.participantIds || []), ...mapIds])].sort();
  if (participantIds.some((id) => !includesChatParticipant(chat, id))) {
    return {state: "ambiguous"};
  }
  return {state: "wouldNormalize", participantIds};
}

async function auditMembership(db, {apply = false, expected} = {}) {
  const summary = {scanned: 0, queryable: 0, wouldNormalize: 0, mapNeedsReview: 0,
    empty: 0, ambiguous: 0, updated: 0, skippedConcurrent: 0};
  let last;
  for (;;) {
    let query = db.collection("chats").select(...fields).orderBy("__name__").limit(200);
    if (last) query = query.startAfter(last);
    const page = await query.get();
    for (const doc of page.docs) {
      const before = doc.data();
      const plan = planMembership(before);
      summary.scanned++;
      summary[plan.state]++;
      if (!apply || plan.state !== "wouldNormalize") continue;
      if (summary.updated >= expected) throw Error("Dry-run bound exceeded; stop and review.");
      try {
        await doc.ref.update({participantIds: plan.participantIds}, {lastUpdateTime: doc.updateTime});
        summary.updated++;
      } catch (error) {
        if (![5, 9].includes(error.code)) throw error;
        summary.skippedConcurrent++;
      }
    }
    if (page.size < 200) break;
    last = page.docs.at(-1);
  }
  return summary;
}

async function main() {
  const [project, mode, bound, ...extra] = process.argv.slice(2);
  const production = project === "builder-jobs-app" && !process.env.FIRESTORE_EMULATOR_HOST;
  const emulator = project === "demo-stroyka-services" &&
    /^(localhost|127\.0\.0\.1):[0-9]+$/.test(process.env.FIRESTORE_EMULATOR_HOST || "");
  const apply = mode === "--apply";
  const expected = Number(bound);
  if ((!production && !emulator) || extra.length ||
      (!apply && (mode !== "--dry-run" || bound !== undefined)) ||
      (apply && (process.env.STROYKA_CHAT_MIGRATION_APPROVAL !== project ||
        !Number.isSafeInteger(expected) || expected < 1))) {
    throw Error("Use the named project and --dry-run; apply requires project approval and a reviewed change count.");
  }
  const {initializeApp, deleteApp} = require("firebase-admin/app");
  const {getFirestore} = require("firebase-admin/firestore");
  const app = initializeApp({projectId: project});
  try {
    const db = getFirestore(app);
    const dry = await auditMembership(db);
    if (apply && dry.wouldNormalize !== expected) throw Error("Dry-run count changed; review again.");
    const result = apply ? await auditMembership(db, {apply, expected}) : dry;
    console.log(JSON.stringify({project, mode, ...result}));
  } finally {
    await deleteApp(app);
  }
}

if (require.main === module) main().catch((error) => {
  console.error("Chat membership audit stopped", error.code || error.name);
  process.exitCode = 1;
});

module.exports = {fields, planMembership, auditMembership};
