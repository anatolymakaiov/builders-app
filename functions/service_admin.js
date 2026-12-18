"use strict";

const {PRIVATE, eligibleProvider, publicProviderProjection} = require("./service_provider_profiles");
const {COLLECTION, ID, normalize, plain} = require("./service_taxonomy");
const {listing, validProvider} = require("./service_directory");
const {completion} = require("./service_provider_workspace");
const {PATH, plans, ms} = require("./service_billing_plans");

const RIGHTS = "service_provider_entitlements";
const BILL = "service_provider_billing";
const REPORTS = "service_provider_reports";
const FLAGS = "feature_flags/stroyka_services";
const PAGE = 20;
const providerStates = ["draft", "pending", "changes_requested", "published", "suspended"];
const plansIds = ["basic", "professional", "featured"];
const at = (value) => Number.isFinite(ms(value)) ? ms(value) : null;
const validHash = (value) => typeof value === "string" && /^[a-f0-9]{64}$/.test(value);

function createServiceAdmin({db: getDb, error, active, stamp, now = Date.now}) {
  const invalid = () => { throw error("invalid-argument", "Invalid Services management request."); };
  const requireAdmin = (doc) => {
    if (!active(doc.data()) || doc.get("role") !== "admin" ||
        doc.get("profileHold") === true || doc.get("accountOnHold") === true) {
      throw error("permission-denied", "Administrator access required.");
    }
  };
  const user = (db, uid) => db.collection("users").doc(uid);
  const audit = (db, tx, uid, action, detail) => tx.create(db.collection("service_admin_audit").doc(),
    {actorUid: uid, action, ...detail, createdAt: stamp(now())});
  const count = async (query) => (await query.count().get()).data().count;

  async function page(db, collection, query, cursor, by = "__name__") {
    let ordered = query.orderBy(by);
    if (by !== "__name__") ordered = ordered.orderBy("__name__");
    if (cursor != null) {
      if (!validProvider(cursor)) invalid();
      if (by === "__name__") ordered = ordered.startAfter(cursor);
      else {
        const last = await db.collection(collection).doc(cursor).get();
        if (!last.exists || typeof last.get(by) !== "string") invalid();
        ordered = ordered.startAfter(last.get(by), cursor);
      }
    }
    const rows = (await ordered.limit(PAGE + 1).get()).docs;
    return {rows: rows.slice(0, PAGE), nextCursor: rows.length > PAGE ? rows[PAGE - 1].id : null};
  }

  async function providers(db, input, featured = false) {
    const states = featured ? [] : [...providerStates, "listingHold"];
    const query = input.query == null ? "" : typeof input.query === "string" && input.query.length <= 128 ?
      input.query.trim() : invalid();
    if (input.state && (!states.includes(input.state) || query)) invalid();
    if (featured && query) invalid();
    let rows, nextCursor = null;
    if (featured) {
      const result = await page(db, RIGHTS, db.collection(RIGHTS).where("featured", "==", true), input.cursor);
      nextCursor = result.nextCursor;
      rows = result.rows.length ? await db.getAll(...result.rows.map((row) => db.collection(PRIVATE).doc(row.id))) : [];
    } else if (query && validProvider(query)) {
      const exact = !input.cursor && await db.collection(PRIVATE).doc(query).get();
      if (exact?.exists) rows = [exact];
    }
    if (!rows) {
      let filter = db.collection(PRIVATE);
      const phrase = normalize(query);
      if (query && phrase.length < 2) invalid();
      if (query) filter = filter.where("searchName", ">=", phrase).where("searchName", "<=", phrase + "\uf8ff");
      if (input.state === "listingHold") filter = filter.where("listingSuspended", "==", true);
      else if (input.state) filter = filter.where("publicationState", "==", input.state);
      ({rows, nextCursor} = await page(db, PRIVATE, filter, input.cursor, query ? "searchName" : "__name__"));
    }
    const existing = rows.filter((profile) => profile.exists);
    const related = existing.length ? await db.getAll(db.doc(FLAGS), ...existing.flatMap((row) =>
      [user(db, row.id), db.collection(RIGHTS).doc(row.id)])) : [];
    return {items: existing.map((row, i) => {
      const identity = related[1 + i * 2].data();
      const rights = related[2 + i * 2].data();
      const grant = rights?.source === "gocardless_sandbox" && related[0].get("sandboxBillingEnabled") !== true ?
        null : listing(rights, now());
      const account = row.data();
      const published = publicProviderProjection(row.id, identity, account);
      const preview = published || publicProviderProjection(row.id, identity,
        {...account, listingSuspended: false, publicationState: "published"});
      return {id: row.id, name: account.displayName || "", status: account.publicationState,
        moderatorNote: account.publicationState === "changes_requested" ? account.moderatorNote || "" : "",
        revision: account.revision ?? 0,
        completed: account.onboardingComplete === true, suspended: account.listingSuspended === true,
        profile: preview, selected: (account.selections || []).map(({id, name}) => ({id, name})),
        authorized: account.authorizedServices || {}, plan: rights?.plan ?? null,
        source: rights?.source ?? null, expiresAt: at(rights?.listingExpiresAt),
        eligible: grant != null, sponsored: !!(grant?.featured && published && !account.sponsoredSuspended),
        sponsoredSuspended: account.sponsoredSuspended === true};
    }), nextCursor};
  }

  async function read(request) {
    const uid = request.auth?.uid;
    if (!uid) throw error("unauthenticated", "Sign in required.");
    const db = getDb();
    requireAdmin(await user(db, uid).get());
    const input = request.data || {};
    const {view, cursor, state} = input;
    if (view === "overview") {
      const accounts = db.collection(PRIVATE);
      const flags = await db.doc(FLAGS).get();
      const stampNow = stamp(now());
      const eligible = db.collection(RIGHTS).where("status", "==", "active")
        .where("listing", "==", true).where("listingStartsAt", "<=", stampNow)
        .where("listingExpiresAt", ">", stampNow).orderBy("listingStartsAt").orderBy("listingExpiresAt");
      const sandbox = flags.get("sandboxBillingEnabled") === true;
      const pendingReviews = db.collection("service_review_moderation_cases")
        .where("state", "==", "open").where("subject", "==", "review");
      const tasks = {
        providers: count(accounts),
        published: count(accounts.where("publicationState", "==", "published")),
        suspended: Promise.all([count(accounts.where("listingSuspended", "==", true)),
          count(accounts.where("publicationState", "==", "suspended")),
          count(accounts.where("listingSuspended", "==", true).where("publicationState", "==", "suspended")),
        ]).then(([holds, legacy, both]) => holds + legacy - both),
        subscriptions: sandbox ? count(eligible.where("source", "==", "gocardless_sandbox")) : Promise.resolve(0),
        proposals: count(db.collection("service_taxonomy_requests").where("status", "in", ["pending", "clarification"])),
        reviews: Promise.all([count(pendingReviews), count(pendingReviews.where("kind", "==", "report"))])
          .then(([all, reports]) => all - reports),
        catalogue: count(db.collection(COLLECTION).where("active", "==", true).where("type", "not-in", ["category", "subcategory"])),
        complaints: count(db.collection(REPORTS).where("status", "==", "pending")),
      };
      for (const plan of plansIds) {
        const query = eligible.where("plan", "==", plan);
        tasks[plan] = sandbox ? count(query) : Promise.all([
          count(query), count(query.where("source", "==", "gocardless_sandbox")),
        ]).then(([all, paid]) => all - paid);
      }
      const keys = Object.keys(tasks);
      const values = await Promise.all(Object.values(tasks));
      return {totals: Object.fromEntries(keys.map((key, i) => [key, values[i]]))};
    }
    if (view === "providers" || view === "featured") return providers(db, input, view === "featured");
    if (view === "plans") return {items: plans((await db.doc(PATH).get()).data())};

    let collection, allowed;
    if (view === "requests") {
      collection = "service_taxonomy_requests";
      allowed = ["pending", "clarification", "approved", "merged", "rejected"];
    } else if (view === "reports") {
      collection = REPORTS;
      allowed = ["pending", "resolved", "dismissed"];
    } else if (view === "subscriptions") {
      collection = BILL;
      allowed = [];
    } else return invalid();
    if (state && !allowed.includes(state)) invalid();
    const base = db.collection(collection);
    const {rows, nextCursor} = await page(db, collection, state ? base.where("status", "==", state) : base, cursor);
    const lookup = async (source, ids, field) => {
      const unique = [...new Set(ids.filter(validProvider))];
      if (!unique.length) return new Map();
      const docs = await db.getAll(...unique.map((id) => db.collection(source).doc(id)), {fieldMask: [field]});
      return new Map(docs.map((doc) => [doc.id, doc.get(field) ?? null]));
    };
    const providerNames = await lookup(PRIVATE, rows.map((row) => view === "subscriptions" ? row.id : row.get("providerId")), "displayName");
    const categoryNames = view === "requests" ? await lookup(COLLECTION, rows.map((row) => row.get("categoryId")), "name") : new Map();
    const select = (value, fields) => Object.fromEntries(fields.filter((key) => value[key] != null)
      .map((key) => [key, value[key]]));
    const items = rows.map((row) => {
      const data = row.data();
      if (view === "subscriptions") {
        const contract = data.coverage?.contract ?? data.contract ?? data.grant?.contract;
        return {id: row.id, providerName: providerNames.get(row.id) ?? null, status: data.suspended === true ? "suspended" :
          data.status === "active" && !(ms(data.coverage?.endAt ?? data.grant?.endsAt) > now()) ?
            "expired" : data.status ?? "inactive",
        plan: contract?.plan ?? null, amountPence: contract?.amountPence ?? null,
        nextPlan: data.change ? data.contract?.plan ?? null : null,
        expiresAt: at(data.coverage?.endAt ?? data.grant?.endsAt), kind: data.grant?.kind ?? null,
        paid: !!data.subscriptionId, renewalDate: data.upcoming ?? null};
      }
      return {id: row.id, createdAt: at(data.createdAt), providerName: providerNames.get(data.providerId) ?? null,
        categoryName: categoryNames.get(data.categoryId) ?? null, ...select(data, view === "requests" ?
        ["providerId", "name", "categoryId", "rootId", "sourceUrl", "explanation", "qualificationCode",
          "status", "catalogEntryId", "moderatorNote", "clarificationReply"] :
        ["providerId", "reason", "note", "status", "resolution"]) };
    });
    return {items, nextCursor};
  }

  async function act(request) {
    const uid = request.auth?.uid;
    if (!uid) throw error("unauthenticated", "Sign in required.");
    const {action, id, reason, serviceId, endsAt, revision} = request.data || {};
    if (!plain(reason, 300)) invalid();
    const db = getDb();
    const report = ["resolveReport", "dismissReport"].includes(action);
    if (report ? !validHash(id) : !validProvider(id)) invalid();
    return db.runTransaction(async (tx) => {
      const subject = db.collection(report ? REPORTS : PRIVATE).doc(id);
      const [actor, record] = await tx.getAll(user(db, uid), subject);
      requireAdmin(actor);
      if (!record.exists) throw error("not-found", "Record unavailable.");
      if (report) {
        if (record.get("status") !== "pending") throw error("failed-precondition", "Report already resolved.");
        tx.update(subject, {status: action === "resolveReport" ? "resolved" : "dismissed",
          resolution: reason, resolvedAt: stamp(now())});
      } else {
        const identity = (await tx.get(user(db, id))).data();
        if (!eligibleProvider(identity) || id === uid || record.get("providerId") !== id) {
          throw error("permission-denied", "An eligible provider is required.");
        }
        const profile = record.data();
        let patch;
        switch (action) {
        case "publish": case "requestChanges":
          if (profile.publicationState !== "pending" || profile.onboardingComplete !== true ||
              !Number.isSafeInteger(revision) || revision !== profile.revision) {
            throw error("failed-precondition", "Reload and review the current submitted profile.");
          }
          if (action === "requestChanges") {
            patch = {publicationState: "changes_requested", moderatorNote: reason};
          } else {
            const [rights, flags] = await tx.getAll(db.collection(RIGHTS).doc(id), db.doc(FLAGS));
            if (completion(profile).length || profile.listingSuspended === true || !listing(rights.data(), now()) ||
              (rights.get("source") === "gocardless_sandbox" && flags.get("sandboxBillingEnabled") !== true)) {
              throw error("failed-precondition", "Completed profile and active Services entitlement required.");
            }
            patch = {publicationState: "published", moderatorNote: ""};
          }
          break;
        case "suspendListing": case "restoreListing":
          patch = {listingSuspended: action === "suspendListing"};
          break;
        case "suspendSponsored": case "restoreSponsored":
          patch = {sponsoredSuspended: action === "suspendSponsored"};
          break;
        case "authorizeService": case "revokeService": {
          if (typeof serviceId !== "string" || !ID.test(serviceId)) invalid();
          const item = await tx.get(db.collection(COLLECTION).doc(serviceId));
          const approvals = {...profile.authorizedServices};
          if (action === "authorizeService") {
            if (item.get("active") !== true || item.get("policy") !== "authorisation_required" ||
                !profile.serviceIds?.includes(serviceId) || !Number.isSafeInteger(endsAt) ||
                endsAt <= now() || endsAt > now() + 366 * 86400000) invalid();
            approvals[serviceId] = endsAt;
          } else delete approvals[serviceId];
          patch = {authorizedServices: approvals};
          break;
        }
        default: return invalid();
        }
        tx.update(subject, {...patch, revision: (profile.revision ?? 0) + 1});
      }
      audit(db, tx, uid, action, {recordId: id, reason,
        ...(serviceId && typeof serviceId === "string" && ID.test(serviceId) ? {serviceId} : {}),
        ...(action === "authorizeService" ? {endsAt} : {})});
      return {saved: true};
    });
  }
  return {read, act};
}

module.exports = {createServiceAdmin};
