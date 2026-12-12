"use strict";

const {project, requireHub, requireEnvironment} = require("./safety.cjs");
const fromFunctions = require("node:module").createRequire(require.resolve("../../functions/package.json"));
const admin = fromFunctions("firebase-admin/app");
const {getFirestore, Timestamp} = fromFunctions("firebase-admin/firestore");
const {getAuth} = fromFunctions("firebase-admin/auth");
const {getStorage} = fromFunctions("firebase-admin/storage");
const {importSeed, load} = require("../../functions/service_taxonomy_seed");

const users = [
  ["worker-a", "worker", true], ["worker-b", "worker", false],
  ["employer-a", "employer", true], ["employer-b", "employer", true],
  ["provider-basic", "service_provider", true, "basic"],
  ["provider-professional", "service_provider", true, "professional"],
  ["provider-featured", "service_provider", true, "featured"],
  ["provider-expired", "service_provider", true, "basic"],
  ["provider-inactive", "service_provider", true], ["qa-admin", "admin", true],
  ["provider-reset", "service_provider", true],
];
const epoch = Date.UTC(2030, 0, 7, 9);
const at = (days = 0) => Timestamp.fromMillis(epoch + days * 86400000);
const emailFor = (uid) => uid + "@example.invalid";
const password = "Local-emulator-only-7";

async function seed() {
  requireEnvironment();
  await requireHub();
  const app = admin.initializeApp({projectId: project, storageBucket: project + ".appspot.com"});
  try {
    const auth = getAuth(app);
    const db = getFirestore(app);
    for (const [uid, role, emailVerified, plan] of users) {
      const email = emailFor(uid);
      try {
        await auth.createUser({uid, email, password, emailVerified, displayName: uid});
      } catch (e) {
        if (e.code !== "auth/uid-already-exists") throw e;
        await auth.updateUser(uid, {email, password, emailVerified, displayName: uid});
      }
      const suspended = uid === "employer-b";
      await db.doc("users/" + uid).set({role, email, emailVerified, firstName: "QA",
        lastName: uid, companyName: role === "employer" ? "QA Construction" : "",
        profileComplete: true, onboardingComplete: true, legalAccepted: true, onboardingLegalStepComplete: true,
        accountOnHold: suspended, active: !suspended, createdAt: at()});
      if (role !== "service_provider") continue;
      const expired = uid === "provider-expired";
      await db.doc("service_provider_accounts/" + uid).set({
        providerId: uid, providerType: "individual_specialist", step: 0, revision: 0,
        displayName: "QA " + uid, publicationState: "draft", serviceIds: [], createdAt: at(),
      });
      await db.doc("service_provider_entitlements/" + uid).set({
        active: Boolean(plan), source: "test", planId: plan || "basic",
        listingStartsAt: at(-10000), listingExpiresAt: at(expired ? -10000 : 10000),
        listing: Boolean(plan), featured: plan === "featured", gallery: Boolean(plan && plan !== "basic"),
        statistics: Boolean(plan && plan !== "basic"),
      });
    }
    const seedDocs = {
      "feature_flags/stroyka_services": {
        catalogueEnabled: true, providerOnboardingEnabled: true, sandboxBillingEnabled: false,
      },
      "sites/qa-site": {name: "QA Site", employerContextId: "employer-a", createdAt: at()},
      "jobs/qa-vacancy": {title: "Dryliner", status: "active", ownerId: "employer-a", positions: 2,
        moderationStatus: "approved", siteId: "qa-site", startDate: at(1)},
      "applications/qa-application": {workerId: "worker-a", employerId: "employer-a",
        jobId: "qa-vacancy", status: "offer_sent", type: "single", createdAt: at(),
        offer: {startDate: at(1), status: "sent"}},
      "assignments/qa-assignment": {workerId: "worker-a", employerContextId: "employer-a",
        jobId: "qa-vacancy", siteId: "qa-site", startAt: at(1), endAt: at(5)},
      "teams/qa-team": {ownerId: "worker-a", name: "QA Team", members: ["worker-a", "worker-b"]},
      "site_events/qa-event": {employerContextId: "employer-a", siteId: "qa-site",
        title: "QA briefing", startsAt: at(1)},
      "chats/qa-chat": {workerId: "worker-a", employerId: "employer-a",
        memberIds: ["worker-a", "employer-a"], participants: ["worker-a", "employer-a"],
        participantIds: ["worker-a", "employer-a"], lastMessage: "QA hello", updatedAt: at()},
      "chats/qa-chat/messages/qa-message": {senderId: "worker-a", type: "text",
        text: "QA hello", createdAt: at(), readBy: ["worker-a"]},
      "service_reviews/qa-review": {providerId: "provider-basic", reviewerId: "worker-a",
        state: "pending", rating: 4, text: "Synthetic review", createdAt: at()},
    };
    const batch = db.batch();
    for (const [path, data] of Object.entries(seedDocs)) batch.set(db.doc(path), data);
    await batch.commit();
    await importSeed(db, load(), true);
    await getStorage(app).bucket().file("qa/placeholder.png").save(Buffer.from(
      "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jfxQAAAAASUVORK5CYII=",
      "base64"), {contentType: "image/png", resumable: false});
    console.log("Seeded emulator-only Auth, Firestore, catalogue and Storage.");
  } finally { await admin.deleteApp(app); }
}

if (require.main === module) seed().catch((e) => {
  console.error(e.code || e.message);
  process.exitCode = 1;
});
module.exports = {users, at, emailFor, seed};
