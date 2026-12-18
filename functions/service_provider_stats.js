"use strict";

const {serviceFeature} = require("./service_tester_access");

const {hash} = require("./service_taxonomy");
const {listing, validProvider} = require("./service_directory");
const {eligibleProvider, publicProviderProjection, PRIVATE} = require("./service_provider_profiles");
const {FieldPath} = require("firebase-admin/firestore");
const TYPES = ["view", "telephone", "email", "website"];
const METRICS = [...TYPES, "enquiries", "conversations", "clients"];
const DAY = 86400000;
const dayOf = (ms) => new Date(ms).toISOString().slice(0, 10);
const access = (rights, now) => !!listing(rights, now) &&
  ["professional", "featured"].includes(rights.plan) && rights.statistics !== false;
const counts = (data) => Object.fromEntries(METRICS.map((key) =>
  [key, Number.isSafeInteger(data?.[key]) && data[key] > 0 ? data[key] : 0]));

function createProviderStats({db: getDb, directory, error, now = Date.now, timestamp, increment}) {
  async function record(db, viewer, provider, type) {
    if (!validProvider(provider) || !TYPES.includes(type)) {
      throw error("invalid-argument", "Invalid interaction.");
    }
    if (viewer === provider) return;
    const time = now();
    const day = dayOf(time);
    const owner = db.doc("users/" + provider);
    const profile = db.doc(PRIVATE + "/" + provider);
    const rights = db.doc("service_provider_entitlements/" + provider);
    const totals = db.doc("service_provider_statistics/" + provider);
    const daily = totals.collection("days").doc(day);
    const key = hash(day + "|" + viewer);
    const quota = db.doc("service_provider_stat_limits/" + key);
    const seen = db.doc("service_provider_stat_dedup/" + hash([key, provider, type].join("|")));
    const visit = db.doc("service_provider_stat_dedup/" + hash([key, provider, "view"].join("|")));
    const expiresAt = timestamp(time + 2 * DAY);
    await db.runTransaction(async (tx) => {
      const [grant, person, account, prior, usage, myLink, theirLink, flags] = await tx.getAll(
        rights, owner, profile, seen, quota, db.doc("account_link_members/" + viewer),
        db.doc("account_link_members/" + provider), db.doc("feature_flags/stroyka_services"));
      if (myLink.get("groupId") && myLink.get("groupId") === theirLink.get("groupId")) return;
      if (prior.exists || (usage.get("count") || 0) >= 45 || !access(grant.data(), time)) return;
      if (grant.get("source") === "gocardless_sandbox" && flags.get("sandboxBillingEnabled") !== true) return;
      if (type !== "view" && !(await tx.get(visit)).exists) return;
      const projection = publicProviderProjection(provider, person.data(), account.data());
      const contactKey = type === "email" ? "businessEmail" : type;
      if (!projection?.serviceIds.length || (type !== "view" && !projection.contacts?.[contactKey])) return;
      tx.create(seen, {expiresAt});
      tx.set(quota, {count: increment(1), expiresAt}, {merge: true});
      tx.set(totals, {[type]: increment(1)}, {merge: true});
      tx.set(daily, {[type]: increment(1)}, {merge: true});
    });
  }
  async function interaction(request) {
    const {uid, db} = await directory.viewer(request);
    const {providerId, action} = request.data || {};
    if (!["telephone", "email", "website"].includes(action)) {
      throw error("invalid-argument", "Invalid interaction.");
    }
    await record(db, uid, providerId, action);
    return {accepted: true};
  }
  async function dashboard(request) {
    const uid = request.auth?.uid;
    if (!uid) throw error("unauthenticated", "Sign in required.");
    const db = getDb();
    const period = request.data?.period ?? "7";
    if (!["7", "30", "all"].includes(period)) throw error("invalid-argument", "Invalid period.");
    const [owner, account, entitlement, flag] = await db.getAll(db.doc("users/" + uid),
      db.doc(PRIVATE + "/" + uid), db.doc("service_provider_entitlements/" + uid),
      db.doc("feature_flags/stroyka_services"));
    if (!eligibleProvider(owner.data()) || account.get("providerId") !== uid ||
        account.get("publicationState") === "suspended") throw error("permission-denied", "Provider required.");
    const time = now();
    if (!serviceFeature(flag, "publicDirectory") || !serviceFeature(flag, "catalogue") ||
        (entitlement.get("source") === "gocardless_sandbox" && flag.get("sandboxBillingEnabled") !== true) ||
        !access(entitlement.data(), time)) return {enabled: false};
    const stats = db.doc("service_provider_statistics/" + uid);
    if (period === "all") return {enabled: true, counts: counts((await stats.get()).data())};
    const result = counts();
    const snapshots = await stats.collection("days").where(FieldPath.documentId(), ">=",
      dayOf(time - (Number(period) - 1) * DAY)).where(FieldPath.documentId(), "<=", dayOf(time)).get();
    for (const row of snapshots.docs) {
      const daily = counts(row.data());
      for (const key of METRICS) result[key] += daily[key];
    }
    return {enabled: true, counts: result};
  }
  return {record, interaction, dashboard};
}

module.exports = {createProviderStats};
