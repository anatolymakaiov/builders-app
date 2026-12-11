"use strict";

const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const test = require("node:test");
const {deleteApp, initializeApp} = require("firebase-admin/app");
const {getFirestore, FieldValue} = require("firebase-admin/firestore");
const firebase = require("firebase/compat/app");
require("firebase/compat/firestore");
const {initializeTestEnvironment, assertFails, assertSucceeds} =
  require("@firebase/rules-unit-testing");
const {createAcceptedAssignments} = require("../site_assignments");

test("minimal dated offer is readable and can be accepted under existing rules", {
  skip: !process.env.FIRESTORE_EMULATOR_HOST,
}, async () => {
  const env = await initializeTestEnvironment({
    projectId: "demo-mobile-offer",
    firestore: {rules: fs.readFileSync(path.join(__dirname,
      "../../firestore.rules"), "utf8")},
  });
  const fields = firebase.firestore.FieldValue;
  const app = initializeApp({projectId: "demo-mobile-offer"}, "mobile-offer-rules");
  const start = firebase.firestore.Timestamp.fromDate(new Date("2030-05-03T00:00:00Z"));
  const before = {employerId: "employer", ownerId: "employer", workerId: "worker",
    members: ["worker"], teamId: "", jobId: "job", status: "pending"};
  try {
    await env.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      await db.doc("users/employer").set({role: "employer", profileComplete: true});
      await db.doc("users/worker").set({role: "worker", profileComplete: true});
      await db.doc("users/other").set({role: "employer", profileComplete: true});
      await db.doc("public_profiles/worker").set({displayName: "Worker"});
      await db.doc("jobs/job").set({ownerId: "employer", employerId: "employer",
        createdBy: "employer", userId: "employer", moderationStatus: "approved",
        status: "active", positions: 1, filledPositions: 0});
      await db.doc("applications/application").set(before);
    });
    const terms = {startDate: "03/05/2030", startDateTime: "03/05/2030",
      startDateTimestamp: start, workStartTime: "", workEndTime: ""};
    const employer = env.authenticatedContext("employer").firestore();
    const write = {status: "offer_sent", offer: terms, unreadFor: fields.arrayUnion("worker")};
    await assertFails(env.authenticatedContext("other").firestore()
      .doc("applications/application").update(write));
    await assertSucceeds(employer.doc("applications/application").update(write));
    await env.withSecurityRulesDisabled((context) => context.firestore()
      .doc("jobs/job").update({rate: 50, startDate: start}));

    const worker = env.authenticatedContext("worker").firestore();
    const application = worker.doc("applications/application");
    const job = worker.doc("jobs/job");
    const sent = (await assertSucceeds(application.get())).data();
    assert.equal(sent.offer.startDateTime, "03/05/2030");
    assert.equal(sent.offer.workStartTime, "");
    assert.equal(sent.offer.rate, undefined);
    await assertSucceeds(worker.runTransaction(async (tx) => {
      const app = (await tx.get(application)).data();
      const vacancy = (await tx.get(job)).data();
      assert.equal(app.status, "offer_sent");
      assert.equal(vacancy.filledPositions, 0);
      tx.update(application, {status: "offer_accepted", slotDecrementApplied: true,
        offerAcceptedAt: fields.serverTimestamp(), acceptedByWorkerId: "worker"});
      tx.update(job, {filledPositions: 1, remainingPositions: 0,
        slotDecrementApplicationIds: fields.arrayUnion("application"),
        lastAcceptedApplicationId: "application"});
    }));
    const db = getFirestore(app);
    const accepted = (await db.doc("applications/application").get()).data();
    assert.equal(await createAcceptedAssignments(db, "application", sent, accepted,
      FieldValue), 1);
    assert.equal(await createAcceptedAssignments(db, "application", sent, accepted,
      FieldValue), 0);
    assert.equal((await db.collection("assignments").get()).size, 1);
    assert.equal((await db.doc("jobs/job").get()).data().filledPositions, 1);
    assert.equal(accepted.offer.startDateTime, terms.startDateTime);
  } finally {
    await deleteApp(app);
    await env.clearFirestore();
    await env.cleanup();
  }
});
