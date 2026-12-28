"use strict";

const assert = require("node:assert/strict");
const fs = require("node:fs");
const test = require("node:test");
const jpeg = require("jpeg-js");
const {initializeApp, deleteApp} = require("firebase-admin/app");
const {getFirestore, Timestamp, FieldValue} = require("firebase-admin/firestore");
const {getStorage} = require("firebase-admin/storage");
const {initializeTestEnvironment, assertFails} = require("@firebase/rules-unit-testing");
const {createServiceAdmin} = require("../service_admin");
const {createServiceAdminMedia} = require("../service_admin_media");
const {createProviderWorkspace} = require("../service_provider_workspace");
const {createProviderMedia} = require("../service_provider_media");
const {createDirectory} = require("../service_directory");
const {createServiceBilling} = require("../service_billing");
const {createServiceReviews} = require("../service_reviews");
const {createProviderStats} = require("../service_provider_stats");
const {createTaxonomyHandlers} = require("../service_taxonomy_api");
const {load, importSeed} = require("../service_taxonomy_seed");

test("Services integration: register, curate, publish, review, change entitlement and expire", {
  skip: !process.env.FIRESTORE_EMULATOR_HOST,
}, async () => {
  const projectId = "demo-stroyka-services";
  const storageBucket = projectId + ".appspot.com";
  const app = initializeApp({projectId, storageBucket}, "services-admin");
  const db = getFirestore(app);
  const env = await initializeTestEnvironment({projectId,
    firestore: {rules: fs.readFileSync("firestore.rules", "utf8")},
    ...(process.env.FIREBASE_STORAGE_EMULATOR_HOST ? {storage: {rules: fs.readFileSync("storage.rules", "utf8")}} : {}),
  });
  let time = Date.parse("2026-12-11T12:00:00Z");
  const now = () => time;
  const day = 86400000;
  const opts = {db: () => db, error: (code, message) => Object.assign(new Error(message), {code}),
    active: (person) => !!person && person.active !== false, now, stamp: Timestamp.fromMillis};
  const bucket = () => getStorage(app).bucket();
  const admin = createServiceAdmin(opts);
  const workspace = createProviderWorkspace(opts.db, opts.error, () => opts.stamp(now()), now);
  const providerMedia = createProviderMedia(opts.db, bucket, opts.error, () => opts.stamp(now()));
  const moderatorMedia = createServiceAdminMedia({...opts, bucket});
  const directory = createDirectory({...opts, bucket, clock: now, timestamp: opts.stamp});
  const billing = createServiceBilling({...opts, api: () => { throw Error("Unexpected external payment"); }});
  const stats = createProviderStats({...opts, directory, increment: FieldValue.increment, timestamp: opts.stamp});
  const reviews = createServiceReviews({...opts, identityEmail: async () => "owner@example.test", notify: async () => {}});
  const notices = [];
  const taxonomy = createTaxonomyHandlers(opts.db, opts.error, Timestamp.fromDate, () => new Date(now()),
    async (_tx, owner, id, status) => notices.push({owner, id, status}));
  const call = (handler, who, data = {}) => handler({data, auth: {uid: who, token: {email: `${who}@example.test`, email_verified: true}}});
  const all = load();
  const serviceIds = ["self_assessment", "cis_tax_refunds", "annual_accounts_preparation", "ipaf_3a", "immigration_advice"];
  const seed = new Set(serviceIds);
  for (const entry of all.filter((entry) => seed.has(entry.id))) {
    seed.add(entry.rootId);
    seed.add(entry.parentId);
  }
  const search = (serviceId, actor = "worker") => call(directory.search, actor, {mode: "online", serviceId});
  try {
    await env.clearFirestore();
    for (const [id, role, active] of [["admin", "admin", true], ["held", "admin", false],
      ["worker", "worker", true], ["employer", "employer", true]]) {
      await db.doc("users/" + id).set({role, active});
    }
    await db.doc("feature_flags/stroyka_services").set({catalogueEnabled: true, catalogueProposalsEnabled: true,
      providerOnboardingEnabled: true, publicDirectoryEnabled: true});
    await importSeed(db, all.filter((item) => seed.has(item.id)), true);
    await assert.rejects(call(admin.read, "worker", {view: "overview"}), {code: "permission-denied"});
    await assert.rejects(call(admin.read, "held", {view: "overview"}), {code: "permission-denied"});
    await call(workspace.begin, "owner", {terms: {version: "2026-05-20", language: "en"}});
    let state = await call(workspace.save, "owner", {revision: 0, serviceIds: [serviceIds[0]]});
    for (const service of serviceIds.slice(1)) {
      state = await call(workspace.save, "owner", {revision: state.revision,
        serviceIds: [...state.selections.map((row) => row.id), service]});
    }
    assert.deepEqual(state.selections.map((row) => row.id), serviceIds);
    const entry = all.find((item) => item.id === serviceIds[0]);
    const proposal = await call(taxonomy.propose, "owner", {categoryId: entry.parentId, name: "Quarterly filing support"});
    await call(taxonomy.review, "admin", {requestId: proposal.id, status: "clarification", reason: "Please confirm the scope."});
    assert.equal((await call(taxonomy.ownerRequests, "owner")).items[0].status, "clarification");
    await assert.rejects(call(taxonomy.ownerRequests, "worker", {requestId: proposal.id, reply: "Not mine"}), {code: "permission-denied"});
    await call(taxonomy.ownerRequests, "owner", {requestId: proposal.id, reply: "Quarterly submissions only."});
    const added = {...entry, aliases: [], id: "quarterly_filing_support", name: "Quarterly filing support"};
    await call(taxonomy.review, "admin", {requestId: proposal.id, status: "approved", entry: added});
    assert.deepEqual(notices.map((notice) => notice.status), ["clarification", "approved"]);
    await assert.rejects(call(taxonomy.put, "held", {createOnly: true, entry: added}), {code: "permission-denied"});
    state = await call(workspace.save, "owner", {revision: state.revision, serviceIds: [...serviceIds, added.id],
      fields: {displayName: "Example Services", bio: "Tax, training and advisory services", telephone: "01611234567",
        online: true, publishTelephone: true, address: "Unpublished private address"}, action: "complete"});
    assert.equal(state.publication.status, "inactive");
    assert.equal(state.publication.directoryVisible, false);
    await call(billing.changeAdmin, "admin", {type: "grant", providerId: "owner", kind: "testing", planId: "service_professional",
      startsAt: now(), endsAt: now() + day, reason: "Local end-to-end verification"});
    await workspace.reconcile("owner");
    state = await call(workspace.get, "owner");
    assert.equal(state.publication.status, "published");
    const readProviders = (query) => call(admin.read, "admin", {view: "providers", query});
    const [row] = (await readProviders("EXAMPLE")).items;
    assert.equal(row.selected.length, 6);
    assert.equal(row.profile.address, undefined);
    const action = (action, id = "owner", extra) => call(admin.act, "admin", {action, id, reason: "Reviewed case", ...extra});
    await assert.rejects(action("requestChanges", "owner", {revision: state.revision}), {code: "invalid-argument"});
    await assert.rejects(action("publish", "owner", {revision: state.revision}), {code: "invalid-argument"});
    await call(workspace.save, "owner", {revision: state.revision, fields: {bio: "Tax, training and advisory services online"}});
    await directory.sync("owner");
    assert.equal((await call(workspace.get, "owner")).publication.status, "published");
    const overview = (await call(admin.read, "admin", {view: "overview"})).totals;
    assert.equal(overview.professional, 1);
    assert.equal(overview.subscriptions, 0);
    assert.equal(overview.catalogue, 6);
    const planPatch = {type: "features", planId: "service_professional", reason: "Future contract test",
      features: {listing: true, gallery: true, statistics: false, sponsored: false}};
    await call(billing.changeAdmin, "admin", planPatch);
    assert.equal((await call(admin.read, "admin", {view: "plans"})).items[1].features.statistics, false);
    assert.equal((await db.doc("service_provider_entitlements/owner").get()).get("statistics"), true);
    await assert.rejects(call(billing.changeAdmin, "admin", {...planPatch, planId: "service_basic"}), {code: "invalid-argument"});
    assert.equal((await search(added.id, "employer")).items[0].providerId, "owner");
    const [request] = (await call(admin.read, "admin", {view: "requests", state: "approved"})).items;
    assert.equal(request.providerName, "Example Services");
    assert.equal(request.categoryName, all.find((item) => item.id === entry.parentId).name);
    assert.equal((await search("immigration_advice")).items.length, 0);
    await action("authorizeService", "owner", {serviceId: "immigration_advice", endsAt: now() + day});
    assert.equal((await search("immigration_advice")).items.length, 1);
    await action("revokeService", "owner", {serviceId: "immigration_advice"});
    assert.equal((await search("immigration_advice")).items.length, 0);
    if (process.env.FIREBASE_STORAGE_EMULATOR_HOST) {
      const bytes = jpeg.encode({width: 8, height: 8, data: Buffer.alloc(256, 255)}).data;
      const {id} = await call(providerMedia.add, "owner", {kind: "logo", publicPhoto: true, jpegBase64: bytes.toString("base64")});
      const auto = (await call(directory.profile, "worker", {providerId:"owner"})).media.logo;
      assert.ok(auto && auto !== id);
      assert.ok((await call(directory.image, "worker", {providerId:"owner", id:auto})).jpegBase64);
      const file = await call(providerMedia.add, "owner", {kind:"document", publicPhoto:true, jpegBase64:bytes.toString("base64")});
      await assert.rejects(call(directory.image, "worker", {providerId:"owner", id:file.id}), {code:"not-found"});
      await assert.rejects(call(moderatorMedia, "worker", {action: "preview", providerId: "owner", id}),
        {code: "permission-denied"});
      assert.ok((await call(moderatorMedia, "admin", {action: "preview", providerId: "owner", id})).jpegBase64);
      await call(moderatorMedia, "admin", {action: "publish", providerId: "owner", ids: [id], reason: "Approved logo"});
      const publicId = (await call(directory.profile, "worker", {providerId: "owner"})).media.logo;
      assert.ok(publicId && publicId !== id);
      assert.ok((await call(directory.image, "worker", {providerId: "owner", id: publicId})).jpegBase64);
      await call(providerMedia.remove, "owner", {id});
      await assert.rejects(call(directory.image, "worker", {providerId: "owner", id: publicId}), {code: "not-found"});
    }
    const publicProfile = () => call((req) => directory.profile(req, stats.record), "worker", {providerId: "owner"});
    assert.equal((await publicProfile()).reviewCount, 0);
    await call(stats.interaction, "worker", {providerId: "owner", action: "telephone"});
    await call(stats.interaction, "worker", {providerId: "owner", action: "telephone"});
    assert.equal((await call(stats.dashboard, "owner", {period: "7"})).counts.telephone, 1);
    const own = () => call(reviews.mine, "worker", {providerId: "owner"});
    const links = ["worker", "owner"].map(id => db.doc("account_link_members/" + id));
    await Promise.all(links.map(ref => ref.set({groupId: "shared"})));
    assert.equal((await own()).relatedAccount, true);
    await assert.rejects(call(reviews.submit, "worker", {providerId: "owner", serviceId: added.id,
      rating: 4, text: "Professional service and advice", confirmed: true, noIncentive: true}),
      error => error.code === "permission-denied");
    await Promise.all(links.map(ref => ref.delete()));
    assert.equal((await own()).relatedAccount, false);
    const {reviewId} = await call(reviews.submit, "worker", {providerId: "owner", serviceId: added.id,
      confirmed: true, noIncentive: true, rating: 3, text: "Helpful support despite an appointment delay."});
    assert.ok(reviewId);
    assert.equal((await publicProfile()).reviewCount, 0);
    assert.equal((await call(admin.read, "admin", {view: "overview"})).totals.reviews, 1);
    const [pending] = (await call(reviews.queue, "admin", {filter: "pending"})).items;
    await call(reviews.moderate, "admin", {caseId: pending.caseId, revision: pending.revision, action: "approve"});
    assert.equal((await publicProfile()).rating, 3);
    assert.equal((await call(reviews.queue, "admin", {filter: "published"})).items[0].rating, 3);
    await call(reviews.report, "employer", {reviewId, subject: "review", reason: "other", note: "Please check this."});
    const [abuse] = (await call(reviews.queue, "admin", {filter: "reported"})).items;
    assert.equal(abuse.report, true);
    assert.equal((await call(reviews.queue, "admin", {filter: "pending"})).items.length, 0);
    await call(reviews.moderate, "admin", {caseId: abuse.caseId, revision: abuse.revision, action: "dismiss"});
    assert.equal((await publicProfile()).rating, 3);
    await call(directory.report, "employer", {providerId: "owner", reason: "contacts", note: "Please check hours."});
    const [complaint] = (await call(admin.read, "admin", {view: "reports", state: "pending"})).items;
    assert.equal(complaint.reporterId, undefined);
    await action("resolveReport", complaint.id);
    assert.equal((await call(admin.read, "admin", {view: "reports", state: "resolved"})).items[0].status, "resolved");
    await assertFails(env.authenticatedContext("owner").firestore().collection("service_admin_audit").get());
    await assertFails(env.authenticatedContext("worker").firestore().doc("users/owner/notifications/forged").set({
      type: "service_proposal_approved", targetType: "service_proposal"}));
    await action("suspendListing");
    assert.equal((await call(workspace.get, "owner")).publication.status, "suspended");
    await assert.rejects(publicProfile(), {code: "not-found"});
    await action("restoreListing");
    await call(billing.changeAdmin, "admin", {type: "grant", providerId: "owner", kind: "testing", planId: "service_basic",
      startsAt: now(), endsAt: now() + day, reason: "Basic acceptance"});
    assert.equal((await call(stats.dashboard, "owner")).enabled, false);
    assert.equal((await call(workspace.get, "owner")).publication.status, "published");
    await call(billing.changeAdmin, "admin", {type: "grant", providerId: "owner", kind: "testing", planId: "service_featured",
      startsAt: now(), endsAt: now() + day, reason: "Verify plan entitlement change"});
    assert.equal((await search(added.id)).items[0].sponsored, undefined);
    await action("suspendSponsored");
    assert.equal((await search(added.id)).items[0].sponsored, undefined);
    await call(taxonomy.put, "admin", {entry: {...entry, active: false, replacementId: added.id}, createOnly: false});
    assert.equal((await publicProfile()).services.filter((item) => item.id === added.id).length, 1);
    time += day + 1;
    assert.equal((await search(added.id)).items.length, 0);
    assert.ok((await db.doc("service_reviews/" + reviewId).get()).exists);
    assert.ok((await db.doc("service_provider_statistics/owner").get()).exists);
    assert.equal((await call(workspace.get, "owner")).selections.length, 6);
    assert.equal((await call(workspace.get, "owner")).publication.status, "expired");
    assert.ok((await db.collection("service_admin_audit").get()).size >= 8);
  } finally {
    await env.clearFirestore();
    await env.cleanup();
    await deleteApp(app);
  }
});
