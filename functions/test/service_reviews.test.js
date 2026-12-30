"use strict";

const assert = require("node:assert/strict");
const fs = require("node:fs");
const test = require("node:test");
const {initializeApp, deleteApp} = require("firebase-admin/app");
const {getFirestore, Timestamp, FieldValue} = require("firebase-admin/firestore");
const {initializeTestEnvironment, assertFails} = require("@firebase/rules-unit-testing");
const {createDirectory} = require("../service_directory");
const {createServiceReviews} = require("../service_reviews");
const {createProviderStats} = require("../service_provider_stats");
const {hash} = require("../service_taxonomy");

test("Services review moderation and aggregate-only statistics", {
  skip: !process.env.FIRESTORE_EMULATOR_HOST,
}, async () => {
  const projectId = "demo-stroyka-services";
  const app = initializeApp({projectId}, "services-reviews");
  const db = getFirestore(app);
  const env = await initializeTestEnvironment({projectId,
    firestore: {rules: fs.readFileSync("firestore.rules", "utf8")}});
  const date = Date.UTC(2026, 11, 11);
  let clock = date;
  const options = {db: () => db, error: (code, message) => Object.assign(new Error(message), {code}),
    active: (row) => row && row.active !== false, stamp: Timestamp.fromMillis, now: () => clock};
  const directory = createDirectory({...options, timestamp: options.stamp, clock: options.now});
  const stats = createProviderStats({...options, directory, timestamp: options.stamp,
    increment: FieldValue.increment});
  const reviews = createServiceReviews({...options,
    identityEmail: async () => "provider@example.test",
    notify: (tx, uid, id, payload) => tx.set(db.doc("users/" + uid + "/notifications/" + id), payload)});
  const request = (uid, data = {}, email = uid + "@example.test", verified = true) =>
    ({auth: uid ? {uid, token: {email, email_verified: verified}} : null, data});
  const contents = {providerId: "provider", serviceId: "cis_tax_refunds", rating: 1,
    text: "The course did not match the description.", confirmed: true, noIncentive: true};
  const grant = (plan) => ({listing: true, status: "active", plan,
    listingExpiresAt: options.stamp(date + 40 * 86400000)});
  const queueCase = async (subject, report = false, providerId = "provider") => {
    const items = (await reviews.queue(request("admin"))).items;
    const match = items.find((row) =>
      row.providerId === providerId && row.subject === subject && row.report === report);
    assert.ok(match, JSON.stringify(items));
    return {caseId: match.caseId, revision: match.revision};
  };
  async function decision(subject, action, extra = {}, report = false) {
    if (subject === "review" && !report) {
      const row = (await reviews.owned(request("provider"))).items.find((item) => item.canDecide);
      assert.ok(row);
      return reviews.decide(request("provider", {reviewId: row.reviewId, revision: row.revision,
        decision: action === "approve" ? "publish" : "decline"}));
    }
    return reviews.moderate(request("admin", {...await queueCase(subject, report), action, ...extra}));
  }
  try {
    await env.clearFirestore();
    await Promise.all([
      db.doc("feature_flags/stroyka_services").set({publicDirectoryEnabled: true, catalogueEnabled: true}),
      db.doc("users/worker").set({role: "worker", rating: 4.7, reviewsCount: 9, settings: {language: "ru"}}),
      db.doc("users/employer").set({role: "employer"}),
      db.doc("users/linked").set({role: "worker"}),
      db.doc("users/other").set({role: "worker"}),
      db.doc("users/admin").set({role: "admin"}),
      db.doc("users/provider").set({role: "service_provider"}),
      db.doc("users/basic").set({role: "service_provider"}),
      db.doc("service_taxonomy/cis_tax_refunds").set({active: true, name: "CIS Tax Refunds", type: "service"}),
      ...["provider", "basic"].map((id) => db.doc("service_provider_accounts/" + id).set({
        providerId: id, providerType: "sole_trader", displayName: "Training",
        publicationState: "published", serviceIds: ["cis_tax_refunds"], online: true,
        publishTelephone: true, telephone: "0121 123 4567",
        businessEmail: "private@example.test", publishEmail: false,
        publishWebsite: true, website: "https://example.test",
      })),
      db.doc("service_provider_entitlements/provider").set(grant("professional")),
      db.doc("service_provider_entitlements/basic").set(grant("basic")),
    ]);
    await assert.rejects(reviews.submit(request("", contents)), {code: "unauthenticated"});
    await assert.rejects(reviews.submit(request("provider", contents)), {code: "permission-denied"});
    await assert.rejects(reviews.submit(request("other", contents, "provider@example.test")),
      {code: "permission-denied"});
    await assert.rejects(reviews.submit(request("other", contents, "other@example.test", false)),
      {code: "permission-denied"});
    await assert.rejects(reviews.submit(request("other", {...contents, noIncentive: false})),
      {code: "invalid-argument"});
    const {reviewId} = await reviews.submit(request("worker", contents));
    assert.equal((await reviews.mine(request("worker", contents))).review.status, "pending");
    const notices = await db.collection("users/worker/notifications").get();
    assert.match(notices.docs[0].data().title, /Отзыв/);
    assert.equal(notices.docs[0].data().text, undefined);
    await assert.rejects(reviews.submit(request("worker", contents)), {code: "already-exists"});
    await assert.rejects(reviews.submit(request("other", contents)), {code: "already-exists"});
    await assert.rejects(reviews.submit(request("other", {...contents, text: "Another genuine review, with different text."}, "worker@example.test")),
      {code: "permission-denied"});
    await Promise.all([
      db.doc("account_link_members/worker").set({groupId: "group"}),
      db.doc("account_link_members/linked").set({groupId: "group"}),
      db.doc("account_link_groups/group").set({memberIds: ["worker", "linked"]}),
    ]);
    await assert.rejects(reviews.submit(request("linked", {...contents, text: "Another genuine review, with different text."})),
      {code: "permission-denied"});
    const publicProfile = () => directory.profile(request("worker", {providerId: "provider"}));
    const initial = await publicProfile();
    assert.equal(initial.rating, null);
    assert.deepEqual(initial.reviews, []);
    const incoming = db.collection("users/provider/notifications");
    const received = await incoming.where("type", "==", "service_review_received").get();
    assert.equal(received.size, 1);
    assert.equal(received.docs[0].get("targetId"), reviewId);
    assert.equal(notices.docs[0].get("type"), "service_review_submitted");
    const reviewCase = (await db.collection("service_review_moderation_cases")
      .where("reviewId", "==", reviewId).get()).docs[0];
    await reviewCase.ref.update({state: "open"});
    await received.docs[0].ref.delete();
    assert.equal(await reviews.reroutePending(reviewId), true);
    assert.equal(await reviews.reroutePending(reviewId), false);
    assert.equal((await incoming.get()).size, 1);
    assert.equal((await reviews.queue(request("admin"))).items.length, 0);
    const attempt = {reviewId, revision: 1, decision: "publish"};
    assert.equal((await reviews.notice(request("provider", {reviewId}))).review.canDecide, true);
    assert.equal((await reviews.notice(request("worker", {reviewId}))).review.canDecide, undefined);
    for (const role of ["worker", "linked", "other", "admin"]) {
      await assert.rejects(reviews.decide(request(role, attempt)), {code: "permission-denied"});
    }
    await db.doc("account_link_members/provider").set({groupId: "group"});
    await assert.rejects(reviews.decide(request("provider", attempt)), {code: "permission-denied"});
    await db.doc("account_link_members/provider").delete();
    await assert.rejects(reviews.notice(request("other", {reviewId})), {code: "not-found"});
    await reviews.submit(request("worker", {...contents, revision: 1,
      text: "It was an online course and it did not match the syllabus."}));
    await assert.rejects(reviews.decide(request("provider", attempt)), {code: "aborted"});
    await decision("review", "approve");
    await assert.rejects(reviews.decide(request("provider", {...attempt, revision: 2})));
    assert.equal((await reviews.owned(request("provider"))).count, 1);
    assert.equal((await db.collection("users/worker/notifications")
      .where("type", "==", "service_review_published").get()).size, 1);
    const first = await publicProfile();
    assert.equal(first.rating, 1);
    assert.equal(first.reviewCount, 1);
    assert.doesNotMatch(JSON.stringify(first.reviews), /worker|example|verified|authorUid/);
    await reviews.submit(request("worker", {...contents, revision: 2, rating: 5,
      text: "A revised account of my experience."}));
    assert.equal((await publicProfile()).rating, 1);
    await decision("review", "reject", {reason: "privacy", note: "Remove account information."});
    assert.equal((await publicProfile()).rating, 1);
    assert.equal((await reviews.mine(request("worker", contents))).review.status, "rejected");
    await reviews.submit(request("worker", {...contents, revision: 3, rating: 3,
      text: "Updated experience without the extra details."}));
    await decision("review", "approve");
    await reviews.submit(request("employer", {...contents, rating: 5,
      text: "The employer's team received good service."}));
    await decision("review", "approve");
    assert.equal((await publicProfile()).rating, 4);
    await assert.rejects(reviews.respond(request("basic", {reviewId, revision: 0, text: "Not our review."})),
      {code: "not-found"});
    await reviews.respond(request("provider", {reviewId, revision: 0, text: "We are sorry to hear that."}));
    assert.equal((await publicProfile()).reviews.find((row) => row.reviewId === reviewId).response, undefined);
    await decision("response", "approve");
    assert.equal((await publicProfile()).reviews.find((row) => row.reviewId === reviewId).response,
      "We are sorry to hear that.");
    assert.equal((await reviews.notice(request("worker", {reviewId}))).review.response.text,
      "We are sorry to hear that.");
    await reviews.report(request("other", {reviewId, subject: "response", reason: "privacy"}));
    await decision("response", "remove", {reason: "privacy", note: "Remove private details."}, true);
    assert.equal((await publicProfile()).rating, 4);
    assert.equal((await publicProfile()).reviews.find((row) => row.reviewId === reviewId).response, undefined);
    await reviews.report(request("provider", {reviewId, subject: "review", reason: "fake"}));
    await decision("review", "remove", {reason: "fake", note: "Independent evidence confirmed."}, true);
    assert.equal((await publicProfile()).rating, 5);
    assert.equal((await publicProfile()).reviewCount, 1);
    assert.equal((await reviews.owned(request("provider"))).items.length, 1);
    const toRemove = (await reviews.queue(request("admin", {published: true}))).items
      .find((row) => row.subject === "review");
    assert.ok(toRemove.proactive);
    await assert.rejects(reviews.moderate(request("provider", {...toRemove, action: "remove",
      reason: "privacy", note: "A reason supplied."})), {code: "permission-denied"});
    await reviews.moderate(request("admin", {...toRemove, action: "remove",
      reason: "privacy", note: "Remove private details."}));
    assert.equal((await publicProfile()).rating, null);
    assert.equal((await publicProfile()).reviewCount, 0);
    const worker = env.authenticatedContext("worker").firestore();
    await assertFails(worker.doc("service_reviews/" + reviewId).get());
    await assertFails(worker.doc("service_provider_review_summaries/provider").set({publishedRating: 5}));
    await assertFails(worker.doc("users/provider/notifications/forged").set({type: "service_review_published"}));
    assert.equal((await db.doc("users/worker").get()).get("rating"), 4.7);

    const start = () => directory.profile(request("worker", {providerId: "provider"}), stats.record);
    await stats.interaction(request("employer", {providerId: "provider", action: "telephone"}));
    await Promise.all([start(), start()]);
    await stats.record(db, "provider", "provider", "view");
    await stats.interaction(request("worker", {providerId: "provider", action: "telephone"}));
    await stats.interaction(request("worker", {providerId: "provider", action: "telephone"}));
    await stats.interaction(request("worker", {providerId: "provider", action: "email"}));
    await stats.interaction(request("worker", {providerId: "provider", action: "website"}));
    await assert.rejects(stats.interaction(request("worker", {providerId: "provider", action: "view"})),
      {code: "invalid-argument"});
    assert.deepEqual(await stats.dashboard(request("basic")), {enabled: false});
    assert.deepEqual(await stats.dashboard(request("provider", {period: "all"})),
      {enabled: true, counts: {view: 1, telephone: 1, email: 0, website: 1,
        enquiries: 0, conversations: 0, clients: 0}});
    await assertFails(worker.doc("service_provider_statistics/provider").get());
    const own = env.authenticatedContext("provider").firestore();
    await assertFails(own.doc("service_provider_statistics/provider").set({view: 999}));
    await assertFails(own.doc("service_provider_stat_dedup/" +
      hash([hash("2026-12-11|worker"), "provider", "view"].join("|"))).get());
    clock += 8 * 86400000;
    await db.doc("service_provider_entitlements/provider").set(grant("featured"));
    await start();
    assert.deepEqual((await stats.dashboard(request("provider", {period: "7"}))).counts,
      {view: 1, telephone: 0, email: 0, website: 0, enquiries: 0, conversations: 0, clients: 0});
    assert.deepEqual((await stats.dashboard(request("provider", {period: "30"}))).counts,
      {view: 2, telephone: 1, email: 0, website: 1, enquiries: 0, conversations: 0, clients: 0});
  } finally {
    await env.clearFirestore();
    await env.cleanup();
    await deleteApp(app);
  }
});
