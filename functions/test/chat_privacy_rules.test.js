"use strict";

const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const test = require("node:test");
const {initializeTestEnvironment, assertFails, assertSucceeds} =
  require("@firebase/rules-unit-testing");
const {collection, doc, getDoc, getDocs, query, and, or, where, setDoc} =
  require("firebase/firestore");
const {getMetadata, listAll, ref, uploadBytes} = require("firebase/storage");

test("chat previews and messages stay within the participant boundary", async () => {
  assert.ok(process.env.FIRESTORE_EMULATOR_HOST, "Run this test in the Firestore emulator.");
  const env = await initializeTestEnvironment({
    projectId: "demo-stroyka-services",
    firestore: {rules: fs.readFileSync(path.join(__dirname, "../../firestore.rules"), "utf8")},
    storage: {rules: fs.readFileSync(path.join(__dirname, "../../storage.rules"), "utf8")},
  });
  try {
    await env.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      await Promise.all([
        setDoc(doc(db, "users/admin"), {role: "admin"}),
        setDoc(doc(db, "users/provider"), {role: "service_provider"}),
        setDoc(doc(db, "chats/direct"), {workerId: "worker", employerId: "employer",
          jobId: "demo-job", lastMessage: "Synthetic direct preview", unreadFor: ["worker"]}),
        setDoc(doc(db, "chats/team"), {teamId: "test-team", type: "internal_team",
          participants: ["worker", "teammate"], members: ["worker", "teammate"]}),
        setDoc(doc(db, "chats/legacy"), {members: {worker: true}, unreadFor: ["worker"]}),
        setDoc(doc(db, "chats/direct/messages/first"), {senderId: "employer", text: "Synthetic text"}),
      ]);
    });
    const worker = env.authenticatedContext("worker").firestore();
    const employer = env.authenticatedContext("employer").firestore();
    const teammate = env.authenticatedContext("teammate").firestore();
    const outsider = env.authenticatedContext("outsider").firestore();
    const admin = env.authenticatedContext("admin").firestore();
    const provider = env.authenticatedContext("provider").firestore();
    for (const client of [worker, employer, admin]) {
      await assertSucceeds(getDoc(doc(client, "chats/direct")));
      await assertSucceeds(getDoc(doc(client, "chats/direct/messages/first")));
    }
    await assertSucceeds(getDoc(doc(teammate, "chats/team")));
    await assertSucceeds(getDoc(doc(worker, "chats/legacy")));
    await assertFails(getDoc(doc(outsider, "chats/direct")));
    await assertFails(getDoc(doc(outsider, "chats/direct/messages/first")));
    await assertFails(getDoc(doc(provider, "chats/direct")));
    await assertFails(getDoc(doc(env.unauthenticatedContext().firestore(), "chats/direct")));
    await assertFails(getDocs(collection(worker, "chats")));
    const participantFilter = (id) => or(
      ...["workerId", "employerId", "senderId", "receiverId", "targetProfileId"]
        .map((key) => where(key, "==", id)),
      ...["participants", "participantIds", "members", "userIds"]
        .map((key) => where(key, "array-contains", id)));
    const list = await assertSucceeds(
      getDocs(query(collection(worker, "chats"), participantFilter("worker"))));
    assert.deepEqual(list.docs.map((d) => d.id).sort(), ["direct", "team"]);
    await assertFails(getDocs(query(collection(outsider, "chats"), participantFilter("worker"))));
    await assertSucceeds(getDocs(query(collection(worker, "chats"), and(participantFilter("worker"),
      where("jobId", "==", "demo-job")))));
    await assertSucceeds(getDocs(query(collection(teammate, "chats"),
      where("type", "==", "internal_team"), where("teamId", "==", "test-team"),
      where("participants", "array-contains", "teammate"))));
    await assertSucceeds(setDoc(doc(worker, "chats/new"), {members: ["worker", "employer"]}));
    await assertFails(setDoc(doc(outsider, "chats/not-mine"), {members: ["worker", "employer"]}));
    const bucket = "gs://demo-stroyka-services.appspot.com";
    const storage = (uid, claims) => env.authenticatedContext(uid, claims).storage(bucket);
    const object = "chat_attachments/direct/first/employer/image.png";
    const contents = Uint8Array.of(137, 80, 78, 71);
    await assertSucceeds(uploadBytes(ref(storage("employer"), object), contents));
    await assertSucceeds(getMetadata(ref(storage("worker"), object)));
    await assertSucceeds(getMetadata(ref(storage("admin", {admin: true}), object)));
    await assertFails(getMetadata(ref(storage("outsider"), object)));
    await assertFails(getMetadata(ref(storage("provider"), object)));
    await assertFails(uploadBytes(ref(storage("worker"), object), contents));
    await assertFails(listAll(ref(storage("outsider"), "chat_attachments/direct")));
    const voice = "chat_voice/direct/recording.m4a";
    await assertSucceeds(uploadBytes(ref(storage("worker"), voice), contents));
    await assertSucceeds(getMetadata(ref(storage("employer"), voice)));
    await assertFails(getMetadata(ref(storage("outsider"), voice)));
  } finally {
    await env.cleanup();
  }
});
