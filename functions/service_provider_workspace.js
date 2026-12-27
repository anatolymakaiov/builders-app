"use strict";

const {serviceFeature} = require("./service_tester_access");
const {sandboxVisible} = require("./service_billing_environment");

const {ROLE, PRIVATE, eligibleProvider, publicProviderProjection, TYPES} =
  require("./service_provider_profiles");
const {COLLECTION, ID, httpsSource, normalize} = require("./service_taxonomy");
const {PLAN_IDS, ms} = require("./service_billing_plans");
const {createDirectory, listing} = require("./service_directory");
const FLAG = "feature_flags/stroyka_services";
const TERMS_VERSION = "2026-05-20";
const TERMS_LANGUAGES = ["en", "ru", "uk", "pl"];
const LIMITS = {displayName: 100, bio: 1200, townCity: 80, address: 220, postcode: 12,
  telephone: 35, businessEmail: 160, website: 250, spokenLanguages: 160,
  professionalInfo: 600, companyNumber: 12, vatNumber: 32, professionalMembership: 160,
  registrationAuthority: 160, licenceNumber: 80, qualifications: 400, certificates: 400,
  professionalInsurance: 400};
const BOOLS = ["online", "inPerson", "publishTelephone", "publishEmail", "publishWebsite",
  "publishProfessionalInfo", "publishAddress"];
const allowed = new Set([...Object.keys(LIMITS), ...BOOLS, "providerType"]);
const validId = (id) => typeof id === "string" && ID.test(id);
const email = (value) => typeof value === "string" && /^[^\s@]+@[^\s@]+\.[^\s@]+$/u.test(value);
const telephone = (value) => typeof value === "string" && /^[+() .\d-]{6,35}$/u.test(value) &&
  (value.match(/\d/g) || []).length >= 7;
const postcode = (value) => /^(?:GIR\s?0AA|[A-Z]{1,2}\d[A-Z\d]?\s?\d[A-Z]{2})$/i.test(value);

function completion(profile, {forListing = true} = {}) {
  const missing = [];
  if (!TYPES.has(profile.providerType)) missing.push("providerType");
  if (!profile.serviceIds?.length) missing.push("serviceIds");
  if (!profile.displayName) missing.push("displayName");
  if (!profile.bio) missing.push("bio");
  if (!profile.online && !profile.inPerson) missing.push("delivery");
  if (profile.inPerson && !profile.townCity) missing.push("townCity");
  if (profile.townCity && !/^[\p{L}\p{M} .’'-]+$/u.test(profile.townCity)) missing.push("townCity");
  if (forListing && (!profile.publishEmail || !email(profile.businessEmail)) &&
      (!profile.publishTelephone || !telephone(profile.telephone)) &&
      (!profile.publishWebsite || !httpsSource(profile.website))) missing.push("contact");
  if (forListing && missing.includes("contact")) {
    if (profile.publishEmail) missing.push("businessEmail");
    if (profile.publishTelephone) missing.push("telephone");
    if (profile.publishWebsite) missing.push("website");
  }
  if (profile.postcode && !postcode(profile.postcode)) missing.push("postcode");
  if (forListing && profile.companyNumber && !/^[A-Z0-9]{6,12}$/i.test(profile.companyNumber)) {
    missing.push("companyNumber");
  }
  return missing;
}

function sanitizeFields(input, invalid) {
  if (!input || typeof input !== "object" || Array.isArray(input) ||
      Object.keys(input).some((key) => !allowed.has(key))) invalid();
  const output = {};
  for (const [key, value] of Object.entries(input)) {
    if (key === "providerType") {
      if (!TYPES.has(value)) invalid();
    } else if (BOOLS.includes(key)) {
      if (typeof value !== "boolean") invalid();
    } else if (typeof value !== "string" || value.length > LIMITS[key] ||
        /[\u0000-\u0008\u000b-\u001f\u007f]/u.test(value)) invalid();
    output[key] = typeof value === "string" ? value.trim() : value;
  }
  if (output.townCity !== undefined) {
    output.location = {countryCode: "GB", townCity: output.townCity};
  }
  return output;
}

function snapshot(data, identity, owner) {
  return {...Object.fromEntries(Object.entries(data).filter(([key]) => allowed.has(key))),
    step: data.step ?? 0, revision: data.revision ?? 0, completed: data.onboardingComplete === true,
    ...(PLAN_IDS.includes(data.preferredPlanId) ? {preferredPlanId: data.preferredPlanId} : {}),
    publicationState: data.listingSuspended === true ? "suspended" : data.publicationState,
    selections: data.selections || [],
    preview: publicProviderProjection(owner, identity,
      {...data, listingSuspended: false, publicationState: "published"})};
}

function createProviderWorkspace(getDb, error, serverTime, now = Date.now) {
  const directory = createDirectory({db: getDb, error, clock: now});
  const entitlementAvailable = (rights, flags, uid) => !!listing(rights, now()) &&
    sandboxVisible(rights, flags, uid, uid);
  function uid(request) {
    if (!request.auth?.uid) throw error("unauthenticated", "Sign in required.");
    return request.auth.uid;
  }
  const invalid = () => { throw error("invalid-argument", "Invalid workspace input."); };
  const enabled = (flag) => serviceFeature(flag, "providerOnboarding") &&
    serviceFeature(flag, "catalogue");
  const unavailable = () => { throw error("permission-denied", "Services onboarding is disabled."); };
  const ensureOwner = (identity, profile, owner, readOnly = false) => {
    if (!eligibleProvider(identity) || profile?.providerId !== owner ||
        (!readOnly && profile.publicationState === "suspended")) {
      throw error("permission-denied", "Services account required.");
    }
  };
  // Both owner edits and billing events derive visibility from current server data.
  // Keep the owner's choice separate from a temporary loss of listing rights.
  function listingState(owner, identity, profile, flag, rights, bill) {
    if (profile.publicationState === "suspended") return "suspended";
    if (profile.publicationState === "changes_requested") return "changes_requested";
    if (!["draft", "pending", "published"].includes(profile.publicationState)) return "draft";
    if (profile.ownerHidden === true || profile.listingSuspended === true || bill?.suspended === true ||
        !eligibleProvider(identity) || profile.providerId !== owner ||
        profile.onboardingComplete !== true || completion(profile).length ||
        !entitlementAvailable(rights, flag, owner)) return "draft";
    return "published";
  }
  async function reconcile(owner) {
    const db = getDb();
    return db.runTransaction(async (tx) => {
      const ref = db.collection(PRIVATE).doc(owner);
      const [user, account, flag, rights, bill] = await tx.getAll(db.doc("users/" + owner),
        ref, db.doc(FLAG), db.doc("service_provider_entitlements/" + owner),
        db.doc("service_provider_billing/" + owner));
      if (!account.exists || account.get("providerId") !== owner) return false;
      if (!eligibleProvider(user.data()) && account.get("publicationState") !== "published") return false;
      const state = listingState(owner, user.data(), account.data(), flag, rights.data(), bill.data());
      if (state === account.get("publicationState")) return false;
      tx.update(ref, {publicationState: state});
      return true;
    });
  }
  async function publication(db, owner, identity, profile, flag, rights, bill) {
    const entitled = entitlementAvailable(rights, flag, owner) && bill?.suspended !== true;
    const missing = completion(profile);
    const review = profile.publicationState;
    const note = review === "changes_requested" ? profile.moderatorNote || "" : "";
    const expired = !entitled && [rights?.listingExpiresAt, bill?.coverage?.endAt, bill?.grant?.endsAt]
      .some((end) => ms(end) <= now());
    let status = "inactive";
    if (review === "suspended" || profile.listingSuspended === true || bill?.suspended === true) status = "suspended";
    else if (review === "changes_requested") status = review;
    else if (profile.onboardingComplete !== true || missing.length) status = "incomplete";
    else if (!entitled && (bill?.status === "pending" || ms(rights?.listingStartsAt) > now())) status = "payment_pending";
    else if (expired) status = "expired";
    else if (profile.ownerHidden === true) status = "hidden";
    else if (entitled && review === "published" && serviceFeature(flag, "publicDirectory") &&
        await directory.visibleProfile(db, owner, now(), owner)) status = "published";
    return {...snapshot(profile, identity, owner), publication: {status, entitled, missing, note,
      canShow: entitled && ["hidden", "changes_requested"].includes(status) &&
        !missing.length && profile.onboardingComplete === true,
      // Existing mobile builds use this key to re-enable an explicitly hidden listing.
      canRequestReview: entitled && ["hidden", "changes_requested"].includes(status) &&
        !missing.length && profile.onboardingComplete === true,
      directoryVisible: status === "published"}};
  }
  async function availability() {
    return {enabled: enabled(await getDb().doc(FLAG).get())};
  }
  async function begin(request) {
    const owner = uid(request);
    if (!request.auth.token?.email || request.auth.token.firebase?.sign_in_provider === "anonymous") {
      throw error("failed-precondition", "An email identity is required.");
    }
    const db = getDb();
    const identity = db.doc("users/" + owner);
    const pending = db.doc("pending_registrations/" + owner);
    const account = db.collection(PRIVATE).doc(owner);
    return db.runTransaction(async (tx) => {
      const [user, draft, existing, flag] = await tx.getAll(identity, pending, account, db.doc(FLAG));
      if (!enabled(flag)) unavailable();
      if (eligibleProvider(user.data()) && existing.get("providerId") === owner) return {created: false};
      if (user.exists || existing.exists || draft.get("registrationFormComplete") === true) {
        throw error("already-exists", "Use a separate account for Services.");
      }
      const consent = request.data?.terms;
      if (consent?.version !== TERMS_VERSION || !TERMS_LANGUAGES.includes(consent.language)) {
        throw error("failed-precondition", "Accept the current Terms and Conditions.",
          {missing: ["termsAndConditions"]});
      }
      tx.create(identity, {uid: owner, role: ROLE, active: true, createdAt: serverTime()});
      tx.create(account, {providerId: owner, providerType: "individual_specialist",
        publicationState: "draft", displayName: "", searchName: "", bio: "", serviceIds: [],
        selections: [], step: 0, revision: 0, updatedAt: serverTime(),
        termsAcceptance: {version: TERMS_VERSION, language: consent.language, acceptedAt: serverTime()}});
      if (draft.exists) tx.delete(pending);
      return {created: true};
    });
  }
  async function get(request) {
    const owner = uid(request);
    const db = getDb();
    // Also reconcile existing accounts and recover missed entitlement events.
    await reconcile(owner);
    const [user, account, flag, rights, bill] = await db.getAll(db.doc("users/" + owner),
      db.collection(PRIVATE).doc(owner), db.doc(FLAG), db.doc("service_provider_entitlements/" + owner),
      db.doc("service_provider_billing/" + owner));
    if (!enabled(flag)) unavailable();
    ensureOwner(user.data(), account.data(), owner, true);
    return publication(db, owner, user.data(), account.data(), flag, rights.data(), bill.data());
  }
  async function save(request) {
    const owner = uid(request);
    // Older mobile clients use request_review for restoring a hidden listing.
    const input = request.data?.action === "request_review" ?
      {...request.data, action: "show"} : request.data;
    if (!input || typeof input !== "object" || Array.isArray(input) ||
        Object.keys(input).some((key) =>
          !["fields", "serviceIds", "step", "revision", "action", "preferredPlanId"].includes(key)) ||
        !Number.isSafeInteger(input.revision) || input.revision < 0 ||
        (input.step != null && (!Number.isInteger(input.step) || input.step < 0 || input.step > 6)) ||
        (input.action != null && !["complete", "show", "hide"].includes(input.action)) ||
        ("preferredPlanId" in input && !PLAN_IDS.includes(input.preferredPlanId))) invalid();
    const patch = sanitizeFields(input.fields ?? {}, invalid);
    const requested = input.serviceIds;
    // A Firestore document/transaction size guard, independent of plan or category.
    if (requested != null && (!Array.isArray(requested) || requested.length > 1500 ||
        !requested.every(validId))) invalid();
    const db = getDb();
    const saved = await db.runTransaction(async (tx) => {
      const [user, document, flag, rights, bill] = await tx.getAll(db.doc("users/" + owner),
        db.collection(PRIVATE).doc(owner), db.doc(FLAG), db.doc("service_provider_entitlements/" + owner),
        db.doc("service_provider_billing/" + owner));
      if (!enabled(flag)) unavailable();
      const identity = user.data();
      const before = document.data();
      ensureOwner(identity, before, owner);

      if (input.revision !== (before.revision ?? 0)) {
        throw error("aborted", "This profile changed. Reload it before saving.");
      }
      const next = {...before, ...patch, revision: input.revision + 1,
        ...("preferredPlanId" in input ? {preferredPlanId: input.preferredPlanId} : {}),
        ...(input.step != null ? {step: input.step} : {})};
      next.searchName = normalize(next.displayName || "");
      if (requested != null) {
        const ids = [...new Set(requested)];
        const saved = new Map((before.selections || []).map((selection) => [selection.id, selection]));
        const additions = ids.filter((id) => !saved.has(id));
        for (let start = 0; start < additions.length; start += 100) {
          const docs = await tx.getAll(...additions.slice(start, start + 100)
            .map((id) => db.collection(COLLECTION).doc(id)));
          for (const doc of docs) {
            const item = doc.data();
            if (!item?.active || ["category", "subcategory"].includes(item.type)) {
              throw error("invalid-argument", "A selected catalogue service is unavailable.", {serviceId: doc.id});
            }
            saved.set(doc.id, {id: doc.id, name: item.name, rootId: item.rootId, parentId: item.parentId,
              ...(item.officialCode ? {code: item.officialCode} : {})});
          }
        }
        next.serviceIds = ids;
        next.selections = ids.map((id) => saved.get(id));
      }
      if (input.action === "complete" || input.action === "show") {
        const missing = completion(next, {forListing: input.action === "show"});
        if (missing.length) {
          throw error("failed-precondition", "Complete the profile first.", {missing});
        }
        if (input.action === "show" && (next.listingSuspended === true || bill.get("suspended") === true)) {
          throw error("failed-precondition", "Publication is suspended.");
        }
        if (input.action === "show" && !entitlementAvailable(rights.data(), flag, owner)) {
          throw error("failed-precondition", "Active Services entitlement required.", {missing: ["activeEntitlement"]});
        }

        if (input.action === "show" && next.onboardingComplete !== true) {
          throw error("failed-precondition", "Complete onboarding first.");
        }
      }
      if (input.action === "complete") next.onboardingComplete = true;
      if (input.action === "hide") next.ownerHidden = true;
      if (input.action === "show") {
        next.ownerHidden = false;
        if (next.publicationState === "changes_requested") {
          next.publicationState = "draft";
          next.moderatorNote = "";
        }
      }
      next.publicationState = listingState(owner, identity, next, flag, rights.data(), bill.data());
      next.updatedAt = serverTime();
      tx.set(document.ref, next);
      return {next, identity, flag, rights: rights.data(), bill: bill.data()};
    });
    return publication(db, owner, saved.identity, saved.next, saved.flag, saved.rights, saved.bill);
  }
  return {availability, begin, get, save, reconcile};
}
module.exports = {createProviderWorkspace, completion, email, telephone};
