"use strict";

const {createHash, randomBytes} = require("node:crypto");
const {listing: currentListing, validProvider} = require("./service_directory");
const {serviceFeature} = require("./service_tester_access");
const {sandboxVisible} = require("./service_billing_environment");
const {eligibleProvider, PRIVATE} = require("./service_provider_profiles");
const {publicProfile} = require("./profile_projections");
const {publicPath} = require("./service_admin_media");

const ROOT = "service_conversations";
const INBOX = "service_conversation_inbox";
const LIMIT = 8 * 1024 * 1024;
const NONCE = /^[a-f0-9]{32}$/;
const HASH = /^[a-f0-9]{64}$/;
const DAY = 86400000;
const digest = (value) => createHash("sha256").update(value).digest("hex");
const conversationId = (provider, customer) => digest(JSON.stringify([provider, customer]));
const dayOf = (ms) => new Date(ms).toISOString().slice(0, 10);
const str = (value, limit) => typeof value === "string" && value.length <= limit ? value.trim() : "";
const operations = new Set(["client", "request", "archive", "restore", "read", "unread", "block", "report", "hide", "deleteForMe", "deleteForEveryone", "edit"]);
const searchTerms = (...values) => [...new Set(values.flatMap((value) => {
  const words = (value || "").toLowerCase().trim().split(/\s+/u).filter(Boolean).slice(0, 12);
  return words.flatMap((_, i) => {
    const phrase = words.slice(i).join(" ").slice(0, 60);
    return Array.from({length: phrase.length}, (_, n) => phrase.slice(0, n + 1));
  });
}))];
const imageMime = {jpg: "image/jpeg", jpeg: "image/jpeg", png: "image/png", gif: "image/gif", webp: "image/webp"};
const safeFiles = new Set(["pdf", "doc", "docx", "xls", "xlsx", "txt", "csv", "heic", "heif", "mp4", "mov", "mp3", "wav", "m4a"]);
const notice = {
  en: ["New service enquiry", "New service message"],
  ru: ["Новый запрос на услугу", "Новое сообщение об услуге"],
  uk: ["Новий запит на послугу", "Нове повідомлення про послугу"],
  pl: ["Nowe zapytanie o usługę", "Nowa wiadomość dotycząca usługi"],
};

function createServiceConversations({db: getDb, bucket, directory, error, active,
  now = Date.now, timestamp, increment}) {
  const invalid = () => { throw error("invalid-argument", "Invalid service conversation input."); };
  const denied = () => { throw error("permission-denied", "Service conversation unavailable."); };
  const actor = (request) => {
    const uid = request.auth?.uid;
    if (!validProvider(uid) || request.auth.token?.firebase?.sign_in_provider === "anonymous") {
      throw error("unauthenticated", "Sign in required.");
    }
    return uid;
  };
  const inbox = (db, uid, id) => db.doc(`${INBOX}/${uid}/threads/${id}`);
  const isCustomer = (user) => ["worker", "employer"].includes(user?.role) && active(user) &&
    !["profileHold", "accountOnHold", "held", "suspended", "profileHeld"].some((key) => user[key] === true);
  const member = (thread, uid) => thread && [thread.providerId, thread.customerId].includes(uid);
  const identities = async (db, provider, customer) => db.getAll(db.doc("users/" + provider),
    db.doc("users/" + customer), db.doc(PRIVATE + "/" + provider));
  const requireParticipants = ([provider, customer, account]) => {
    if (!eligibleProvider(provider.data()) || !isCustomer(customer.data()) ||
      account.get("providerId") !== provider.id || account.get("publicationState") === "suspended") denied();
  };
  const mediaPath = (id, messageId, attachmentId) => `${ROOT}/${id}/${messageId}/${attachmentId}`;
  function parseAttachments(value) {
    if (value == null) return [];
    if (!Array.isArray(value) || value.length > 4) invalid();
    let size = 0;
    return value.map((attachment) => {
      const name = str(attachment?.name, 120);
      const ext = name.split(".").at(-1).toLowerCase();
      const encoded = attachment?.base64;
      if (!name || /[/\\\p{Cc}]/u.test(name) || !(Object.hasOwn(imageMime, ext) || safeFiles.has(ext)) ||
        typeof encoded !== "string" || encoded.length > Math.ceil(LIMIT / 3) * 4 ||
        !/^[A-Za-z0-9+/]+={0,2}$/.test(encoded) || encoded.length % 4) invalid();
      const bytes = Buffer.from(encoded, "base64");
      size += bytes.length;
      if (!bytes.length || size > LIMIT) invalid();
      if (ext === "wav" && (bytes.length<44 || bytes.toString("ascii",0,4)!=="RIFF" ||
          bytes.toString("ascii",8,12)!=="WAVE" || bytes.readUInt32LE(4)!==bytes.length-8)) invalid();
      // Inline previews are limited to raster images with matching file signatures.
      const magic = (ext === "jpg" || ext === "jpeg") ? bytes[0] === 255 && bytes[1] === 216 && bytes[2] === 255 :
        ext === "png" ? bytes.subarray(0, 8).equals(Buffer.from("89504e470d0a1a0a", "hex")) :
        ext === "gif" ? /^GIF8[79]a$/.test(bytes.toString("ascii", 0, 6)) :
        ext === "webp" && bytes.toString("ascii", 0, 4) === "RIFF" && bytes.toString("ascii", 8, 12) === "WEBP";
      if (Object.hasOwn(imageMime, ext) && !magic) invalid();
      return {id: randomBytes(16).toString("hex"), name, type: magic ? "image" : "file",
        mime: magic ? imageMime[ext] : ext === "wav" ? "audio/wav" : "application/octet-stream", size: bytes.length, bytes};
    });
  }

  function stat(tx, db, provider, day, counters) {
    const root = db.doc("service_provider_statistics/" + provider);
    const values = Object.fromEntries(Object.entries(counters).map(([key, value]) => [key, increment(value)]));
    tx.set(root, values, {merge: true});
    tx.set(root.collection("days").doc(day), values, {merge: true});
  }

  async function send(request) {
    const uid = actor(request);
    const db = getDb();
    const data = request.data || {};
    const direct = data.conversationId != null;
    if (data.replyTo != null && (!direct || typeof data.replyTo !== "string" || !HASH.test(data.replyTo))) invalid();
    if (direct ? typeof data.conversationId !== "string" || !HASH.test(data.conversationId) || data.providerId != null || data.serviceId != null :
      !validProvider(data.providerId) || data.providerId === uid) invalid();
    if (typeof data.nonce !== "string" || !NONCE.test(data.nonce) ||
      (data.text != null && (typeof data.text !== "string" || data.text.length > 5000))) invalid();
    const text = (data.text || "").trim();
    if (data.forwarded != null && typeof data.forwarded !== "boolean") invalid();
    const files = parseAttachments(data.attachments);
    if (!text && !files.length) invalid();
    const id = direct ? data.conversationId : conversationId(data.providerId, uid);
    const ref = db.doc(`${ROOT}/${id}`);
    const messageId = digest(`${id}:${uid}:${data.nonce}`);
    const message = ref.collection("messages").doc(messageId);
    // Direct text replies already validate membership, both identities, blocks,
    // quota and the deterministic message key in the same transaction.
    const fast = direct && !files.length;
    const initial = fast ? null : (await ref.get()).data();
    if (direct && !fast && !member(initial, uid)) denied();
    const provider = initial?.providerId ?? data.providerId;
    const customer = initial?.customerId ?? uid;
    let people;
    if (!fast) {
      const [profiles, existing] = await Promise.all([identities(db, provider, customer), message.get()]);
      people = profiles;
      requireParticipants(people);
      if (existing.exists) return {conversationId: id};
    }
    let listing;
    let context;
    if (!direct) {
      const viewer = await directory.viewer(request);
      if (viewer.uid !== customer || !isCustomer(people[1].data())) denied();
      listing = await directory.visibleProfile(db, provider, now(), uid, viewer.flag);
      if (!listing) denied();
      if (data.serviceId != null) {
        const entry = listing.services.find((item) => item.id === data.serviceId);
        if (!entry) invalid();
        context = {id: entry.id, name: entry.name};
      }
    }
    if (initial?.blockedBy?.length) denied();
    const uploaded = [];
    try {
      for (const file of files) {
        const object = bucket().file(mediaPath(id, messageId, file.id));
        uploaded.push(object);
        await object.save(file.bytes, {resumable: false, metadata: {contentType: file.mime,
          cacheControl: "private, no-store", contentDisposition: "attachment"}});
      }
      const result = await db.runTransaction(async (tx) => {
        const [threadDoc, messageDoc] = await tx.getAll(ref, message);
        const thread = threadDoc.data();
        if ((thread && !member(thread, uid)) || thread?.blockedBy?.length || (direct && !thread)) denied();
        const provider = thread?.providerId ?? data.providerId;
        const customer = thread?.customerId ?? uid;
        const receiver = uid === provider ? customer : provider;
        const ownInbox = inbox(db, uid, id);
        const otherInbox = inbox(db, receiver, id);
        const time = now();
        const day = dayOf(time);
        const quota = db.doc(`service_conversation_limits/${digest(uid)}`);
        const relationship = [db.doc("users/" + provider), db.doc("users/" + customer), db.doc(PRIVATE + "/" + provider)];
        const [ownDoc, otherDoc, usage, ...fresh] = await tx.getAll(
          ownInbox, otherInbox, quota, ...relationship);
        requireParticipants(fresh);
        if (messageDoc.exists) return false;
        if (data.replyTo) {
          const source = await tx.get(ref.collection("messages").doc(data.replyTo));
          if (!source.exists || source.get("deletedForEveryone") || (source.get("hiddenFor") || []).includes(uid)) denied();
        }
        if (!direct) {
          // Linking does not transfer chat membership. Messages are addressed
          // to distinct roles and UIDs, unlike public reviews.
          const [grant, flags] = await tx.getAll(
            db.doc("service_provider_entitlements/" + provider), db.doc("feature_flags/stroyka_services"));
          if (!listing || fresh[2].get("publicationState") !== "published" || fresh[2].get("listingSuspended") === true ||
            !currentListing(grant.data(), time) || !serviceFeature(flags, "catalogue") || !serviceFeature(flags, "publicDirectory") ||
            !sandboxVisible(grant.data(), flags, provider, customer)) denied();
        }
        const sameDay = usage.get("day") === day;
        const sent = sameDay ? usage.get("messages") || 0 : 0;
        const created = sameDay ? usage.get("enquiries") || 0 : 0;
        if (sent >= 150 || (!thread && created >= 15)) throw error("resource-exhausted", "Daily limit reached.");
        const at = timestamp(time);
        const attachmentRefs = files.map(({bytes, ...file}) => file);
        const service = context ?? thread?.service ?? null;
        const customerIdentity = publicProfile(customer, fresh[1].data()) || {};
        const customerData = fresh[1].data();
        const suppliedName = str(customerData.name, 120) ||
          [str(customerData.firstName, 60), str(customerData.lastName, 60)].filter(Boolean).join(" ");
        const customerName = customerData.role === "worker" && /^[\p{L}\p{M} .’'-]{1,120}$/u.test(suppliedName)
          ? suppliedName : customerIdentity.displayName || "STROYKA";
        const providerName = str(fresh[2].get("displayName"), 100) || listing?.profile?.displayName || "STROYKA";
        const providerLogo = listing ? listing.media?.logo ?? null : thread?.providerLogo ?? null;
        const names = {[provider]: providerName, [customer]: customerName};
        const ownNotices = ownDoc.get("unread") > 0 ? await tx.get(db.collection(`users/${uid}/notifications`)
          .where("targetId", "==", id).where("read", "==", false).limit(150)) : null;
        tx.set(quota, {day, messages: sent + 1, enquiries: created + (thread ? 0 : 1), expiresAt: timestamp(time + 2 * DAY)});
        tx.set(ref, {type: "service", providerId: provider, customerId: customer, service, providerLogo,
          blockedBy: thread?.blockedBy || [], updatedAt: at, lastMessageId: messageId,
          ...(!thread ? {createdAt: at} : {})}, {merge: true});
        tx.create(message, {senderId: uid, nonce:data.nonce, text, service, ...(data.forwarded === true ? {forwarded:true} : {}), ...(data.replyTo ? {replyTo:data.replyTo} : {}), attachments: attachmentRefs, sentAt: at});
        for (const [owner, peer, ownerRef, snapshot] of [[uid, receiver, ownInbox, ownDoc],
          [receiver, uid, otherInbox, otherDoc]]) {
          tx.set(ownerRef, {conversationId: id, peerId: peer, peerName: names[peer], type: "service",
            peerRole: peer === provider ? "service_provider" : fresh[1].get("role"),
            isProvider: owner === provider, peerAvatar: peer === customer ? customerIdentity.avatarUrl || null : null,
            providerLogo: peer === provider ? providerLogo : null, service,
            searchTerms: searchTerms(names[peer], service?.name),
            lastMessage: text.slice(0, 220), hasAttachment: files.length > 0, updatedAt: at,
            hidden: false, archived: snapshot.get("archived") === true, classification: snapshot.get("classification") || "request",
            unread: owner === receiver ? (snapshot.get("unread") || 0) + 1 : 0,
            ...(owner === uid ? {lastReadAt: at} : {peerReadAt: thread?.updatedAt ?? null})}, {merge: true});
        }
        for (const doc of ownNotices?.docs || []) if (doc.get("targetType") === "service_conversation") {
          tx.update(doc.ref, {read: true, readAt: at});
        }
        if (!thread) stat(tx, db, provider, day, {enquiries: 1, conversations: 1});
        const recipient = receiver === provider ? fresh[0] : fresh[1];
        const locale = String(recipient.get("settings.language") || recipient.get("language") || "en").split(/[-_]/)[0];
        const title = (notice[locale] || notice.en)[thread ? 1 : 0];
        const notificationId = `service-message-${messageId}`;
        const payload = {notificationId, userId: receiver, type: "service_message", category: "chat",
          targetType: "service_conversation", targetId: id, chatId: id};
        tx.create(db.doc(`users/${receiver}/notifications/${notificationId}`), {...payload,
          title, body: "STROYKA Services", message: "STROYKA Services", read: false,
          badgeEligible: true, pushEligible: true, createdAt: at, push: {...payload, data: payload, title, body: "STROYKA Services"}});
        return true;
      });
      if (result) uploaded.length = 0;
      return {conversationId: id};
    } finally {
      await Promise.all(uploaded.map((object) => object.delete({ignoreNotFound: true}).catch(() => {})));
    }
  }

  async function action(request) {
    const uid = actor(request);
    const db = getDb();
    const {conversationId: id, operation, seenMessageId} = request.data || {};
    if (typeof id !== "string" || !HASH.test(id) || !operations.has(operation)) invalid();
    const ref = db.doc(`${ROOT}/${id}`);
    return db.runTransaction(async (tx) => {
      const own = inbox(db, uid, id);
      const [threadDoc, row, identity] = await tx.getAll(ref, own, db.doc("users/" + uid));
      const thread = threadDoc.data();
      if (!member(thread, uid) || !row.exists || !active(identity.data()) ||
        (thread.providerId === uid ? !eligibleProvider(identity.data()) : !isCustomer(identity.data()))) denied();
      if (["client", "request"].includes(operation) && thread.providerId !== uid) denied();
      const time = now();
      const at = timestamp(time);
      if (["edit", "deleteForMe", "deleteForEveryone"].includes(operation)) {
        const mid = request.data.messageId;
        if (typeof mid !== "string" || !HASH.test(mid)) invalid();
        const msg = ref.collection("messages").doc(mid);
        const before = await tx.get(msg);
        if (!before.exists) denied();
        const mine = before.get("senderId") === uid;
        const last = thread.lastMessageId === mid;
        const other = inbox(db, uid === thread.providerId ? thread.customerId : thread.providerId, id);
        const hidden = before.get("hiddenFor") || [];
        if (operation === "deleteForMe") {
          tx.update(msg, {hiddenFor: [...new Set([...hidden, uid])]});
          if (last) tx.update(own, {lastMessage:"", hasAttachment:false, unread:0});
        } else {
          if (!mine || before.get("deletedForEveryone") || hidden.includes(uid)) denied();
          const editing = operation === "edit";
          const text = editing ? str(request.data.text,5000) : "";
          if (editing && (!text || typeof request.data.text !== "string")) invalid();
          const peerRow = await tx.get(other);
          tx.update(msg, editing ? {text, editedAt:at} :
            {deletedForEveryone:true, deletedBy:uid, deletedAt:at,text:"",attachments:[],replyTo:null});
          if (last) {
            const patch = {lastMessage:text.slice(0,220), ...(!editing ? {hasAttachment:false} : {})};
            tx.update(own, patch);
            if (peerRow.exists && !hidden.includes(uid===thread.providerId ? thread.customerId : thread.providerId)) tx.update(other,patch);
          }
        }
        return {ok:true};
      }
      if (operation === "hide") {
        tx.update(own,{hidden:true,unread:0});
      } else if (operation === "read") {
        if (seenMessageId === thread.lastMessageId && row.get("unread") > 0) {
          const peer = uid === thread.providerId ? thread.customerId : thread.providerId;
          const notices = await tx.get(db.collection(`users/${uid}/notifications`)
            .where("targetId", "==", id).where("read", "==", false).limit(150));
          tx.update(own, {unread: 0, lastReadAt: at});
          tx.update(inbox(db, peer, id), {peerReadAt: thread.updatedAt});
          for (const doc of notices.docs) if (doc.get("targetType") === "service_conversation") {
            tx.update(doc.ref, {read: true, readAt: at});
          }
        }
      } else if (operation === "unread") {
        tx.update(own, {unread: Math.max(1, row.get("unread") || 0)});
      } else if (operation === "archive" || operation === "restore") {
        tx.update(own, {archived: operation === "archive"});
      } else if (operation === "client" || operation === "request") {
        if (row.get("archived") === true) denied();
        if (row.get("classification") !== operation) {
          const day = operation === "client" ? dayOf(time) : row.get("classifiedDay");
          if (day) stat(tx, db, uid, day, {clients: operation === "client" ? 1 : -1});
          tx.update(own, {classification: operation, classifiedDay: operation === "client" ? day : null});
        }
      } else if (operation === "block") {
        tx.update(ref, {blockedBy: [...new Set([...(thread.blockedBy || []), uid])]});
      } else if (operation === "report") {
        const report = db.doc(`service_conversation_reports/${digest(id + ":" + uid)}`);
        if (!(await tx.get(report)).exists) {
          const reported = uid === thread.providerId ? thread.customerId : thread.providerId;
          const reason = str(request.data?.reason, 500);
          tx.create(report, {conversationId: id, reporterId: uid, reportedId: reported,
            reason, status: "open", createdAt: at});
          // Surface the case in the existing admin report workflow without copying the conversation.
          tx.create(db.doc(`reports/service-${report.id}`), {fromUserId: uid, againstUserId: reported,
            type: "service_conversation", source: "services", message: reason, status: "open",
            readByAdmin: false, viewedByAdmin: false, createdAt: at, updatedAt: at});
        }
      }
      return {ok: true};
    });
  }

  async function readAttachment(request) {
    const uid = actor(request);
    const {conversationId: id, messageId, attachmentId} = request.data || {};
    if (typeof id !== "string" || typeof messageId !== "string" || typeof attachmentId !== "string" ||
      !HASH.test(id) || !HASH.test(messageId) || !NONCE.test(attachmentId)) invalid();
    const db = getDb();
    const ref = db.doc(`${ROOT}/${id}`);
    const thread = (await ref.get()).data();
    if (!member(thread, uid)) denied();
    const people = await identities(db, thread.providerId, thread.customerId);
    if (uid === thread.providerId ? !eligibleProvider(people[0].data()) ||
        people[2].get("publicationState") === "suspended" : !isCustomer(people[1].data())) denied();
    const message = await ref.collection("messages").doc(messageId).get();
    if (!message.exists || message.get("deletedForEveryone") || (message.get("hiddenFor") || []).includes(uid)) denied();
    const attachment = (message.get("attachments") || []).find((file) => file.id === attachmentId);
    if (!attachment || attachment.size > LIMIT) throw error("not-found", "Attachment unavailable.");
    if (request.data.validateOnly === true) return {allowed: true};
    // Base64 expands large images beyond the callable response limit.
    const start = request.data.offset ?? 0;
    const chunk = 4 * 1024 * 1024;
    if (!Number.isInteger(start) || start < 0 || start >= attachment.size || start % chunk) invalid();
    const next = Math.min(attachment.size, start + chunk);
    const file = bucket().file(mediaPath(id, messageId, attachmentId));
    const [bytes] = await file.download(attachment.size > chunk ? {start, end: next - 1} : {});
    if (bytes.length !== next - start) throw error("data-loss", "Attachment size mismatch.");
    return {base64: bytes.toString("base64"), ...(next < attachment.size ? {next} : {})};
  }

  async function callContact(request) {
    const uid = actor(request);
    const id = request.data?.conversationId;
    if (typeof id !== "string" || !HASH.test(id)) invalid();
    const db = getDb();
    const thread = (await db.doc(`${ROOT}/${id}`).get()).data();
    if (!member(thread, uid) || thread.blockedBy?.length) denied();
    const people = await identities(db, thread.providerId, thread.customerId);
    requireParticipants(people);
    // Only disclose a currently published contact, never the private users record.
    if (uid === thread.providerId) return {phone:null};
    const viewer = await directory.viewer(request);
    const card = await directory.visibleProfile(db, thread.providerId, now(), viewer.uid, viewer.flag);
    return {phone: card?.profile?.contacts?.telephone ?? null};
  }

  async function readAvatar(request) {
    const uid = actor(request);
    const id = request.data?.conversationId;
    if (typeof id !== "string" || !HASH.test(id)) invalid();
    const db = getDb();
    const thread = (await db.doc(`${ROOT}/${id}`).get()).data();
    if (!member(thread, uid) || thread.customerId !== uid ||
        !isCustomer((await db.doc("users/" + uid).get()).data())) denied();
    const manifest = await db.doc(`service_provider_public_media/${thread.providerId}`).get();
    const logo = manifest.get("logo");
    if (manifest.get("publicationState") !== "published" || typeof logo !== "string" || !NONCE.test(logo)) {
      return {base64: null};
    }
    try {
      const [bytes] = await bucket().file(publicPath(thread.providerId, logo)).download();
      return {base64: bytes.toString("base64")};
    } catch (failure) {
      if (Number(failure?.code) === 404) return {base64: null};
      throw failure;
    }
  }

  async function bindDevice(request) {
    const uid = actor(request);
    const token = str(request.data?.token, 400);
    if (!/^[\w:-]{20,400}$/.test(token)) invalid();
    const db = getDb();
    const user = (await db.doc("users/" + uid).get()).data();
    if (request.data?.release !== true && !isCustomer(user) && !eligibleProvider(user)) denied();
    const ref = db.doc(`service_conversation_devices/${digest(token)}`);
    const own = db.doc(`service_conversation_device_tokens/${uid}/tokens/${digest(token)}`);
    await db.runTransaction(async (tx) => {
      const previous = await tx.get(ref);
      if (request.data?.release === true) {
        if (previous.get("uid") === uid) tx.delete(ref);
        tx.delete(own);
      } else {
        const previousUid = previous.get("uid");
        if (previousUid && previousUid !== uid) {
          tx.delete(db.doc(`service_conversation_device_tokens/${previousUid}/tokens/${digest(token)}`));
        }
        tx.set(ref, {uid, updatedAt: timestamp(now())});
        tx.set(own, {token, updatedAt: timestamp(now())});
      }
    });
    return {ok: true};
  }

  async function deviceBelongsTo(db, token, uid) {
    return (await db.doc(`service_conversation_devices/${digest(token)}`).get()).get("uid") === uid;
  }
  async function boundDevices(db, uid) {
    const tokens = (await db.collection(`service_conversation_device_tokens/${uid}/tokens`).limit(30).get()).docs;
    const result = await Promise.all(tokens.map(async (row) => {
      const token = row.get("token");
      if (await deviceBelongsTo(db, token, uid)) return token;
      return null;
    }));
    return result.filter(Boolean);
  }
  async function removeDevice(db, uid, token) {
    const ref = db.doc(`service_conversation_devices/${digest(token)}`);
    const own = db.doc(`service_conversation_device_tokens/${uid}/tokens/${digest(token)}`);
    await db.runTransaction(async (tx) => {
      if ((await tx.get(ref)).get("uid") === uid) tx.delete(ref);
      tx.delete(own);
    });
  }
  return {send, action, readAttachment, callContact, readAvatar, bindDevice, deviceBelongsTo, boundDevices, removeDevice};
}

module.exports = {createServiceConversations, conversationId};
