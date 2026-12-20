"use strict";

const {randomBytes} = require("node:crypto");
const {eligibleProvider, PRIVATE} = require("./service_provider_profiles");
const {serviceFeature} = require("./service_tester_access");
const {validDate} = require("./service_billing_plans");
const jpeg = require("jpeg-js");
const MAX = 3 * 1024 * 1024;
const ID = /^[a-f0-9]{32}$/;
const UID = /^[A-Za-z0-9_-]{1,128}$/;
const KINDS = new Set(["qualification", "membership", "registration", "licence", "certificate", "training", "other"]);

function clean(value, max, required = false) {
  if (value == null && !required) return "";
  if (typeof value !== "string" || value.length > max || /[\u0000-\u001f\u007f]/u.test(value) || (required && !value.trim())) throw Error("Invalid document details");
  return value.trim();
}

function details(data) {
  if (!KINDS.has(data.kind)) throw Error("Invalid document category");
  const issued = data.issued || "", expires = data.expires || "";
  if ((issued && !validDate(issued)) || (expires && !validDate(expires)) || (issued && expires && expires < issued)) throw Error("Invalid document dates");
  return {kind: data.kind, name: clean(data.name, 120, true), issuer: clean(data.issuer, 120),
    number: clean(data.number, 100), issued, expires, publish: data.publish === true};
}

function content(value, mime) {
  if (typeof value !== "string" || value.length > Math.ceil(MAX / 3) * 4 ||
      value.length % 4 || !/^[A-Za-z0-9+/]+={0,2}$/.test(value)) throw Error("Invalid document file");
  const bytes = Buffer.from(value, "base64");
  if (!bytes.length || bytes.length > MAX) throw Error("Document exceeds size limit");
  if (mime === "application/pdf" && bytes.subarray(0, 5).toString() === "%PDF-" &&
      bytes.subarray(-1024).includes(Buffer.from("%%EOF"))) return bytes;
  if (mime === "image/jpeg" && bytes[0] === 255 && bytes[1] === 216) {
    const decoded = jpeg.decode(bytes, {useTArray: true, maxResolutionInMP: 12, maxMemoryUsageInMB: 64, tolerantDecoding: false});
    return Buffer.from(jpeg.encode({data: decoded.data, width: decoded.width, height: decoded.height}, 85).data);
  }
  throw Error("Unsupported document file");
}

// Original files and identifiers never appear in the directory. Only a
// moderator-approved, owner-opted-in summary can be published.
function publicSummary(item) {
  if (item.publish !== true || item.status !== "published") return null;
  return {kind: item.kind, name: item.name, ...(item.issuer ? {issuer: item.issuer} : {}),
    ...(item.issued ? {issued: item.issued} : {}), ...(item.expires ? {expires: item.expires} : {})};
}

function createProviderDocuments({db: getDb, bucket, error, active, stamp}) {
  const denied = () => { throw error("permission-denied", "Document access denied."); };
  const invalid = () => { throw error("invalid-argument", "Invalid document or file (maximum 3 MB)."); };
  const missing = () => { throw error("not-found", "Document unavailable."); };
  const path = (uid, id) => `service_provider_documents_private/${uid}/${id}`;
  async function handle(request) {
    const uid = request.auth?.uid;
    if (!uid) denied();
    const input = request.data || {}, db = getDb();
    const provider = input.providerId ?? uid;
    if (typeof provider !== "string" || !UID.test(provider)) invalid();
    const identity = db.doc("users/" + uid), owner = db.doc("users/" + provider), account = db.doc(PRIVATE + "/" + provider);
    const flags = db.doc("feature_flags/stroyka_services");
    const authorize = (actor, person, profile, flag) => {
      const admin = active(actor.data()) && actor.get("role") === "admin";
      if (!eligibleProvider(person.data()) || profile.get("providerId") !== provider ||
          !serviceFeature(flag, "providerOnboarding") || !serviceFeature(flag, "catalogue") ||
          (!admin && (uid !== provider || profile.get("publicationState") === "suspended"))) denied();
      return admin;
    };
    const admin = authorize(...await db.getAll(identity, owner, account, flags));
    const items = db.collection("service_provider_documents").doc(provider).collection("items");
    const action = input.action;
    const safe = (doc) => { const {objectId, ...data} = doc.data(); return {id: doc.id, ...data}; };
    if (action === "list") return {items: (await items.limit(40).get()).docs.map(safe)};
    if (action !== "save" && (typeof input.id !== "string" || !ID.test(input.id))) invalid();
    if (action === "save" && input.id != null && (typeof input.id !== "string" || !ID.test(input.id))) invalid();
    const ref = items.doc(input.id || randomBytes(16).toString("hex"));
    if (action === "read") {
      const doc = await ref.get();
      if (!doc.exists || !ID.test(doc.get("objectId") ?? "")) missing();
      const [bytes] = await bucket().file(path(provider, doc.get("objectId"))).download();
      if (bytes.length > MAX) missing();
      return {mime: doc.get("mime"), bytes: bytes.toString("base64")};
    }
    if (admin ? action !== "moderate" : !["save", "remove"].includes(action)) denied();
    let fields, objectId, mime, object;
    if (action === "save") {
      try { fields = details(input); } catch (_) { invalid(); }
      if (input.bytes != null) {
        let bytes;
        mime = input.mime;
        try { bytes = content(input.bytes, mime); } catch (_) { invalid(); }
        objectId = randomBytes(16).toString("hex");
        object = bucket().file(path(provider, objectId));
        if (bytes.length > MAX) invalid();
        await object.save(bytes, {resumable: false, metadata: {contentType: mime, cacheControl: "private, no-store", contentDisposition: "attachment"}});
      }
    }
    let previous;
    try {
      previous = await db.runTransaction(async (tx) => {
        const [actor, person, profile, flag, before, all] = await Promise.all([
          tx.get(identity), tx.get(owner), tx.get(account), tx.get(flags), tx.get(ref), tx.get(items.limit(41)),
        ]);
        const moderator = authorize(actor, person, profile, flag);
        if (moderator !== admin) denied();
        if ((action !== "save" || input.id != null) && !before.exists) missing();
        if (before.exists && input.revision !== before.get("revision")) throw error("aborted", "Document changed. Reload and retry.");
        let next;
        if (action === "save") {
          if (!before.exists && (all.size >= 40 || !objectId)) invalid();
          next = {...fields, mime: mime || before.get("mime"), objectId: objectId || before.get("objectId"),
            status: fields.publish ? "pending" : "private", revision: (before.get("revision") || 0) + 1};
          tx.set(ref, next);
        } else if (action === "remove") {
          tx.delete(ref);
        } else {
          if (before.get("publish") !== true || !["pending", "published", "rejected"].includes(before.get("status")) ||
              !["published", "rejected"].includes(input.status)) invalid();
          next = {...before.data(), status: input.status, revision: before.get("revision") + 1};
          tx.set(ref, next);
          tx.create(db.collection("service_admin_audit").doc(), {actorUid: uid, action: "moderateDocument", recordId: provider, documentId: ref.id, status: input.status, createdAt: stamp(Date.now())});
        }
        const summaries = all.docs.filter((doc) => doc.id !== ref.id).map((doc) => publicSummary(doc.data())).filter(Boolean);
        const summary = next && publicSummary(next); if (summary) summaries.push(summary);
        tx.update(account, {publishedDocuments: summaries});
        return before.get("objectId");
      });
    } catch (e) {
      if (object && (await ref.get().catch(() => null))?.get("objectId") !== objectId) await object.delete({ignoreNotFound: true}).catch(() => {});
      throw e;
    }
    if (previous && (action === "remove" || objectId)) await bucket().file(path(provider, previous)).delete({ignoreNotFound: true}).catch(() => {});
    return {saved: true};
  }
  return handle;
}

module.exports = {createProviderDocuments, details, content, publicSummary};
