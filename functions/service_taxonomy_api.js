"use strict";

const {COLLECTION, ID, TYPES, hash, normalize, plain, httpsSource, validateEntry,
  plainEntry, saveEntry} = require("./service_taxonomy");
const {PRIVATE, eligibleProvider} = require("./service_provider_profiles");

const REQUESTS = "service_taxonomy_requests";
const QUOTAS = "service_taxonomy_request_limits";
const FLAGS = "feature_flags/stroyka_services";
const LEAF = new Set([...TYPES].filter((type) => type !== "category" && type !== "subcategory"));

function validId(value) {
  return typeof value === "string" && ID.test(value);
}

function only(input, allowed) {
  return input && typeof input === "object" && !Array.isArray(input) &&
    Object.keys(input).every((key) => allowed.includes(key));
}

function createTaxonomyHandlers(getDb, error, timestamp, clock = () => new Date()) {
  function uid(request) {
    if (!request.auth?.uid) throw error("unauthenticated", "Sign in required.");
    return request.auth.uid;
  }

  async function isAdmin(db, user) {
    return (await db.collection("users").doc(user).get()).get("role") === "admin";
  }

  async function requireRead(db, user, includeInactive) {
    const flags = await db.doc(FLAGS).get();
    if ((flags.get("catalogueEnabled") !== true || includeInactive) && !await isAdmin(db, user)) {
      throw error("permission-denied", "Catalogue access is not enabled for this account.");
    }
  }

  async function browse(request) {
    const user = uid(request);
    const data = request.data;
    if (!only(data, ["parentId", "rootId", "query", "includeInactive", "limit", "cursor"]) ||
        (data.parentId != null && !validId(data.parentId)) ||
        (data.rootId != null && !validId(data.rootId)) ||
        (data.includeInactive != null && typeof data.includeInactive !== "boolean") ||
        (data.query != null && (typeof data.query !== "string" || data.query.length > 100))) {
      throw error("invalid-argument", "Invalid catalogue filters.");
    }
    const limit = data.limit ?? 20;
    const phrase = data.query == null ? null : normalize(data.query);
    if (!Number.isInteger(limit) || limit < 1 || limit > 30 ||
        (phrase !== null && (phrase.length < 2 || phrase.length > 64 || data.parentId != null)) ||
        (phrase === null && data.rootId != null)) {
      throw error("invalid-argument", "Invalid catalogue page or search.");
    }
    const db = getDb();
    await requireRead(db, user, data.includeInactive === true);
    const visibility = data.includeInactive === true ? "i" : "a";
    const scope = phrase === null ? (data.parentId ? "p:" + data.parentId : "roots") :
      (data.rootId ? "r:" + data.rootId : "s") + "|" + phrase;
    const key = visibility + "|" + scope;
    const signature = hash(key).slice(0, 24);
    let query = db.collection(COLLECTION).where("lookup", "array-contains", key)
      .orderBy("rank").limit(limit + 1);
    if (data.cursor != null) {
      const parts = typeof data.cursor === "string" && data.cursor.length < 100 &&
        /^([a-f0-9]{24})\.(\d{6}:[a-z][a-z0-9_]{1,63})$/.exec(data.cursor);
      if (!parts || parts[1] !== signature) throw error("invalid-argument", "Invalid page cursor.");
      query = query.startAfter(parts[2]);
    }
    const docs = (await query.get()).docs;
    const page = docs.slice(0, limit);
    return {items: page.map((doc) => plainEntry(doc.data())),
      nextCursor: docs.length > limit ? signature + "." + page.at(-1).get("rank") : null};
  }

  async function get(request) {
    const user = uid(request);
    const data = request.data;
    if (!only(data, ["id", "includeInactive"]) || !validId(data.id) ||
        (data.includeInactive != null && typeof data.includeInactive !== "boolean")) {
      throw error("invalid-argument", "Invalid catalogue ID.");
    }
    const db = getDb();
    await requireRead(db, user, data.includeInactive === true);
    const doc = (await db.collection(COLLECTION).doc(data.id).get()).data();
    return {item: doc && (doc.active || data.includeInactive === true) ? plainEntry(doc) : null};
  }

  async function propose(request) {
    const user = uid(request);
    const input = request.data;
    if (!only(input, ["name", "categoryId", "explanation", "sourceUrl", "qualificationCode"])) {
      throw error("invalid-argument", "Invalid proposal.");
    }
    const name = typeof input.name === "string" ? input.name.trim() : "";
    const explanation = input.explanation == null ? "" :
      typeof input.explanation === "string" ? input.explanation.trim() : null;
    if (!plain(name, 120) || normalize(name).length < 2 || !validId(input.categoryId) ||
        (explanation !== "" && !plain(explanation, 1000)) ||
        (input.sourceUrl != null && !httpsSource(input.sourceUrl)) ||
        (input.qualificationCode != null && (!plain(input.qualificationCode, 35) ||
          !/^[A-Za-z0-9][A-Za-z0-9 ./_-]*$/.test(input.qualificationCode)))) {
      throw error("invalid-argument", "Invalid proposal.");
    }
    const db = getDb();
    const now = clock();
    const today = now.toISOString().slice(0, 10);
    const id = hash(JSON.stringify([user, input.categoryId, normalize(name)]));
    const proposal = db.collection(REQUESTS).doc(id);
    const quota = db.collection(QUOTAS).doc(hash(user));
    return db.runTransaction(async (tx) => {
      const [person, profile, flags, category, existing, usage] = await tx.getAll(
        db.collection("users").doc(user), db.collection(PRIVATE).doc(user), db.doc(FLAGS),
        db.collection(COLLECTION).doc(input.categoryId), proposal, quota);
      if (!eligibleProvider(person.data()) || profile.get("providerId") !== user ||
          profile.get("publicationState") === "suspended" || flags.get("catalogueEnabled") !== true ||
          flags.get("catalogueProposalsEnabled") !== true) {
        throw error("permission-denied", "An eligible Services provider is required.");
      }
      if (!category.get("active") || !["category", "subcategory"].includes(category.get("type"))) {
        throw error("invalid-argument", "Choose an active category.");
      }
      if (existing.exists) return {id, status: existing.get("status"), catalogEntryId: existing.get("catalogEntryId") ?? null};
      const count = usage.get("day") === today ? usage.get("count") || 0 : 0;
      if (count >= 5) throw error("resource-exhausted", "Daily proposal limit reached.");
      tx.create(proposal, {providerId: user, name, categoryId: input.categoryId,
        rootId: category.get("rootId"), ...(explanation ? {explanation} : {}),
        ...(input.sourceUrl ? {sourceUrl: input.sourceUrl} : {}),
        ...(input.qualificationCode ? {qualificationCode: input.qualificationCode} : {}),
        status: "pending", createdAt: timestamp(now)});
      tx.set(quota, {day: today, count: count + 1});
      return {id, status: "pending", catalogEntryId: null};
    });
  }

  async function review(request) {
    const user = uid(request);
    const data = request.data;
    if (!only(data, ["requestId", "status", "entry", "targetId"]) ||
        typeof data.requestId !== "string" || !/^[a-f0-9]{64}$/.test(data.requestId) ||
        !["approved", "merged", "rejected"].includes(data.status) ||
        (data.status === "merged" ? !validId(data.targetId) : data.targetId !== undefined) ||
        (data.status === "approved" ? !data.entry : data.entry !== undefined)) {
      throw error("invalid-argument", "Invalid proposal decision.");
    }
    const db = getDb();
    return db.runTransaction(async (tx) => {
      const proposal = db.collection(REQUESTS).doc(data.requestId);
      const [moderator, pending] = await tx.getAll(db.collection("users").doc(user), proposal);
      if (moderator.get("role") !== "admin") throw error("permission-denied", "Administrator access required.");
      if (!pending.exists) throw error("not-found", "Proposal not found.");
      if (pending.get("status") !== "pending") throw error("failed-precondition", "Proposal already reviewed.");
      let entryId = null;
      const rootId = pending.get("rootId");
      if (data.status === "merged") {
        const target = (await tx.get(db.collection(COLLECTION).doc(data.targetId))).data();
        if (!target?.active || target.rootId !== rootId || !LEAF.has(target.type)) {
          throw error("invalid-argument", "Choose an active entry in the same root category.");
        }
        entryId = target.id;
      } else if (data.status === "approved") {
        const entry = data.entry;
        if (!entry.active || entry.rootId !== rootId || !LEAF.has(entry.type) ||
            (rootId === "legal_support" && !entry.policy)) {
          throw error("invalid-argument", "Invalid entry for this proposal.");
        }
        try {
          await saveEntry(db, tx, entry, {expectMissing: true});
        } catch (cause) {
          if (/duplicate|already exists/i.test(cause.message)) {
            throw error("already-exists", "Merge with the existing entry instead.");
          }
          if (/invalid|too large/i.test(cause.message)) throw error("invalid-argument", "Invalid catalogue entry.");
          throw cause;
        }
        entryId = entry.id;
      }
      tx.update(proposal, {status: data.status, catalogEntryId: entryId,
        reviewedAt: timestamp(clock()), reviewedBy: user});
      return {id: pending.id, status: data.status, catalogEntryId: entryId};
    });
  }

  async function put(request) {
    const user = uid(request);
    const data = request.data;
    if (!only(data, ["entry", "createOnly"]) || typeof data.createOnly !== "boolean") {
      throw error("invalid-argument", "Invalid catalogue change.");
    }
    const db = getDb();
    return db.runTransaction(async (tx) => {
      const admin = await tx.get(db.collection("users").doc(user));
      if (admin.get("role") !== "admin") throw error("permission-denied", "Administrator access required.");
      try {
        const entry = validateEntry(data.entry);
        if (entry.rootId === "legal_support" && LEAF.has(entry.type) && !entry.policy) {
          throw Error("Invalid legal activity policy");
        }
        await saveEntry(db, tx, entry, {expectMissing: data.createOnly});
        return {item: entry};
      } catch (cause) {
        if (/duplicate|already exists/i.test(cause.message)) throw error("already-exists", "An entry already exists.");
        if (/invalid|too large/i.test(cause.message)) throw error("invalid-argument", "Invalid catalogue change.");
        throw cause;
      }
    });
  }
  return {browse, get, propose, review, put};
}

module.exports = {createTaxonomyHandlers};
