"use strict";

const {serviceFeature} = require("./service_tester_access");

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

function createTaxonomyHandlers(getDb, error, timestamp, clock = () => new Date(), notify) {
  function uid(request) {
    if (!request.auth?.uid) throw error("unauthenticated", "Sign in required.");
    return request.auth.uid;
  }

  async function isAdmin(db, user) {
    return administrator((await db.collection("users").doc(user).get()).data());
  }
  const administrator = (person) => person?.role === "admin" && person.active !== false &&
    !["deleted", "accountDeleted", "anonymised", "profileHold", "accountOnHold", "profileSuspended",
      "suspended", "isSuspended", "isBlocked", "onHold", "moderationHold", "profileHeld", "held"].some((key) => person[key] === true) &&
    !["suspended", "on_hold"].includes(String(person.status || "").trim().toLowerCase());
  const audit = (db, tx, user, action, fields) => tx.create(db.collection("service_admin_audit").doc(),
    {actorUid: user, action, ...fields, createdAt: timestamp(clock())});

  async function requireRead(db, user, includeInactive) {
    const flags = await db.doc(FLAGS).get();
    if ((!serviceFeature(flags, "catalogue") || includeInactive) && !await isAdmin(db, user)) {
      throw error("permission-denied", "Catalogue access is not enabled for this account.");
    }
  }

  let snapshotCache, pending;
  async function snapshot(request) {
    const user = uid(request);
    const db = getDb();
    await requireRead(db, user, false);
    if(snapshotCache?.db===db && snapshotCache.until>Date.now()) return snapshotCache.value;
    if(!pending) pending=db.collection(COLLECTION).where("active","==",true).limit(601).get()
      .then(rows=>{
        if(rows.size>600) throw error("resource-exhausted","Use paginated browse.");
        const docs=rows.docs.sort((a,b)=>a.get("rank")<b.get("rank")?-1:a.get("rank")>b.get("rank")?1:0);
        const value={items:docs.map(d=>plainEntry(d.data()))};
        snapshotCache={db,until:Date.now()+60000,value};
        return value;
      }).finally(()=>{pending=null;});
    return pending;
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
          profile.get("publicationState") === "suspended" || !serviceFeature(flags, "catalogue") ||
          !serviceFeature(flags, "catalogueProposals")) {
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
    if (!only(data, ["requestId", "status", "entry", "targetId", "reason"]) ||
        typeof data.requestId !== "string" || !/^[a-f0-9]{64}$/.test(data.requestId) ||
        !["approved", "merged", "rejected", "clarification"].includes(data.status) ||
        (["rejected", "clarification"].includes(data.status) && !plain(data.reason, 300)) ||
        (data.status === "merged" ? !validId(data.targetId) : data.targetId !== undefined) ||
        (data.status === "approved" ? !data.entry : data.entry !== undefined)) {
      throw error("invalid-argument", "Invalid proposal decision.");
    }
    const db = getDb();
    return db.runTransaction(async (tx) => {
      const proposal = db.collection(REQUESTS).doc(data.requestId);
      const [moderator, pending] = await tx.getAll(db.collection("users").doc(user), proposal);
      if (!administrator(moderator.data())) throw error("permission-denied", "Administrator access required.");
      if (!pending.exists) throw error("not-found", "Proposal not found.");
      if (!["pending", "clarification"].includes(pending.get("status"))) {
        throw error("failed-precondition", "Proposal already reviewed.");
      }
      const owner = pending.get("providerId");
      const person = await tx.get(db.doc("users/" + owner));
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
      const reason = plain(data.reason, 300) ? data.reason : null;
      tx.update(proposal, {status: data.status, catalogEntryId: entryId, moderatorNote: reason,
        reviewedAt: timestamp(clock()), reviewedBy: user});
      audit(db, tx, user, "taxonomyProposal:" + data.status, {recordId: pending.id, entryId, reason});
      if (notify && person.exists) await notify(tx, owner, pending.id, data.status, person.data());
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
      if (!administrator(admin.data())) throw error("permission-denied", "Administrator access required.");
      try {
        const entry = validateEntry(data.entry);
        if (entry.rootId === "legal_support" && LEAF.has(entry.type) && !entry.policy) {
          throw Error("Invalid legal activity policy");
        }
        if (!data.createOnly && !(await tx.get(db.collection(COLLECTION).doc(entry.id))).exists) {
          throw error("not-found", "Catalogue entry unavailable.");
        }
        await saveEntry(db, tx, entry, {expectMissing: data.createOnly, adminEdit: true});
        audit(db, tx, user, data.createOnly ? "catalogueCreate" : "catalogueUpdate",
          {recordId: entry.id, active: entry.active, replacementId: entry.replacementId ?? null});
        return {item: entry};
      } catch (cause) {
        if (/duplicate|already exists/i.test(cause.message)) throw error("already-exists", "An entry already exists.");
        if (/invalid|too large/i.test(cause.message)) throw error("invalid-argument", "Invalid catalogue change.");
        throw cause;
      }
    });
  }

  async function ownerRequests(request) {
    const user = uid(request);
    const {cursor, requestId, reply} = request.data || {};
    const db = getDb();
    const person = db.doc("users/" + user);
    if (requestId != null) {
      if (typeof requestId !== "string" || !/^[a-f0-9]{64}$/.test(requestId) || !plain(reply, 1000)) {
        throw error("invalid-argument", "Invalid proposal reply.");
      }
      return db.runTransaction(async (tx) => {
        const [identity, row] = await tx.getAll(person, db.collection(REQUESTS).doc(requestId));
        if (!eligibleProvider(identity.data()) || row.get("providerId") !== user) {
          throw error("permission-denied", "Proposal unavailable.");
        }
        if (row.get("status") !== "clarification") throw error("failed-precondition", "No clarification requested.");
        tx.update(row.ref, {status: "pending", clarificationReply: reply, repliedAt: timestamp(clock())});
        return {saved: true};
      });
    }
    if (!eligibleProvider((await person.get()).data())) throw error("permission-denied", "Services account required.");
    let query = db.collection(REQUESTS).where("providerId", "==", user).orderBy("__name__").limit(16);
    if (cursor != null) {
      if (typeof cursor !== "string" || !/^[a-f0-9]{64}$/.test(cursor)) throw error("invalid-argument", "Invalid proposal page.");
      query = query.startAfter(cursor);
    }
    const docs = (await query.get()).docs;
    return {items: docs.slice(0, 15).map((row) => ({id: row.id, name: row.get("name"),
      status: row.get("status"), note: row.get("moderatorNote") ?? null,
      catalogEntryId: row.get("catalogEntryId") ?? null})), nextCursor: docs.length > 15 ? docs[14].id : null};
  }
  return {browse, snapshot, get, propose, review, put, ownerRequests};
}

module.exports = {createTaxonomyHandlers};
