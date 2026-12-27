"use strict";

const assert = require("node:assert/strict");
const fs = require("node:fs");
const test = require("node:test");
const jpeg = require("jpeg-js");
const {deleteApp, initializeApp} = require("firebase-admin/app");
const {getFirestore, FieldValue, Timestamp} = require("firebase-admin/firestore");
const firebase = require("firebase/compat/app");
require("firebase/compat/firestore");
const {initializeTestEnvironment, assertFails} = require("@firebase/rules-unit-testing");
const {createProviderWorkspace, completion} = require("../service_provider_workspace");
const {createProviderMedia, sanitizedImage, linkedProviderAvatar} = require("../service_provider_media");
const {createTaxonomyHandlers} = require("../service_taxonomy_api");

const error = (code, message, details) => Object.assign(new Error(message), {code, details});
const time = FieldValue.serverTimestamp;
const jpegBase64 = jpeg.encode({data: Buffer.alloc(4 * 8 * 8), width: 8, height: 8})
  .data.toString("base64");

test("linked provider avatar only reads its logo and returns a small thumbnail", async () => {
  const uid = "provider-test", id = "a".repeat(32);
  const db = {collection(name) { assert.equal(name, "service_provider_media"); return {
    doc(owner) { assert.equal(owner, uid); return {collection(items) {
      assert.equal(items, "items"); return {where(field, op, value) {
        assert.deepEqual([field, op, value], ["kind", "==", "logo"]);
        return {limit(n) { assert.equal(n, 1); return {get: async () => ({docs: [{id}]})}; }};
      }};
    }}; }
  }; }};
  const bucket = {file(path) { assert.equal(path, `service_provider_private_media/${uid}/${id}`); return {
    getMetadata: async () => [{contentType: "image/jpeg", size: 1024}],
    download: async () => [Buffer.from(jpegBase64, "base64")],
  }; }};
  const result = jpeg.decode(Buffer.from(await linkedProviderAvatar(db, bucket, uid), "base64"));
  assert.equal(result.width, 96);
  assert.equal(result.height, 96);
});

test("provider images must be decodable JPEG and are normalized", () => {
  assert.equal(sanitizedImage("data:image/jpeg;base64," + jpegBase64), null);
  assert.equal(sanitizedImage(Buffer.alloc(250, 255).toString("base64")), null);
  const reencoded = sanitizedImage(jpegBase64);
  assert.ok(reencoded);
  assert.equal(jpeg.decode(reencoded).width, 8);
});

test("private drafts never require contact visibility; any one valid public contact is enough", () => {
  const draft = {providerType: "sole_trader", serviceIds: ["demo_service"],
    displayName: "Example", bio: "Example service", online: true, telephone: "unfinished"};
  assert.deepEqual(completion(draft, {forListing: false}), []);
  assert.deepEqual(completion(draft), ["contact"]);
  assert.deepEqual(completion({...draft, publishTelephone: true}), ["contact", "telephone"]);
  for (const contact of [
    {publishTelephone: true, telephone: "0161 123 4567"},
    {publishEmail: true, businessEmail: "office@example.test"},
    {publishWebsite: true, website: "https://example.test"},
  ]) assert.deepEqual(completion({...draft, ...contact}), []);
});

test("provider registration, cumulative drafts, safe contacts and media ownership", {
  skip: !process.env.FIRESTORE_EMULATOR_HOST,
}, async () => {
  const projectId = "demo-stroyka-services";
  const app = initializeApp({projectId}, "services-workspace");
  const db = getFirestore(app);
  const env = await initializeTestEnvironment({projectId,
    firestore: {rules: fs.readFileSync("firestore.rules", "utf8")}});
  const workspace = createProviderWorkspace(() => db, error, time);
  const catalogue = createTaxonomyHandlers(() => db, error, Timestamp.fromDate);
  const objects = new Map();
  const bucket = {file: (path) => ({
    save: async (data, options) => objects.set(path, {data, options}),
    download: async () => [objects.get(path).data],
    delete: async () => objects.delete(path),
  })};
  const media = createProviderMedia(() => db, () => bucket, error, time);
  const request = (uid, data = {}, verified = true) =>
    ({auth: {uid, token: {email: "login@example.test", email_verified: verified}}, data});
  const owner = "provider-workspace";
  const outsider = "provider-workspace-other";
  const terms = {terms: {version: "2026-05-20", language: "en"}};
  const flag = db.doc("feature_flags/stroyka_services");
  const leaves = Array.from({length: 32}, (_, i) => "tax_service_" + i);
  const ids = [...leaves, "qual_ipaf_3a", "qual_ipaf_3b"];
  const leaf = (id, rootId, parentId) => db.doc("service_taxonomy/" + id).set(
    {active: true, type: "service", name: id, parentId, rootId});
  try {
    await flag.delete();
    assert.deepEqual(await workspace.availability(), {enabled: false});
    await assert.rejects(workspace.begin(request(owner)), {code: "permission-denied"});
    await flag.set({testerAccessEnabled: true, universalAccessEnabled: true,
      publicDirectoryEnabled: true, providerOnboardingEnabled: true,
      catalogueEnabled: true, catalogueProposalsEnabled: true});
    assert.deepEqual(await workspace.availability(), {enabled: true});
    await db.doc("users/old-workspace-employer").set({role: "employer", profileComplete: true});
    await db.doc("pending_registrations/old-workspace-worker").set({role: "worker", registrationFormComplete: true});
    await assert.rejects(workspace.begin(request("old-workspace-employer")), {code: "already-exists"});
    await assert.rejects(workspace.begin(request("old-workspace-worker")), {code: "already-exists"});
    await assert.rejects(workspace.begin({auth: {uid: owner, token: {}}, data: {}}),
      {code: "failed-precondition"});
    await db.doc("pending_registrations/" + owner).set({role: "worker", registrationFormComplete: false});
    await assert.rejects(workspace.begin(request(owner, {}, false)),
      {code: "failed-precondition", details: {missing: ["termsAndConditions"]}});
    assert.equal((await db.doc("users/" + owner).get()).exists, false);
    assert.deepEqual(await workspace.begin(request(owner, terms, false)), {created: true});
    assert.deepEqual(await workspace.begin(request(owner)), {created: false});
    assert.equal((await db.doc("pending_registrations/" + owner).get()).exists, false);
    assert.equal((await db.doc("users/" + owner).get()).get("role"), "service_provider");
    const consent = (await db.doc("service_provider_accounts/" + owner).get()).get("termsAcceptance");
    assert.equal(consent.version, terms.terms.version);
    assert.equal(consent.language, "en");
    assert.ok(consent.acceptedAt instanceof Timestamp);
    await workspace.begin(request(outsider, terms, false));
    await assertFails(env.authenticatedContext(owner).firestore()
      .doc("users/" + owner).update({role: "worker"}));
    await assertFails(env.authenticatedContext("old-workspace-employer").firestore()
      .doc("users/old-workspace-employer").update({role: "service_provider"}));
    const direct = env.authenticatedContext(owner).firestore().doc("service_provider_accounts/" + owner);
    await assertFails(direct.update({displayName: "Bypass revision",
      updatedAt: firebase.firestore.FieldValue.serverTimestamp()}));
    await assertFails(env.authenticatedContext(outsider).firestore().doc(direct.path).get());

    await Promise.all([
      ...leaves.map((id) => leaf(id, "tax", "accounts")),
      leaf("qual_ipaf_3a", "training", "ipaf"),
      leaf("qual_ipaf_3b", "training", "ipaf"),
      db.doc("service_taxonomy/tax").set({active: true, type: "category", rootId: "tax"}),
    ]);
    const draft = await workspace.save(request(owner, {revision: 0, step: 1,
      fields: {providerType: "sole_trader"}, serviceIds: [...ids, ids[0]]}));
    assert.deepEqual(draft.selections.map((item) => item.id), ids);
    assert.equal(draft.step, 1);
    assert.deepEqual(await workspace.get(request(owner)), draft);
    assert.equal((await workspace.get(request(outsider))).selections.length, 0);
    await assert.rejects(workspace.save(request(owner, {revision: 0, step: 2})), {code: "aborted"});
    await assert.rejects(workspace.save(request(owner, {revision: 1, serviceIds: ["tax"]})),
      {code: "invalid-argument"});
    await assert.rejects(workspace.save(request(owner, {revision: 1, fields: {rating: 5}})),
      {code: "invalid-argument"});

    const proposal = await catalogue.propose(request(owner, {
      name: "New qualification", categoryId: "tax", qualificationCode: "Q/2026-1",
    }));
    assert.equal(proposal.status, "pending");
    assert.deepEqual((await workspace.get(request(owner))).selections, draft.selections);
    const edited = await workspace.save(request(owner, {revision: 1, step: 6, serviceIds: ids.slice(1),
      fields: {displayName: "Sole trader", bio: "Test provider", online: true, townCity: "Manchester",
        postcode: "M1 1AA", address: "42 Private Street", telephone: "0161 123 4567",
        publishTelephone: true, businessEmail: "private@example.test", professionalInfo: "Private note"}}));
    assert.deepEqual(edited.preview.serviceIds, ids.slice(1));
    assert.deepEqual(edited.preview.location, {countryCode: "GB", townCity: "Manchester"});
    assert.deepEqual(edited.preview.contacts, {telephone: "0161 123 4567"});
    assert.equal(edited.preview.address, undefined);
    assert.equal(edited.preview.professionalInfo, undefined);
    await assert.rejects(workspace.save(request(owner, {revision: 2, preferredPlanId: "fake_plan"}, false)),
      {code: "invalid-argument"});
    const complete = await workspace.save(request(owner,
      {revision: 2, action: "complete", preferredPlanId: "service_featured"}, false));
    assert.equal(complete.completed, true);
    assert.equal(complete.publicationState, "draft");
    assert.equal(complete.preferredPlanId, "service_featured");
    assert.equal((await db.doc("service_provider_entitlements/" + owner).get()).exists, false);
    assert.equal((await db.doc("service_provider_billing/" + owner).get()).exists, false);
    await assert.rejects(workspace.save(request(owner, {revision: 3, action: "request_review"})),
      {code: "failed-precondition", details: {missing: ["activeEntitlement"]}});
    await db.doc("service_provider_entitlements/" + owner).set({status: "active", listing: true,
      productFamily: "services", source: "testing", listingExpiresAt: Timestamp.fromMillis(Date.now() + 86400000)});
    const ref = db.doc("service_provider_entitlements/" + owner);
    const trial = await ref.get();
    assert.equal(await workspace.reconcile(owner), true);
    assert.equal(await workspace.reconcile(owner), false);
    const published = await workspace.get(request(owner, {}, false));
    assert.equal(published.publicationState, "published");
    assert.equal(published.publication.directoryVisible, true);
    assert.equal(published.publication.requiresVerifiedEmail, undefined);
    const hidden = await workspace.save(request(owner, {revision: 3, action: "hide"}, false));
    assert.equal(hidden.publicationState, "draft");
    await ref.update({listing: false});
    await workspace.reconcile(owner);
    await ref.set(trial.data());
    await workspace.reconcile(owner);
    assert.equal((await workspace.get(request(owner))).publication.status, "hidden");
    const shown = await workspace.save(request(owner, {revision: 4, action: "show"}, false));
    assert.equal(shown.publicationState, "published");
    const privateOnly = await workspace.save(request(owner, {revision: 5, fields: {publishTelephone: false}}));
    assert.equal(privateOnly.publicationState, "draft");
    assert.equal(privateOnly.publication.status, "incomplete");
    const completeAgain = await workspace.save(request(owner, {revision: 6, fields: {publishTelephone: true}}));
    assert.equal(completeAgain.publicationState, "published");
    await ref.update({listingExpiresAt: Timestamp.fromMillis(Date.now() - 1)});
    assert.equal((await workspace.get(request(owner))).publication.status, "expired");
    await ref.set(trial.data());
    await db.doc("service_provider_accounts/" + owner).update({listingSuspended: true});
    await workspace.reconcile(owner);
    assert.equal((await workspace.get(request(owner))).publication.status, "suspended");
    await db.doc("service_provider_accounts/" + owner).update({listingSuspended: false});
    await workspace.reconcile(owner);

    const logo = await media.add(request(owner, {kind: "logo", jpegBase64}, false));
    assert.equal((await media.list(request(owner))).items[0].id, logo.id);
    assert.equal((await media.list(request(outsider))).items.length, 0);
    await assert.rejects(media.read(request(outsider, {id: logo.id})), {code: "not-found"});
    assert.ok((await media.read(request(owner, {id: logo.id}))).jpegBase64);
    await media.remove(request(outsider, {id: logo.id}));
    assert.equal((await media.list(request(owner))).items.length, 1);
    const replacement = await media.add(request(owner, {kind: "logo", jpegBase64}));
    assert.equal(objects.size, 1);
    assert.equal([...objects.values()][0].options.metadata.firebaseStorageDownloadTokens, undefined);
    await media.remove(request(owner, {id: replacement.id}));
    assert.equal(objects.size, 0);
    const gallery = await media.add(request(owner, {kind: "gallery", jpegBase64}, false));
    const duplicate = await media.add(request(owner, {kind: "gallery", jpegBase64}, false));
    assert.equal(duplicate.id, gallery.id);
    assert.equal(objects.size, 1);
    const document = await media.add(request(owner, {kind: "document", jpegBase64}, false));
    assert.notEqual(document.id, gallery.id);
    await assert.rejects(media.read(request(outsider, {id: document.id})), {code: "not-found"});
    assert.equal((await db.doc("service_provider_public_media/" + owner).get()).exists, false);
    const company = await workspace.save(request(outsider, {revision: 0, action: "complete",
      fields: {providerType: "limited_company", displayName: "Test company", bio: "Synthetic", online: true,
        telephone: "unfinished", professionalInfo: "Private professional note", vatNumber: "PRIVATEVAT"},
      serviceIds: [leaves[0]]}, false));
    assert.equal(company.completed, true);
    assert.equal(company.publicationState, "draft");
    assert.equal(company.vatNumber, "PRIVATEVAT");
    assert.equal(company.preview.professionalInfo, undefined);
    assert.equal(company.preview.vatNumber, undefined);
    await assert.rejects(workspace.save(request(outsider, {revision: 1, action: "request_review"})),
      {code: "failed-precondition", details: {missing: ["contact"]}});
  } finally {
    await env.cleanup();
    await deleteApp(app);
  }
});
