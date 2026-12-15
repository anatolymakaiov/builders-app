"use strict";

const {randomBytes} = require("node:crypto");
const {validProvider} = require("./service_directory");
const {PRIVATE, eligibleProvider} = require("./service_provider_profiles");
const {plain} = require("./service_taxonomy");

const ID = /^[a-f0-9]{32}$/;
const KINDS = ["logo", "cover", "gallery"];
const MAX_BYTES = 2 * 1024 * 1024;
const publicPath = (uid, id) => `service_provider_public_media/${uid}/${id}`;
const privatePath = (uid, id) => `service_provider_private_media/${uid}/${id}`;

function createServiceAdminMedia({db: getDb, bucket, active, error, stamp}) {
  const auth = (doc) => {
    if (!active(doc.data()) || doc.get("role") !== "admin" ||
        doc.get("profileHold") === true || doc.get("accountOnHold") === true) {
      throw error("permission-denied", "Administrator access required.");
    }
  };

  async function readJpeg(path) {
    const file = bucket().file(path);
    try {
      const [metadata] = await file.getMetadata();
      if (metadata.contentType !== "image/jpeg" || Number(metadata.size) > MAX_BYTES) throw new Error();
      const [bytes] = await file.download({validation: "crc32c"});
      if (bytes.length > MAX_BYTES || bytes[0] !== 255 || bytes[1] !== 216) throw new Error();
      return bytes;
    } catch (_) {
      throw error("not-found", "Review image unavailable or exceeds the public size limit.");
    }
  }

  return async (request) => {
    const uid = request.auth?.uid;
    if (!uid) throw error("unauthenticated", "Sign in required.");
    const {providerId, action, id, ids, reason} = request.data || {};
    if (!validProvider(providerId)) throw error("invalid-argument", "Invalid provider ID.");
    const db = getDb();
    const actor = db.collection("users").doc(uid);
    const provider = db.collection("users").doc(providerId);
    const account = db.collection(PRIVATE).doc(providerId);
    const items = db.collection("service_provider_media").doc(providerId).collection("items");
    const manifest = db.collection("service_provider_public_media").doc(providerId);
    const [admin, identity, profile] = await db.getAll(actor, provider, account);
    auth(admin);
    if (!eligibleProvider(identity.data()) || profile.get("providerId") !== providerId) {
      throw error("not-found", "Profile unavailable.");
    }
    if (action === "list") {
      const [media, previous] = await Promise.all([
        items.where("kind", "in", KINDS).limit(82).get(), manifest.get(),
      ]);
      const approved = previous.get("sourceById") || {};
      return {items: media.docs.filter((item) => KINDS.includes(item.get("kind")))
        .map((item) => ({id: item.id, kind: item.get("kind"),
        approved: Object.values(approved).includes(item.id)}))};
    }
    if (action === "preview") {
      if (typeof id !== "string" || !ID.test(id) ||
          !KINDS.includes((await items.doc(id).get()).get("kind"))) {
        throw error("not-found", "Review image unavailable.");
      }
      return {jpegBase64: (await readJpeg(privatePath(providerId, id))).toString("base64")};
    }
    if (action !== "publish" || !Array.isArray(ids) || ids.length > 26 || new Set(ids).size !== ids.length ||
        ids.some((value) => typeof value !== "string" || !ID.test(value)) || !plain(reason, 300)) {
      throw error("invalid-argument", "Invalid media selection.");
    }
    const refs = ids.map((value) => items.doc(value));
    const snapshots = refs.length ? await db.getAll(...refs) : [];
    const kinds = snapshots.map((doc) => doc.get("kind"));
    if (kinds.some((kind) => !KINDS.includes(kind)) ||
        kinds.filter((kind) => kind === "logo").length > 1 || kinds.filter((kind) => kind === "cover").length > 1 ||
        kinds.filter((kind) => kind === "gallery").length > 24) {
      throw error("invalid-argument", "Invalid media selection.");
    }
    const newMedia = {publicationState: "published", logo: null, cover: null, gallery: [], sourceById: {}};
    const objects = [];
    const dispose = (files) => Promise.all(files.map((file) => file.delete({ignoreNotFound: true}).catch(() => {})));
    try {
      for (const [i, source] of ids.entries()) {
        const bytes = await readJpeg(privatePath(providerId, source));
        const key = randomBytes(16).toString("hex");
        const object = bucket().file(publicPath(providerId, key));
        objects.push(object);
        // Private images were already decoded and re-encoded by the upload callable.
        await object.save(bytes, {resumable: false, metadata: {contentType: "image/jpeg", cacheControl: "private, no-store"}});
        newMedia.sourceById[key] = source;
        if (kinds[i] === "gallery") newMedia.gallery.push(key);
        else newMedia[kinds[i]] = key;
      }
      const replaced = await db.runTransaction(async (tx) => {
        const [moderator, owner, live, previous, ...media] = await tx.getAll(actor, provider, account, manifest, ...refs);
        auth(moderator);
        if (!eligibleProvider(owner.data()) || live.get("providerId") !== providerId ||
            live.get("publicationState") !== "published" || live.get("listingSuspended") === true ||
            media.some((item, i) => item.get("kind") !== kinds[i])) {
          throw error("failed-precondition", "Publish the current profile first and review the latest media.");
        }
        tx.set(manifest, newMedia);
        tx.create(db.collection("service_admin_audit").doc(), {actorUid: uid, action: "publishMedia",
          recordId: providerId, reason, approvedCount: ids.length, createdAt: stamp(Date.now())});
        return [previous.get("logo"), previous.get("cover"), ...(previous.get("gallery") || [])]
          .filter((key) => typeof key === "string" && ID.test(key));
      });
      await dispose(replaced.map((key) => bucket().file(publicPath(providerId, key))));
    } catch (failure) {
      // If commit confirmation was lost, never delete objects a live manifest still references.
      const live = await manifest.get().catch(() => null);
      if (live && !Object.keys(newMedia.sourceById).some((key) => live.get("sourceById")?.[key])) await dispose(objects);
      throw failure;
    }
    return {saved: true};
  };
}

async function removeRenditions(tx, manifest, deleted) {
  if (!deleted.length) return [];
  const doc = await tx.get(manifest);
  const value = doc.data();
  if (!value?.sourceById) return [];
  const ids = Object.keys(value.sourceById).filter((id) => deleted.includes(value.sourceById[id]));
  if (!ids.length) return [];
  for (const id of ids) delete value.sourceById[id];
  tx.set(manifest, {...value, logo: ids.includes(value.logo) ? null : value.logo,
    cover: ids.includes(value.cover) ? null : value.cover,
    gallery: (value.gallery || []).filter((id) => !ids.includes(id))});
  return ids;
}

module.exports = {createServiceAdminMedia, removeRenditions, publicPath};
