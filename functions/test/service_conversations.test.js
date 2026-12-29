"use strict";

const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const {initializeApp, deleteApp} = require("firebase-admin/app");
const {getFirestore, FieldValue, Timestamp} = require("firebase-admin/firestore");
const {initializeTestEnvironment, assertFails, assertSucceeds} = require("@firebase/rules-unit-testing");
const firebase = require("firebase/compat/app");
require("firebase/compat/firestore");
const {getMetadata, ref, uploadBytes} = require("firebase/storage");
const {createServiceConversations, conversationId} = require("../service_conversations");
const {createDirectory} = require("../service_directory");
const {createProviderStats} = require("../service_provider_stats");

test("service conversation identity is stable and keeps parties and role direction isolated", () => {
  assert.equal(conversationId("provider", "worker"), conversationId("provider", "worker"));
  assert.notEqual(conversationId("provider", "worker"), conversationId("provider", "employer"));
  assert.notEqual(conversationId("provider", "worker"), conversationId("worker", "provider"));
});

test("enquiries, replies, classification, receipts, push ownership and attachment access", {
  skip: !process.env.FIRESTORE_EMULATOR_HOST,
}, async () => {
  const projectId = process.env.GCLOUD_PROJECT || "demo-stroyka-service-chat";
  const app = initializeApp({projectId}, projectId);
  const db = getFirestore(app);
  const env = await initializeTestEnvironment({projectId, firestore: {rules: fs.readFileSync(process.env.SERVICE_TEST_FIRESTORE_RULES || "firestore.rules", "utf8")},
    ...(process.env.FIREBASE_STORAGE_EMULATOR_HOST ? {storage: {rules: fs.readFileSync(process.env.SERVICE_TEST_STORAGE_RULES || "storage.rules", "utf8")}} : {})});
  const objects = new Map();
  const bucket = () => ({file: (path) => ({
    save: async (bytes, options) => objects.set(path, {bytes, options}),
    download: async ({start, end} = {}) => [objects.get(path).bytes.subarray(start, end == null ? undefined : end + 1)],
    delete: async () => objects.delete(path),
  })});
  let clock = Date.UTC(2026, 10, 5, 12);
  const now = () => ++clock;
  const active = (user) => !!user && user.active !== false && user.status !== "suspended";
  const error = (code, message) => Object.assign(new Error(message), {code});
  const timestamp = (ms) => Timestamp.fromMillis(ms);
  const options = {db: () => db, bucket, now, clock: now, timestamp, active, error, increment: FieldValue.increment};
  const directory = createDirectory(options);
  const chat = createServiceConversations({...options, directory});
  const stats = createProviderStats({...options, directory});
  const call = (uid, data = {}) => ({auth: {uid}, data});
  const nonce = (n) => n.toString(16).padStart(32, "0");
  const privateAccount = db.doc("service_provider_accounts/provider");
  const entitlement = db.doc("service_provider_entitlements/provider");
  const notification = (uid) => db.collection(`users/${uid}/notifications`);
  const flags = db.doc("feature_flags/stroyka_services");
  const provider = env.authenticatedContext("provider");
  const worker = env.authenticatedContext("worker");
  const secondWorkerDevice = env.authenticatedContext("worker");
  const employer = env.authenticatedContext("employer");
  const outsider = env.authenticatedContext("outsider");
  const id = conversationId("provider", "worker");
  const threadPath = `service_conversations/${id}`;
  const inboxPath = (uid) => `service_conversation_inbox/${uid}/threads`;
  const getRow = async (uid) => (await db.doc(`${inboxPath(uid)}/${id}`).get()).data();
  const mark = (uid, operation, extra) => chat.action(call(uid, {conversationId: id, operation, ...extra}));
  try {
    await Promise.all([
      db.doc("users/provider").set({role: "service_provider", profileComplete: true}),
      db.doc("users/worker").set({role: "worker", profileComplete: true, name: "Alice Smith", email: "private@example.test"}),
      db.doc("users/employer").set({role: "employer", profileComplete: true, companyName: "Actual Construction"}),
      db.doc("users/outsider").set({role: "worker", name: "Unrelated User", profileComplete: true}),
      flags.set({catalogueEnabled: true, publicDirectoryEnabled: true, universalAccessEnabled: true}),
      privateAccount.set({providerId: "provider", publicationState: "published", providerType: "sole_trader", displayName: "Training Partner",
        serviceIds: ["forklift_training", "site_training"], telephone: "PRIVATE"}),
      entitlement.set({listing: true, plan: "professional", status: "active", listingExpiresAt: timestamp(clock + 86400000)}),
      db.doc("service_taxonomy/forklift_training").set({id: "forklift_training", type: "service", name: "Forklift Training", active: true}),
      db.doc("service_taxonomy/site_training").set({id: "site_training", type: "service", name: "Site Training", active: true}),
      db.doc("service_provider_public_media/provider").set({publicationState: "published", logo: "a".repeat(32)}),
    ]);
    assert.equal((await db.doc(threadPath).get()).exists, false);
    const first = {providerId: "provider", serviceId: "forklift_training", text: "Hello", nonce: nonce(1)};
    await assert.rejects(chat.send(call("provider", {...first, providerId: "worker"})), {code: "permission-denied"});
    await assert.rejects(chat.send(call("worker", {...first, text: " "})), {code: "invalid-argument"});
    await assert.rejects(chat.send(call("worker", {...first, serviceId: "invented_service"})), {code: "invalid-argument"});
    assert.equal((await db.doc(threadPath).get()).exists, false);
    await Promise.all(["worker","provider"].map((id)=>db.doc("account_link_members/"+id).set({groupId:"test-group"})));
    const general = await chat.send(call("employer", {providerId: "provider", text: "General enquiry", nonce: nonce(1)}));
    assert.equal((await db.doc(`service_conversations/${general.conversationId}`).get()).get("service"), null);
    assert.equal((await db.doc(`${inboxPath("provider")}/${general.conversationId}`).get()).get("peerName"), "Actual Construction");
    const replies = await Promise.all([chat.send(call("worker", first)), chat.send(call("worker", first))]);
    assert.deepEqual(replies,[{conversationId:id},{conversationId:id}]);
    const messages = db.collection(`${threadPath}/messages`);
    assert.equal((await messages.get()).docs[0].get("nonce"),first.nonce);
    assert.equal((await messages.get()).size, 1);
    assert.equal((await notification("provider").get()).size, 2);
    const providerRow = await getRow("provider");
    assert.equal(providerRow.classification, "request");
    assert.equal(providerRow.unread, 1);
    assert.equal(providerRow.peerName, "Alice Smith");
    assert.equal(providerRow.email, undefined);
    assert.equal((await getRow("worker")).peerName, "Training Partner");
    assert.deepEqual(providerRow.service, {id: "forklift_training", name: "Forklift Training"});
    assert.ok(providerRow.searchTerms.includes("forklift train"));
    await mark("provider", "read", {seenMessageId: "incorrect"});
    assert.equal((await getRow("provider")).unread, 1);
    await mark("provider", "read", {seenMessageId: (await db.doc(threadPath).get()).get("lastMessageId")});
    assert.equal((await getRow("provider")).unread, 0);
    assert.ok((await getRow("worker")).peerReadAt instanceof Timestamp);
    assert.equal((await notification("provider").where("targetId", "==", id).where("read", "==", false).get()).size, 0);
    await mark("provider", "unread");
    assert.equal((await getRow("provider")).unread, 1);
    await assert.rejects(mark("worker", "client"), {code: "permission-denied"});
    await assert.rejects(chat.send(call("outsider", {conversationId: id, nonce: nonce(2), text: "Not a participant"})),
      {code: "permission-denied"});
    const bytes = Buffer.from("%PDF-test");
    const files = [{name: "details.pdf", base64: bytes.toString("base64")}];
    const png = Buffer.from("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=", "base64");
    files.push({name: "photo.png", base64: png.toString("base64")});
    await chat.send(call("provider", {conversationId: id, nonce: nonce(1), text: "Reply", attachments: files}));
    assert.equal((await getRow("provider")).classification, "request");
    assert.equal((await getRow("worker")).unread, 1);
    const reply = (await messages.where("senderId", "==", "provider").get()).docs[0];
    const attachment = reply.get("attachments")[0];
    assert.equal(attachment.url, undefined);
    assert.equal(objects.size, 2);
    assert.equal([...objects.values()][0].options.metadata.cacheControl, "private, no-store");
    const media = {conversationId: id, messageId: reply.id, attachmentId: attachment.id};
    assert.deepEqual(await chat.readAttachment(call("worker", media)), {base64: bytes.toString("base64")});
    await assert.rejects(chat.readAttachment(call("outsider", media)), {code: "permission-denied"});
    await assert.rejects(chat.readAttachment({data: media}), {code: "unauthenticated"});
    const photo = {...media, attachmentId: reply.get("attachments")[1].id};
    for (const user of ["worker", "provider", "worker"]) {
      assert.deepEqual(await chat.readAttachment(call(user, {...photo, validateOnly: true})), {allowed: true});
      assert.equal((await chat.readAttachment(call(user, photo))).base64, png.toString("base64"));
    }
    await assert.rejects(chat.readAttachment(call("outsider", {...photo, validateOnly: true})), {code: "permission-denied"});
    const path = [...objects.keys()][0];
    assert.equal((await notification("worker").get()).docs[0].get("body"), "STROYKA Services");
    if (process.env.FIREBASE_STORAGE_EMULATOR_HOST) {
      const bucketUrl = `gs://${projectId}.appspot.com`;
      await env.withSecurityRulesDisabled((ctx) => uploadBytes(ref(ctx.storage(bucketUrl), path), bytes));
      await assertFails(getMetadata(ref(outsider.storage(bucketUrl), path)));
      await assertFails(getMetadata(ref(worker.storage(bucketUrl), path)));
    }
    await mark("provider","archive");
    await assertSucceeds(provider.firestore().doc(inboxPath("provider")+"/"+id).get());
    assert.equal((await getRow("provider")).archived,true);
    await mark("provider","restore");
    assert.equal((await getRow("provider")).classification,"request");
    await mark("provider", "client");
    await mark("provider", "client");
    assert.equal((await getRow("provider")).classification, "client");
    assert.equal((await getRow("worker")).classification, "request");
    await mark("provider", "archive");
    assert.equal((await getRow("provider")).archived, true);
    assert.equal((await getRow("worker")).archived, false);
    await assert.rejects(mark("provider","request"),{code:"permission-denied"});
    assert.equal((await getRow("provider")).classification,"client");
    assert.equal((await chat.callContact(call("worker",{conversationId:id}))).phone,null);
    assert.equal((await chat.callContact(call("provider",{conversationId:id}))).phone,null);
    await mark("provider", "restore");
    await assert.rejects(mark("worker","client"),{code:"permission-denied"});
    assert.equal((await getRow("provider")).classification, "client");
    assert.equal((await getRow("provider")).archived, false);
    await mark("provider", "request");
    await mark("provider", "archive");
    await mark("provider", "restore");
    assert.equal((await getRow("provider")).classification, "request");
    await mark("provider", "client");
    await chat.send(call("worker", {...first, nonce: nonce(2), serviceId: "site_training", text: "About the other service"}));
    assert.equal((await getRow("provider")).classification, "client");
    assert.equal((await getRow("provider")).service.name, "Site Training");
    assert.equal((await messages.get()).size, 3);
    const dashboard = await stats.dashboard(call("provider", {period: "all"}));
    assert.equal(dashboard.counts.enquiries, 2);
    assert.equal(dashboard.counts.conversations, 2);
    assert.equal(dashboard.counts.clients, 1);
    await mark("provider", "request");
    assert.equal((await stats.dashboard(call("provider"))).counts.clients, 0);
    await entitlement.update({plan: "basic"});
    assert.deepEqual(await stats.dashboard(call("provider")), {enabled: false});
    await entitlement.update({status: "expired"});
    await assert.rejects(chat.send(call("outsider", first)), {code: "permission-denied"});
    await chat.send(call("worker", {conversationId: id, nonce: nonce(3), text: "Still in touch"}));
    await mark("provider", "report", {reason: "Contact issue"});
    await mark("provider", "report", {reason: "Contact issue"});
    assert.equal((await db.collection("service_conversation_reports").get()).size, 1);
    await mark("provider", "block");
    await assert.rejects(chat.send(call("worker", {conversationId: id, nonce: nonce(4), text: "Blocked"})), {code: "permission-denied"});
    assert.equal((await messages.get()).size, 4);

    for (const device of [provider, worker, secondWorkerDevice]) {
      await assertSucceeds(device.firestore().doc(threadPath).get());
      await assertSucceeds(device.firestore().collection(`${threadPath}/messages`).orderBy("sentAt", "desc").limit(2).get());
    }
    await assertSucceeds(worker.firestore().collection(inboxPath("worker")).orderBy("updatedAt", "desc").limit(50).get());
    await assertFails(worker.firestore().collection(inboxPath("provider")).get());
    await assertFails(worker.firestore().collection("service_conversations").get());
    await assertFails(outsider.firestore().doc(threadPath).get());
    await assertFails(employer.firestore().doc(`${threadPath}/messages/${reply.id}`).get());
    await assertFails(worker.firestore().doc(threadPath).update({providerId: "outsider"}));
    await assertFails(worker.firestore().doc(`${inboxPath("worker")}/${id}`).update({unread: 500}));
    await assertFails(worker.firestore().doc(`${threadPath}/messages/forged`).set({senderId: "provider"}));
    await assertFails(worker.firestore().doc("users/provider/notifications/forged").set({targetType: "service_conversation"}));
    await assertFails(worker.firestore().collection("service_conversation_reports").get());

    const token = "deviceToken:forServiceTesting";
    await chat.bindDevice(call("worker", {token}));
    assert.equal(await chat.deviceBelongsTo(db, token, "worker"), true);
    await chat.bindDevice(call("provider", {token}));
    assert.equal(await chat.deviceBelongsTo(db, token, "worker"), false);
    assert.equal(await chat.deviceBelongsTo(db, token, "provider"), true);
    assert.deepEqual(await chat.boundDevices(db, "worker"), []);
    assert.deepEqual(await chat.boundDevices(db, "provider"), [token]);
    await chat.bindDevice(call("worker", {token, release: true}));
    assert.equal(await chat.deviceBelongsTo(db, token, "provider"), true);
    await chat.bindDevice(call("provider", {token, release: true}));
    assert.equal(await chat.deviceBelongsTo(db, token, "provider"), false);
    await assert.rejects(mark("worker","deleteForEveryone",{messageId:reply.id}),{code:"permission-denied"});
    await assert.rejects(mark("outsider","edit",{messageId:reply.id,text:"abuse"}),{code:"permission-denied"});
    // The sender is a participant in both inboxes. Re-upload private bytes under the destination.
    const destination=general.conversationId;
    const document = (await chat.readAttachment(call("provider",media))).base64;
    const photoBytes = (await chat.readAttachment(call("provider",photo))).base64;
    const copy={conversationId:destination, nonce:nonce(91),text:"Forward with caption",forwarded:true,
      attachments:[{name:"copy.png",base64:photoBytes},{name:"copy.pdf",base64:document}]};
    await chat.send(call("provider",copy));
    await chat.send(call("provider",copy));
    const delivered=await db.collection("service_conversations/"+destination+"/messages").where("text","==",copy.text).get();
    assert.equal(delivered.size,1);
    const received=delivered.docs[0];
    assert.equal(received.get("forwarded"),true);
    for(const [index,item] of received.get("attachments").entries()){
      const target={conversationId:destination,messageId:received.id,attachmentId:item.id};
      assert.equal((await chat.readAttachment(call("employer",target))).base64,copy.attachments[index].base64);
      await assert.rejects(chat.readAttachment(call("worker",target)),{code:"permission-denied"});
    }
    await assert.rejects(chat.callContact(call("outsider",{conversationId:id})),{code:"permission-denied"});
    await assert.rejects(chat.send(call("outsider",copy)),{code:"permission-denied"});
    const textCopy={conversationId:destination,text:"Plain text forward",nonce:nonce(96),forwarded:true};
    await chat.send(call("provider",textCopy));
    assert.equal((await db.collection("service_conversations/"+destination+"/messages").where("text","==",textCopy.text).get()).size,1);
    await mark("provider","edit",{messageId:reply.id,text:"Updated caption"});
    assert.equal((await reply.ref.get()).get("text"),"Updated caption");
    await mark("worker","deleteForMe",{messageId:reply.id});
    await assert.rejects(chat.readAttachment(call("worker",media)),{code:"permission-denied"});
    assert.ok((await chat.readAttachment(call("provider",media))).base64);
    await mark("provider","deleteForEveryone",{messageId:reply.id});
    await assert.rejects(chat.readAttachment(call("provider",media)),{code:"permission-denied"});
    await mark("provider","archive");
    const pcm = Buffer.alloc(556);
    pcm.write("RIFF",0);pcm.writeUInt32LE(pcm.length-8,4);pcm.write("WAVEfmt ",8);pcm.writeUInt32LE(16,16);
    pcm.writeUInt16LE(1,20);pcm.writeUInt16LE(1,22);pcm.writeUInt32LE(24000,24);
    pcm.writeUInt32LE(48000,28);pcm.writeUInt16LE(2,32);pcm.writeUInt16LE(16,34);
    pcm.write("data",36);pcm.writeUInt32LE(pcm.length-44,40);
    const voice={conversationId:destination,nonce:nonce(92),text:"",attachments:[{name:"voice.wav",base64:pcm.toString("base64")}]};
    await assert.rejects(chat.send(call("provider",{...voice,attachments:[{name:"voice.wav",base64:"AAAA"}]})),{code:"invalid-argument"});
    await chat.send(call("provider",voice));
    const sound=(await db.collection("service_conversations/"+destination+"/messages").where("text","==","").get()).docs.find(doc=>doc.get("attachments")[0]?.name==="voice.wav");
    const params={conversationId:destination,messageId:sound.id,attachmentId:sound.get("attachments")[0].id};
    for(const user of ["employer","provider","employer"]){
      assert.equal((await chat.readAttachment(call(user,params))).base64,voice.attachments[0].base64);
    }
    await assert.rejects(chat.readAttachment(call("worker",params)),{code:"permission-denied"});
    await mark("provider","hide");
    assert.equal((await getRow("provider")).hidden,true);
    assert.equal((await getRow("provider")).unread,0);
    assert.equal((await getRow("worker")).hidden,false);
    await db.doc("users/worker").update({status: "suspended"});
    await assertFails(worker.firestore().doc(threadPath).get());
    await assert.rejects(chat.readAttachment(call("worker", media)), {code: "permission-denied"});
  } finally {
    await env.clearFirestore();
    await env.cleanup();
    await deleteApp(app);
  }
});
