"use strict";

const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const test = require("node:test");
const {getApp, deleteApp, initializeApp} = require("firebase-admin/app");
const {getFirestore} = require("firebase-admin/firestore");
const firebase = require("firebase/compat/app");
require("firebase/compat/firestore");
const {ref, uploadBytes, getMetadata, deleteObject, listAll} = require("firebase/storage");
const {initializeTestEnvironment, assertFails, assertSucceeds} =
  require("@firebase/rules-unit-testing");
const {publicProviderProjection, syncProviderProjection} = require("../service_provider_profiles");
const {publicProfile, workerDiscovery} = require("../profile_projections");
const {resolveEmployerEntitlements} = require("../employer_entitlements");

const projectId = "demo-stroyka-services";
const providerId = "provider-a";
const provider = {role: "service_provider", profileComplete: true, active: true};
const draft = {providerId, providerType: "independent_adviser", displayName: "Provider A",
  bio: "Independent adviser.", publicationState: "draft", serviceIds: ["admin_support"]};
const published = {...draft, publicationState: "published"};
const rules = (name) => fs.readFileSync(path.join(__dirname, "../..", name), "utf8");

test("provider projection does not inherit employment data, references, or verification", () => {
  const projected = publicProviderProjection(providerId, {...provider,
    email: "private@example.invalid", phone: "private", billing: {planId: "pro"}},
  {...published, entitlementRef: "private/entitlement", reviewSummaryRef: "private/review",
    rating: 5, verifiedProfessional: true, street: "2 Example Street",
    serviceIds: ["admin_support", "admin_support", "bad/id", 7],
    location: {countryCode: "GB", townCity: "Manchester", postcodeOutward: "M1",
      postcode: "M1 1AA", street: "2 Example Street", lat: 53, lng: -2}});
  assert.deepEqual(projected, {...published, location: {countryCode: "GB",
    townCity: "Manchester", postcodeOutward: "M1"}});
  assert.equal(publicProviderProjection(providerId, provider, draft), null);
  const consent = publicProviderProjection(providerId, provider, {...published,
    professionalInfo: "Independent adviser", publishProfessionalInfo: true,
    vatNumber: "PRIVATE", professionalInsurance: "PRIVATE", licenceNumber: "PRIVATE"});
  assert.equal(consent.professionalInfo, "Independent adviser");
  assert.equal(consent.vatNumber, undefined);
  assert.equal(consent.professionalInsurance, undefined);
  assert.equal(consent.licenceNumber, undefined);
  const privateAddress = {...published, address: "1 Test Street", townCity: "Manchester", postcode: "M1 1AA"};
  assert.equal(publicProviderProjection(providerId, provider, privateAddress).contacts, undefined);
  assert.equal(publicProviderProjection(providerId, provider, {...privateAddress, publishAddress: true}).contacts.businessAddress,
    "1 Test Street, Manchester, M1 1AA, United Kingdom");
  assert.equal(publicProviderProjection(providerId, provider,
    {...published, providerId: "someone-else"}), null);
  assert.equal(publicProviderProjection(providerId, {...provider, moderationHold: true},
    published), null);
  assert.equal(publicProviderProjection(providerId, {role: "employer"}, published), null);
  assert.equal(publicProfile(providerId, provider), null);
  assert.equal(workerDiscovery(providerId, provider), null);
  assert.equal(resolveEmployerEntitlements({...provider,
    billing: {planId: "pro", subscriptionStatus: "active"}}).canUseCandidateSearch, false);
});

test("Firestore and callable rules keep provider accounts out of employment", {
  skip: !process.env.FIRESTORE_EMULATOR_HOST,
}, async () => {
  const env = await initializeTestEnvironment({projectId, firestore: {rules: rules("firestore.rules")}});
  const oldConfig = process.env.FIREBASE_CONFIG;
  process.env.FIREBASE_CONFIG = JSON.stringify({projectId});
  const app = initializeApp({projectId}, "services-foundation");
  const functions = require("../index");
  const db = env.authenticatedContext(providerId).firestore();
  const other = env.authenticatedContext("provider-b").firestore();
  const fresh = env.authenticatedContext("fresh").firestore();
  const employee = env.authenticatedContext("worker").firestore();
  const employer = env.authenticatedContext("employer").firestore();
  const moderator = env.authenticatedContext("moderator").firestore();
  const anon = env.unauthenticatedContext().firestore();
  const clock = firebase.firestore.FieldValue.serverTimestamp;
  const server = getFirestore(app);
  try {
    await Promise.all([
      server.doc("users/" + providerId).set(provider),
      server.doc("users/provider-b").set({...provider, profileComplete: false}),
      server.doc("users/worker").set({role: "worker", profileComplete: true}),
      server.doc("users/moderator").set({role: "admin", profileComplete: true}),
      server.doc("users/employer").set({role: "employer", profileComplete: true,
        billing: {planId: "growth", subscriptionStatus: "active"}}),
      server.doc("service_provider_accounts/" + providerId).set(draft),
      server.doc("service_provider_accounts/provider-b").set({...draft, providerId: "provider-b"}),
      server.doc("jobs/legacy-vacancy").set({ownerId: providerId, status: "active",
        moderationStatus: "approved", positions: 2}),
      server.doc("jobs/employer-vacancy").set({ownerId: "employer", status: "active",
        moderationStatus: "approved", positions: 2}),
      server.doc("applications/legacy-app").set({workerId: providerId,
        members: [providerId], jobId: "legacy-vacancy", status: "pending"}),
      server.doc("teams/legacy-team").set({ownerId: providerId, members: [providerId]}),
      server.doc("worker_review_requests/legacy-review").set({workerId: providerId,
        employerId: "employer"}),
      server.doc("worker_discovery/worker").set({workerId: "worker", discoveryVisible: true}),
      server.doc("service_provider_entitlements/" + providerId).set({active: false}),
      server.doc("service_provider_review_summaries/" + providerId).set({count: 0}),
    ]);
    const employmentCall = (name, data = {}) =>
      functions[name].run({auth: {uid: providerId}, data});
    await assert.rejects(employmentCall("getEmployerEntitlements"), {code: "permission-denied"});
    await assert.rejects(employmentCall("getWebCompatibleImage",
      {url: "https://firebasestorage.googleapis.com/v0/b/sample.appspot.com/o/job_photos%2Fimage.heic"}),
    {code: "permission-denied"});
    await assert.rejects(employmentCall("resolveTeamWorker",
      {teamId: "legacy-team", query: "sample"}), {code: "permission-denied"});
    await assert.rejects(employmentCall("getEmployerReviewRequest",
      {requestId: "legacy-review"}), {code: "permission-denied"});
    await assert.rejects(employmentCall("submitVacancyEditReview",
      {jobId: "legacy-vacancy", proposedChanges: {description: "Updated"}}),
    {code: "permission-denied"});
    const accountCall = (uid, name, data = {}) => functions[name].run({auth: {uid}, data});
    const link = async (source, target) => {
      const session = await accountCall(source, "createAccountLinkSession");
      const data = {sessionToken: session.sessionToken};
      assert.deepEqual(await accountCall(target, "redeemAccountLinkSession", data), {linked: true});
      await assert.rejects(accountCall(target, "redeemAccountLinkSession", data),
        {code: "failed-precondition"});
    };
    await link("worker", providerId);
    await link(providerId, "provider-b");
    await link(providerId, "employer");
    const {accounts} = await accountCall(providerId, "listLinkedAccounts");
    assert.deepEqual(accounts.map(({uid}) => uid).sort(),
      ["employer", providerId, "provider-b", "worker"].sort());
    assert.equal(accounts.find(({uid}) => uid === providerId).displayName, draft.displayName);
    await assert.rejects(accountCall("moderator", "createAccountLinkSession"),
      {code: "permission-denied"});
    await server.doc("users/other-provider").set(provider);
    await assert.rejects(accountCall(providerId, "createLinkedAccountSwitchToken",
      {targetUid: "other-provider"}), {code: "permission-denied"});
    await server.doc("users/other-provider").update({suspended: true});
    await assert.rejects(accountCall("other-provider", "createAccountLinkSession"),
      {code: "failed-precondition"});

    const account = db.doc("service_provider_accounts/" + providerId);
    const user = db.doc("users/" + providerId);
    await assertSucceeds(user.get());
    await assertSucceeds(account.get());
    await assertFails(anon.doc(account.path).get());
    await assertFails(other.doc(account.path).get());
    await assertFails(other.doc(account.path).update({bio: "Changed", updatedAt: clock()}));
    await assertFails(employee.doc(account.path).get());
    await assertFails(fresh.doc("users/fresh").set({role: "service_provider"}));
    await assertFails(moderator.doc("users/new-provider").set({role: "service_provider"}));
    await assertFails(moderator.doc("users/worker").update({role: "service_provider"}));
    await assertFails(moderator.doc(user.path).update({role: "employer"}));
    await assertFails(moderator.doc(user.path).delete());
    await assertFails(fresh.doc("pending_registrations/fresh").set({role: "service_provider"}));
    await assertSucceeds(fresh.doc("pending_registrations/fresh").set({role: "worker"}));
    await assertFails(other.doc("users/provider-b").delete());
    await assertFails(other.doc("users/provider-b").update({role: "employer"}));
    await assertFails(employee.doc("users/worker").update({role: "service_provider"}));
    for (const role of ["worker", "employer", "admin"]) {
      await assertFails(user.update({role}));
    }
    for (const value of [{publicationState: "published"}, {rating: 5}, {moderationHold: false},
      {entitlementRef: "somewhere"}, {reviewSummaryRef: "another"}, {bio: "x".repeat(1201)}]) {
      await assertFails(account.update({...value, updatedAt: clock()}));
    }
    await assertSucceeds(account.update({displayName: "Provider revised", updatedAt: clock()}));
    await assertFails(account.delete());
    for (const name of ["service_provider_entitlements", "service_provider_review_summaries"]) {
      await assertFails(db.doc(name + "/" + providerId).get());
      await assertFails(db.doc(name + "/" + providerId).set({active: true}));
    }

    await assertFails(db.doc("jobs/new").set({ownerId: providerId}));
    await assertFails(db.doc("applications/new").set({workerId: providerId,
      applicantId: providerId, employerId: "employer", jobId: "employer-vacancy",
      members: [providerId], type: "single", status: "pending"}));
    await assertFails(db.doc("applications/legacy-app").update({status: "offer_accepted"}));
    await assertFails(db.doc("teams/legacy-team").get());
    await assertFails(db.doc("teams/new").set({createdBy: providerId}));
    await assertFails(db.doc("chats/new").set({workerId: providerId}));
    await assertFails(db.doc("worker_discovery/worker").get());
    await assertFails(db.doc("employer_talent_pools/" + providerId + "/workers/worker")
      .set({workerId: "worker", savedAt: clock()}));
    await assertFails(db.doc("sites/new").set({employerContextId: providerId}));
    await assertFails(db.doc("site_events/new").set({employerContextId: providerId}));
    await assertFails(db.doc("payment_requests/new").set({employerId: providerId, status: "pending"}));
    await assertFails(db.doc("unread_counters/admin").set({count: 1}));
    await assertSucceeds(moderator.doc("unread_counters/admin").set({count: 1}));
    await assertSucceeds(employee.doc("jobs/employer-vacancy").get());
    await assertSucceeds(employer.doc("worker_discovery/worker").get());
    await assertSucceeds(employer.doc("jobs/employer-draft").set({ownerId: "employer"}));

    const publicPath = "service_provider_public_profiles/" + providerId;
    await syncProviderProjection(server, providerId);
    assert.equal((await server.doc(publicPath).get()).exists, false);
    await server.doc(account.path).update({publicationState: "published"});
    await syncProviderProjection(server, providerId);
    await assertFails(employee.doc(publicPath).get());
    await assertFails(db.doc(publicPath).set(published));
    await server.doc("feature_flags/stroyka_services").set({publicDirectoryEnabled: true});
    await assertFails(employee.doc(publicPath).get());
    const snapshot = await assertSucceeds(db.doc(publicPath).get());
    assert.equal(snapshot.data().displayName, "Provider revised");
    await assertFails(anon.doc(publicPath).get());
    await assertFails(employee.collection("service_provider_public_profiles").get());
    await server.doc(user.path).update({moderationHold: true});
    await assertFails(employee.doc(publicPath).get());
    await assertFails(account.get());
    await syncProviderProjection(server, providerId);
    assert.equal((await server.doc(publicPath).get()).exists, false);
  } finally {
    await env.clearFirestore();
    await env.cleanup();
    await deleteApp(app);
    await deleteApp(getApp());
    if (oldConfig == null) delete process.env.FIREBASE_CONFIG;
    else process.env.FIREBASE_CONFIG = oldConfig;
  }
});

test("Storage drafts are owner-only and do not inherit legacy media access", {
  skip: !process.env.FIRESTORE_EMULATOR_HOST || !process.env.FIREBASE_STORAGE_EMULATOR_HOST,
}, async () => {
  const env = await initializeTestEnvironment({projectId,
    firestore: {rules: rules("firestore.rules")}, storage: {rules: rules("storage.rules")}});
  const bucket = "gs://" + projectId + ".appspot.com";
  const ownerContext = env.authenticatedContext(providerId);
  const owner = ownerContext.storage(bucket);
  const worker = env.authenticatedContext("worker").storage(bucket);
  const other = env.authenticatedContext("provider-b").storage(bucket);
  const anonymous = env.unauthenticatedContext().storage(bucket);
  const logo = "service_provider_drafts/" + providerId + "/logo/logo";
  const privateItem = "service_provider_private_media/" + providerId + "/media-id";
  const bytes = Uint8Array.of(137, 80, 78, 71);
  const image = {contentType: "image/png"};
  const server = (action) => env.withSecurityRulesDisabled((ctx) => action(ctx.firestore()));
  try {
    await server(async (db) => {
      await db.doc("users/" + providerId).set(provider);
      await db.doc("users/provider-b").set(provider);
      await db.doc("users/worker").set({role: "worker"});
      await db.doc("service_provider_accounts/" + providerId).set(draft);
    });
    await assertFails(uploadBytes(ref(owner, logo), bytes, {contentType: "text/plain"}));
    await assertFails(uploadBytes(ref(owner, logo + "-extra"), bytes, image));
    await assertFails(uploadBytes(ref(owner, logo), new Uint8Array(5 * 1024 * 1024 + 1), image));
    await assertFails(uploadBytes(ref(other, logo), bytes, image));
    await assertFails(uploadBytes(ref(worker, logo), bytes, image));
    await assertSucceeds(uploadBytes(ref(owner, logo), bytes, image));
    await assertSucceeds(getMetadata(ref(owner, logo)));
    await assertFails(getMetadata(ref(worker, logo)));
    await assertFails(getMetadata(ref(other, logo)));
    await assertFails(getMetadata(ref(anonymous, logo)));
    await assertFails(listAll(ref(owner, "service_provider_drafts/" + providerId)));
    await assertFails(uploadBytes(ref(owner, "job_photos/forbidden.png"), bytes, image));
    const legacy = "job_photos/legacy.png";
    await assertSucceeds(uploadBytes(ref(worker, legacy), bytes, image));
    await assertSucceeds(getMetadata(ref(worker, legacy)));
    await assertFails(getMetadata(ref(owner, legacy)));
    await assertFails(uploadBytes(ref(owner, privateItem), bytes, image));
    await env.withSecurityRulesDisabled((ctx) =>
      uploadBytes(ref(ctx.storage(bucket), privateItem), bytes, image));
    await assertFails(getMetadata(ref(owner, privateItem)));
    const item = "service_provider_media/" + providerId + "/items/media-id";
    await server((db) => db.doc(item).set({kind: "cover"}));
    await assertSucceeds(getMetadata(ref(owner, privateItem)));
    await assertFails(getMetadata(ref(other, privateItem)));
    await assertFails(getMetadata(ref(anonymous, privateItem)));
    await assertFails(listAll(ref(owner, "service_provider_private_media/" + providerId)));
    await assertFails(deleteObject(ref(owner, privateItem)));
    await server((db) => db.doc("service_provider_accounts/" + providerId)
      .update({publicationState: "published"}));
    await assertFails(deleteObject(ref(owner, logo)));
    await assertFails(getMetadata(ref(owner, logo)));
    await server((db) => db.doc("users/" + providerId).update({moderationHold: true}));
    await assertFails(getMetadata(ref(owner, privateItem)));
  } finally {
    await env.clearStorage();
    await env.clearFirestore();
    await env.cleanup();
  }
});
