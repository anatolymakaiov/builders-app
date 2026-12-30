"use strict";

const {serviceFeature} = require("./service_tester_access");
const {sandboxVisible} = require("./service_billing_environment");

const {COLLECTION, ID, hash, normalize} = require("./service_taxonomy");
const {validProvider, listing, serviceAllowed} = require("./service_directory");
const {PRIVATE, eligibleProvider, publicProviderProjection} = require("./service_provider_profiles");
const {reviewNotice} = require("./service_review_notices");
const REVIEWS = "service_reviews";
const CASES = "service_review_moderation_cases";
const DAYS = 86400000;
const idPattern = /^[a-f0-9]{64}$/;
const allowedAction = ["approve", "reject", "remove", "clarify", "dismiss"];
const reasons = ["fake", "incentivised", "privacy", "abuse", "unrelated", "other"];
const rulesReasons = new Set([...reasons, "policy"]);

function text(value, min, max) {
  if (typeof value !== "string" || value.length > max || value.trim().length < min ||
      /[\u0000-\u0008\u000b-\u001f\u007f]/u.test(value)) return null;
  return value.trim();
}

function createServiceReviews({db: getDb, error, active, notify, identityEmail,
  now = Date.now, stamp}) {
  const invalid = () => { throw error("invalid-argument", "Invalid review input."); };
  const denied = () => { throw error("permission-denied", "You cannot take this review action."); };
  const missing = () => { throw error("not-found", "Review unavailable."); };
  const conflict = () => { throw error("aborted", "Review changed. Refresh before continuing."); };
  const auth = (request) => {
    if (!request.auth?.uid) throw error("unauthenticated", "Sign in required.");
    return request.auth.uid;
  };
  const user = (db, uid) => db.doc("users/" + uid);
  const flag = (db) => db.doc("feature_flags/stroyka_services");
  const profile = (db, uid) => db.doc(PRIVATE + "/" + uid);
  const rights = (db, uid) => db.doc("service_provider_entitlements/" + uid);
  const link = (db, uid) => db.doc("account_link_members/" + uid);
  const review = (db, id) => db.collection(REVIEWS).doc(id);
  const published = (db, provider, id) =>
    db.doc("service_provider_published_reviews/" + provider + "/entries/" + id);
  const caseRef = (db, id) => db.collection(CASES).doc(id);
  const subjectId = (id, subject) => hash(id + "|" + subject);
  const sameGroup = (a, b) => a.get("groupId") && a.get("groupId") === b.get("groupId");
  const customer = (person) => active(person.data()) &&
    ["worker", "employer"].includes(person.get("role"));
  const provider = (person, account) => eligibleProvider(person.data()) &&
    account.get("providerId") === person.id && account.get("publicationState") !== "suspended";
  const enabled = (doc) => serviceFeature(doc, "publicDirectory") && serviceFeature(doc, "catalogue");
  const admin = (person) => active(person.data()) && person.get("role") === "admin" &&
    person.get("profileHold") !== true && person.get("accountOnHold") !== true;
  const accountEmail = (value) => text(value, 3, 254)?.toLowerCase();
  const noticeKey = (id, event, revision, recipient) =>
    "services-" + hash([id, event, revision, recipient].join("|"));
  const receipt = (db, id, revision, uid) =>
    user(db, uid).collection("notifications").doc(noticeKey(id, "received", revision, uid));
  const say = (tx, recipient, event, providerId, id, revision, person) =>
    notify(tx, recipient, noticeKey(id, event, revision, recipient),
      reviewNotice(event, providerId, id, person));
  const today = () => new Date(now()).toISOString().slice(0, 10);
  const quota = (db, identity, kind) =>
    db.doc("service_review_limits/" + hash([kind, identity, today()].join("|")));
  const charge = (tx, doc, cap) => {
    const count = doc.get("count") || 0;
    if (count >= cap) throw error("resource-exhausted", "Please try again tomorrow.");
    tx.set(doc.ref, {count: count + 1, expiresAt: stamp(now() + 2 * DAYS)});
  };
  const pending = (id, item, subject, revision, openedAt) => ({reviewId: id,
    providerId: item.providerId, subject, revision, kind: "submission", state: "open", openedAt});

  function authorView(doc) {
    const data = doc.data();
    if (!data) return null;
    return {reviewId: doc.id, providerId: data.providerId, providerName: data.providerName ?? "",
      status: data.status,
      revision: data.revision, ...data.draft, note: data.note ?? "",
      needsClarification: data.needsClarification === true,
      ...(data.visible && typeof data.published?.response === "string" ?
        {response: {status: "published", text: data.published.response}} : {})};
  }
  const waiting = (data) => data.status === "pending" && !data.needsClarification;
  const addressed = (doc, uid) => doc.get("providerId") === uid &&
    doc.get("authorUid") !== uid && doc.id === hash(uid + "|" + doc.get("authorUid"));

  function providerView(doc) {
    if (waiting(doc.data())) {
      const {serviceId, serviceName, rating, text} = doc.get("draft");
      return {reviewId: doc.id, status: "pending", canDecide: true,
        revision: doc.get("revision"), serviceId, serviceName, rating, text};
    }
    const data = doc.data();
    return {reviewId: doc.id, ...data.published,
      response: data.response ? {text: data.response.text, status: data.response.status,
        note: data.response.note ?? "", revision: data.response.revision,
        needsClarification: data.response.needsClarification === true} : null};
  }

  async function submit(request) {
    const uid = auth(request);
    if (request.auth.token?.email_verified !== true) denied();
    const db = getDb();
    const {providerId, serviceId, rating, confirmed, noIncentive, revision} = request.data || {};
    const body = text(request.data?.text, 15, 1200);
    const email = accountEmail(request.auth.token?.email);
    if (!email || !validProvider(providerId) || !ID.test(serviceId ?? "") ||
        !Number.isInteger(rating) || rating < 1 || rating > 5 || !body ||
        confirmed !== true || noIncentive !== true ||
        (revision != null && (!Number.isSafeInteger(revision) || revision < 1))) invalid();
    if (uid === providerId) denied();
    const ownerEmail = accountEmail(await identityEmail(providerId));
    const id = hash(providerId + "|" + uid);
    const canonicalAuthor = hash(email);
    const claim = db.doc("service_review_author_claims/" + hash(providerId + "|" + canonicalAuthor));
    const duplicate = db.doc("service_review_text_claims/" +
      hash(providerId + "|" + normalize(body)));
    const usage = quota(db, canonicalAuthor, "review");
    await db.runTransaction(async (tx) => {
      const [viewer, owner, account, entitlement, flags, myLink, theirLink, service,
        previous, author, repeated, limit] = await tx.getAll(user(db, uid),
        user(db, providerId), profile(db, providerId), rights(db, providerId), flag(db),
        link(db, uid), link(db, providerId), db.collection(COLLECTION).doc(serviceId),
        review(db, id), claim, duplicate, usage);
      if (!enabled(flags) || !customer(viewer) || !provider(owner, account) ||
          !sandboxVisible(entitlement.data(), flags, providerId, uid) ||
          !listing(entitlement.data(), now()) || sameGroup(myLink, theirLink) ||
          email === ownerEmail || email === accountEmail(owner.get("email"))) denied();
      const projection = publicProviderProjection(providerId, owner.data(), account.data());
      const sources = projection && !projection.serviceIds.includes(serviceId) ?
        await tx.get(db.collection(COLLECTION).where("replacementId", "==", serviceId).limit(61)) : null;
      if ((!projection?.serviceIds.includes(serviceId) && !sources?.docs.some((doc) =>
        projection.serviceIds.includes(doc.id) && doc.get("policy") === service.get("policy"))) ||
        !serviceAllowed({...service.data(), id: serviceId}, account.get("authorizedServices"), now()) ||
        service.get("active") !== true ||
          ["category", "subcategory"].includes(service.get("type"))) invalid();
      if (author.exists && author.get("reviewId") !== id) denied();
      if (repeated.exists && repeated.get("reviewId") !== id) {
        throw error("already-exists", "A review with this text already exists for this provider.");
      }
      const groupId = myLink.get("groupId");
      if (typeof groupId === "string" && validProvider(groupId)) {
        const group = (await tx.get(db.doc("account_link_groups/" + groupId))).get("memberIds");
        if (Array.isArray(group) && group.includes(uid)) {
          const siblingIds = group.filter((member) => validProvider(member) && member !== uid).slice(0, 20);
          if (siblingIds.length) {
            const siblings = await tx.getAll(...siblingIds.map((member) =>
              review(db, hash(providerId + "|" + member))));
            if (siblings.some((item) => item.exists)) denied();
          }
        }
      }
      if (previous.exists && revision == null) {
        throw error("already-exists", "Update the existing review instead.");
      }
      if ((revision ?? null) !== (previous.get("revision") ?? null)) conflict();
      if (previous.get("status") === "removed") denied();
      if (previous.exists && waiting(previous.data()) && previous.get("draft.text") === body &&
          previous.get("draft.rating") === rating && previous.get("draft.serviceId") === serviceId) conflict();
      const prior = previous.exists && waiting(previous.data()) ?
        await tx.get(receipt(db, id, revision, providerId)) : null;
      if (prior?.exists) tx.update(prior.ref, {read: true});
      const at = stamp(now());
      const draft = {serviceId, serviceName: service.get("name") || "", rating, text: body};
      const next = (revision || 0) + 1;
      charge(tx, limit, 5);
      tx.set(claim, {reviewId: id});
      tx.set(duplicate, {reviewId: id});
      tx.set(previous.ref, {providerId, providerName: projection.displayName,
        authorUid: uid, status: "pending", revision: next,
        draft, confirmedExperience: true, noIncentive: true,
        transactionVerification: "not_verified", note: "", needsClarification: false,
        updatedAt: at, ...(previous.exists ? {} : {createdAt: at})}, {merge: true});
      tx.set(caseRef(db, subjectId(id, "review")), {
        ...pending(id, {providerId}, "review", next, at), state: "awaiting_provider",
      });
      await say(tx, providerId, "received", providerId, id, next, owner.data());
      await say(tx, uid, "submitted", providerId, id, next, viewer.data());
    });
    return {reviewId: id};
  }

  async function mine(request) {
    const uid = auth(request);
    const db = getDb();
    const providerId = request.data?.providerId;
    if (!validProvider(providerId)) invalid();
    const [viewer, flags, record, myLink, theirLink] = await db.getAll(user(db, uid), flag(db),
      review(db, hash(providerId + "|" + uid)), link(db, uid), link(db, providerId));
    if (!customer(viewer) || !enabled(flags)) denied();
    return {review: authorView(record), relatedAccount: uid === providerId || Boolean(sameGroup(myLink, theirLink))};
  }

  async function owned(request) {
    const uid = auth(request);
    const db = getDb();
    const cursor = request.data?.cursor;
    if (cursor != null && !idPattern.test(cursor)) invalid();
    const [person, account, flags, summary] = await db.getAll(user(db, uid), profile(db, uid), flag(db),
      db.doc("service_provider_review_summaries/" + uid));
    if (!provider(person, account)) denied();
    if (!enabled(flags)) return {items: [], count: 0, nextCursor: null};
    let query = db.collection(REVIEWS).where("providerId", "==", uid)
      .orderBy("__name__").limit(21);
    if (cursor) query = query.startAfter(cursor);
    const page = (await query.get()).docs;
    const rows = page.slice(0, 20).filter((doc) => addressed(doc, uid) &&
      (doc.get("visible") || waiting(doc.data())));
    if (rows.length) {
      const [self, ...authors] = await db.getAll(link(db, uid),
        ...rows.map((doc) => link(db, doc.get("authorUid"))));
      for (let i = rows.length - 1; i >= 0; --i) {
        if (sameGroup(self, authors[i])) rows.splice(i, 1);
      }
    }
    return {items: rows.slice(0, 20).map(providerView),
      count: summary.get("publishedCount") ?? 0, rating: summary.get("publishedRating") ?? null,
      nextCursor: page.length > 20 ? page[19].id : null};
  }

  async function respond(request) {
    const uid = auth(request);
    const db = getDb();
    const {reviewId, revision} = request.data || {};
    const body = text(request.data?.text, 5, 1200);
    if (!idPattern.test(reviewId ?? "") || !body || !Number.isSafeInteger(revision) || revision < 0) invalid();
    await db.runTransaction(async (tx) => {
      const [person, account, flags, doc, limit] = await tx.getAll(user(db, uid),
        profile(db, uid), flag(db), review(db, reviewId), quota(db, uid, "response"));
      if (!provider(person, account) || !enabled(flags)) denied();
      const data = doc.data();
      if (!data?.visible || data.providerId !== uid) missing();
      if (revision !== (data.response?.revision ?? 0)) conflict();
      const at = stamp(now());
      const next = revision + 1;
      charge(tx, limit, 20);
      tx.update(doc.ref, {response: {revision: next, status: "pending",
        text: body, note: "", needsClarification: false}});
      tx.set(caseRef(db, subjectId(reviewId, "response")), pending(reviewId, data, "response", next, at));
      await say(tx, uid, "response_submitted", uid, reviewId, next, person.data());
    });
    return {submitted: true};
  }

  async function report(request) {
    const uid = auth(request);
    const db = getDb();
    const {reviewId, subject, reason} = request.data || {};
    const note = text(request.data?.note ?? "", 0, 600);
    if (!idPattern.test(reviewId ?? "") || !["review", "response"].includes(subject) ||
        !reasons.includes(reason) || note == null) invalid();
    await db.runTransaction(async (tx) => {
      const [viewer, account, flags, doc, limit] = await tx.getAll(user(db, uid), profile(db, uid),
        flag(db), review(db, reviewId), quota(db, uid, "report"));
      const data = doc.data();
      if (!enabled(flags) || (!customer(viewer) &&
          !(provider(viewer, account) && data?.providerId === uid))) denied();
      if (!data?.visible || (subject === "response" && !data.published.response)) missing();
      const revision = subject === "review" ? data.published.revision : data.published.responseRevision;
      const id = hash([reviewId, subject, revision, uid, "report"].join("|"));
      const existing = await tx.get(caseRef(db, id));
      if (existing.exists) return;
      charge(tx, limit, 5);
      tx.create(existing.ref, {...pending(reviewId, data, subject, revision, stamp(now())),
        kind: "report", reporterUid: uid, reason, note});
      await say(tx, uid, "reported", data.providerId, reviewId, id, viewer.data());
    });
    return {submitted: true};
  }

  async function queue(request) {
    const uid = auth(request);
    const db = getDb();
    const cursor = request.data?.cursor;
    const filter = request.data?.filter ?? (request.data?.published === true ? "published" : "open");
    if (!["open", "pending", "published", "reported", "rejected", "removed"].includes(filter)) invalid();
    const archive = filter === "rejected" || filter === "removed";
    if (cursor != null && (typeof cursor !== "string" || !(archive ? /^[A-Za-z0-9]{20}$/ : idPattern).test(cursor))) invalid();
    if (!admin(await user(db, uid).get())) denied();
    if (archive) {
      let query = db.collection("service_review_audit").where("action", "==", filter === "rejected" ? "reject" : "remove")
        .orderBy("__name__").limit(16);
      if (cursor) query = query.startAfter(cursor);
      const docs = (await query.get()).docs;
      return {items: docs.slice(0, 15).map((doc) => ({caseId: doc.id, archive: true,
        revision: doc.get("revision"), subject: doc.get("subject"), reason: doc.get("reason") ?? "",
        note: doc.get("note") ?? "", text: doc.get("moderatedText") ?? ""})),
      nextCursor: docs.length > 15 ? docs[14].id : null};
    }
    if (filter === "published") {
      let query = db.collection(REVIEWS).where("visible", "==", true)
        .orderBy("__name__").limit(16);
      if (cursor) query = query.startAfter(cursor);
      const rows = (await query.get()).docs;
      const items = rows.slice(0, 15).flatMap((row) => {
        const value = row.get("published");
        if (!value) return [];
        const common = {caseId: row.id, providerId: row.get("providerId"),
          proactive: true, serviceName: value.serviceName ?? ""};
        return [{...common, subject: "review", revision: value.revision,
          rating: value.rating, text: value.text},
        ...(value.response ? [{...common, subject: "response",
          revision: value.responseRevision, text: value.response}] : [])];
      });
      return {items, nextCursor: rows.length > 15 ? rows[14].id : null};
    }
    let query = db.collection(CASES).where("state", "==", "open");
    if (filter === "reported") query = query.where("kind", "==", "report");
    // Older submission cases predate the kind field. Filter them after paging.
    query = query.orderBy("__name__").limit(16);
    if (cursor) query = query.startAfter(cursor);
    const cases = (await query.get()).docs;
    const rows = cases.slice(0, 15);
    const docs = rows.length ? await db.getAll(...rows.map((doc) => review(db, doc.get("reviewId")))) : [];
    const items = rows.flatMap((item, i) => {
      const entry = docs[i].data();
      if (!entry) return [];
      const data = item.data();
      const report = data.kind === "report";
      if (filter === "pending" && report) return [];
      const target = report ? entry.published : data.subject === "review" ? entry.draft : entry.response;
      const version = report ? (data.subject === "review" ? target?.revision : target?.responseRevision) :
        (data.subject === "review" ? entry.revision : target?.revision);
      return [{caseId: item.id, providerId: entry.providerId, revision: data.revision,
        subject: data.subject, report, stale: data.revision !== version,
        rating: target?.rating ?? null, serviceName: target?.serviceName ?? null,
        text: (report && data.subject === "response" ? target?.response : target?.text) ?? "",
        reason: data.reason ?? "", note: data.note ?? ""}];
    });
    return {items, nextCursor: cases.length > 15 ? rows.at(-1).id : null};
  }

  async function notice(request) {
    const uid = auth(request);
    const id = request.data?.reviewId;
    if (!idPattern.test(id ?? "")) invalid();
    const db = getDb();
    const [person, account, flags, doc] = await db.getAll(user(db, uid), profile(db, uid),
      flag(db), review(db, id));
    if (!enabled(flags) || !doc.exists) missing();
    if (customer(person) && doc.get("authorUid") === uid) {
      const providerId = doc.get("providerId");
      const [owner, providerAccount, grant] = await db.getAll(user(db, providerId),
        profile(db, providerId), rights(db, providerId));
      const projection = publicProviderProjection(providerId, owner.data(), providerAccount.data());
      const key = doc.get("draft.serviceId");
      const services = [];
      if (listing(grant.data(), now()) && projection?.serviceIds.includes(key) &&
          sandboxVisible(grant.data(), flags, providerId, uid)) {
        const item = await db.collection(COLLECTION).doc(key).get();
        if (item.get("active") === true) services.push({id: key, name: item.get("name")});
      }
      return {review: {...authorView(doc), services}};
    }
    if (provider(person, account) && addressed(doc, uid) && (doc.get("visible") || waiting(doc.data()))) {
      const [mine, theirs] = await db.getAll(link(db, uid), link(db, doc.get("authorUid")));
      if (sameGroup(mine, theirs)) missing();
      return {review: providerView(doc)};
    }
    missing();
  }

  // Internal one-time repair: claim only an unresolved legacy submission, once per revision.
  async function reroutePending(id) {
    if (!idPattern.test(id)) invalid();
    const db = getDb();
    return db.runTransaction(async (tx) => {
      const [doc, task] = await tx.getAll(review(db, id), caseRef(db, subjectId(id, "review")));
      if (!doc.exists || !waiting(doc.data()) || task.get("state") !== "open" ||
          task.get("kind") !== "submission" || task.get("subject") !== "review" ||
          task.get("reviewId") !== id || task.get("revision") !== doc.get("revision")) return false;
      const {providerId, authorUid, revision} = doc.data();
      if (!addressed(doc, providerId) || task.get("providerId") !== providerId) denied();
      const [author, owner, account, a, b, flags, existing] = await tx.getAll(user(db, authorUid),
        user(db, providerId), profile(db, providerId), link(db, authorUid), link(db, providerId),
        flag(db), receipt(db, id, revision, providerId));
      if (!customer(author) || !provider(owner, account) || !enabled(flags) || sameGroup(a, b) ||
          (accountEmail(author.get("email")) &&
           accountEmail(author.get("email")) === accountEmail(owner.get("email")))) denied();
      tx.update(task.ref, {state: "awaiting_provider"});
      if (!existing.exists) await say(tx, providerId, "received", providerId, id, revision, owner.data());
      return true;
    });
  }

  function decide(request) {
    const {reviewId, revision, decision} = request.data || {};
    if (!idPattern.test(reviewId ?? "") || !["publish", "decline"].includes(decision)) invalid();
    return adjudicate({auth: request.auth, data: {caseId: subjectId(reviewId, "review"),
      revision, action: decision === "publish" ? "approve" : "reject"}}, true);
  }

  function moderate(request) {
    return adjudicate(request, false);
  }

  async function adjudicate(request, byProvider) {
    const uid = auth(request);
    const db = getDb();
    const {caseId, revision, action, reason, proactive, subject} = request.data || {};
    const note = text(request.data?.note ?? "", 0, 600);
    if (!idPattern.test(caseId ?? "") || !Number.isSafeInteger(revision) ||
        !allowedAction.includes(action) || note == null ||
        (!byProvider && ["reject", "remove"].includes(action) && !rulesReasons.has(reason)) ||
        (!byProvider && ["reject", "remove"].includes(action) && note.length < 5) ||
        (action === "clarify" && note.length < 5) ||
        (proactive === true && (action !== "remove" || !["review", "response"].includes(subject)))) invalid();
    return db.runTransaction(async (tx) => {
      const proactiveRemoval = proactive === true;
      const [moderator, record] = await tx.getAll(user(db, uid),
        proactiveRemoval ? review(db, caseId) : caseRef(db, caseId));
      if (!byProvider && !admin(moderator)) denied();
      const expected = byProvider ? "awaiting_provider" : "open";
      if (!record.exists || (!proactiveRemoval && record.get("state") !== expected)) missing();
      const data = proactiveRemoval ? {reviewId: record.id, kind: "report", subject, revision} : record.data();
      const rec = proactiveRemoval ? record : await tx.get(review(db, data.reviewId));
      const entry = rec.data();
      if (!entry) missing();
      if (byProvider) {
        if (data.kind !== "submission" || data.subject !== "review" || data.providerId !== uid ||
            !addressed(rec, uid) || !waiting(entry)) denied();
      } else {
        if ([entry.authorUid, entry.providerId, data.reporterUid].includes(uid)) denied();
        if (data.kind === "submission" && data.subject === "review" && action !== "clarify") denied();
      }
      if (data.revision !== revision) conflict();
      const isResponse = data.subject === "response";
      const isReport = data.kind === "report";
      const current = isResponse ? entry.response : entry;
      const publishedVersion = isResponse ? entry.published?.responseRevision : entry.published?.revision;
      if (isReport && !["remove", "dismiss", "clarify"].includes(action) ||
          !isReport && ["dismiss", "remove"].includes(action)) invalid();
      if (action !== "dismiss" && (isReport ? publishedVersion : current?.revision) !== revision) conflict();
      const summaryRef = db.doc("service_provider_review_summaries/" + entry.providerId);
      const [author, owner, account, myLink, theirLink, aggregate] = await tx.getAll(user(db, entry.authorUid),
        user(db, entry.providerId), profile(db, entry.providerId), link(db, entry.authorUid),
        link(db, entry.providerId), summaryRef);
      let received;
      if (byProvider) {
        const [flags, incoming] = await tx.getAll(flag(db), receipt(db, rec.id, revision, uid));
        if (!enabled(flags) || !provider(owner, account) || !customer(author) ||
            sameGroup(myLink, theirLink) || (accountEmail(author.get("email")) &&
            accountEmail(author.get("email")) === accountEmail(owner.get("email")))) denied();
        received = incoming;
      }
      if (action === "approve" && (!customer(author) || !provider(owner, account) ||
          sameGroup(myLink, theirLink) || (isResponse && !entry.visible))) denied();
      if (action === "approve" && !isResponse) {
        const serviceId = entry.draft.serviceId;
        const service = await tx.get(db.collection(COLLECTION).doc(serviceId));
        const ids = account.get("serviceIds") || [];
        const sources = !ids.includes(serviceId) ? await tx.get(db.collection(COLLECTION)
          .where("replacementId", "==", serviceId).limit(61)) : null;
        if (service.get("active") !== true ||
            !serviceAllowed({...service.data(), id: serviceId}, account.get("authorizedServices"), now()) ||
            (!ids.includes(serviceId) && !sources?.docs.some((doc) =>
              ids.includes(doc.id) && doc.get("policy") === service.get("policy")))) denied();
      }
      const at = stamp(now());
      const status = {approve: "published", reject: "rejected", remove: "removed",
        clarify: "pending", dismiss: "dismissed"}[action];
      if (received?.exists) tx.update(received.ref, {read: true});
      const audit = db.collection("service_review_audit").doc();
      tx.create(audit, {caseId, reviewId: rec.id, moderatorUid: uid, revision,
        action, subject: data.subject, ...(reason ? {reason} : {}), note, createdAt: at,
        ...(["reject", "remove"].includes(action) ? {moderatedText: (action === "remove" ?
          (isResponse ? entry.published?.response : entry.published?.text) :
          (isResponse ? current?.text : entry.draft?.text)) ?? ""} : {})});
      if (isReport && action === "clarify") {
        const recipient = isResponse ? owner : author;
        if (isResponse) {
          tx.update(rec.ref, {response: {...entry.response, note, needsClarification: true}});
        } else {
          tx.update(rec.ref, {note, needsClarification: true});
        }
        tx.update(record.ref, {clarificationRequestedAt: at});
        await say(tx, recipient.id, isResponse ? "response_clarification" : "clarification",
          entry.providerId, rec.id, audit.id, recipient.data());
        return {status: "pending"};
      }
      if (!proactiveRemoval) tx.update(record.ref, {state: "resolved", action, decidedAt: at});
      if (action === "dismiss") return {status};
      const output = {status, note, needsClarification: action === "clarify"};
      let visible = entry.published ?? null;
      if (isResponse) {
        // Removing a published response never changes the review or its score.
        if (!isReport || current?.revision === revision) {
          tx.update(rec.ref, {response: {...current, ...output}});
        }
        if (action === "approve") visible = {...visible, response: current.text, responseRevision: revision};
        if (action === "remove") {
          visible = {...visible};
          delete visible.response;
          delete visible.responseRevision;
        }
      } else {
        if (action === "approve") visible = {...visible, ...entry.draft, revision,
          publishedAt: visible?.publishedAt ?? at, authorDisplayName: ""};
        if (action === "remove") visible = null;
        tx.update(rec.ref, output);
        if (action === "remove") {
          tx.set(caseRef(db, subjectId(rec.id, "response")), {state: "resolved"}, {merge: true});
          tx.set(caseRef(db, subjectId(rec.id, "review")), {state: "resolved"}, {merge: true});
        }
      }
      if (["approve", "remove"].includes(action)) {
        tx.update(rec.ref, {published: visible, visible: visible !== null});
        const target = published(db, entry.providerId, rec.id);
        if (visible) tx.set(target, {...visible, publicationState: "published"});
        else tx.delete(target);
        if (!isResponse) {
          const count = (aggregate.get("publishedCount") || 0) + Number(!!visible) - Number(!!entry.published);
          const sum = (aggregate.get("ratingSum") || 0) +
            (visible?.rating ?? 0) - (entry.published?.rating ?? 0);
          tx.set(summaryRef, {publishedCount: count, ratingSum: sum,
            publishedRating: count > 0 ? sum / count : null});
        }
      }
      const event = (isResponse ? "response_" : "") + (action === "clarify" ? "clarification" : status);
      const recipient = isResponse ? owner : author;
      await say(tx, recipient.id, event, entry.providerId, rec.id, audit.id, recipient.data());
      if (isResponse && action === "approve") {
        const other = isResponse ? author : owner;
        await say(tx, other.id, event, entry.providerId, rec.id, audit.id, other.data());
      }
      return {status};
    });
  }
  return {decide, reroutePending, submit, mine, owned, respond, report, queue, moderate, notice};
}

module.exports = {createServiceReviews};
