"use strict";

const {serviceFeature} = require("./service_tester_access");

const {createHash, randomBytes} = require("node:crypto");
const jpeg = require("jpeg-js");
const {PRIVATE, eligibleProvider} = require("./service_provider_profiles");
const {removeRenditions, publicPath} = require("./service_admin_media");

const MAX_BYTES = 3 * 1024 * 1024;
const MAX_GALLERY = 80;
const KINDS = ["logo", "cover", "gallery", "document"];
const mediaId = /^[a-f0-9]{32}$/;

function sanitizedImage(value) {
  if (typeof value !== "string" || value.length > Math.ceil(MAX_BYTES / 3) * 4 ||
      value.length % 4 !== 0 || !/^[A-Za-z0-9+/]+={0,2}$/.test(value)) return null;
  const bytes = Buffer.from(value, "base64");
  if (bytes.length < 128 || bytes.length > MAX_BYTES ||
      bytes[0] !== 255 || bytes[1] !== 216) return null;
  try {
    const decoded = jpeg.decode(bytes, {useTArray: true, maxResolutionInMP: 4,
      maxMemoryUsageInMB: 48, tolerantDecoding: false});
    if (decoded.width > 2000 || decoded.height > 2000) return null;
    // Do not carry EXIF/GPS, arbitrary app markers or user control of MIME forward.
    return Buffer.from(jpeg.encode({data: decoded.data, width: decoded.width,
      height: decoded.height}, 82).data);
  } catch (_) {
    return null;
  }
}

function createProviderMedia(getDb, getBucket, error, serverTime) {
  async function owner(request) {
    const uid = request.auth?.uid;
    if (!uid) throw error("unauthenticated", "Sign in required.");
    const db = getDb();
    const [user, account, flag] = await db.getAll(db.doc("users/" + uid),
      db.collection(PRIVATE).doc(uid), db.doc("feature_flags/stroyka_services"));
    if (!serviceFeature(flag, "providerOnboarding") || !serviceFeature(flag, "catalogue") ||
        !eligibleProvider(user.data()) || account.get("providerId") !== uid ||
        account.get("publicationState") === "suspended") {
      throw error("permission-denied", "Services account required.");
    }
    return {uid, db, account: account.ref, items: db.collection("service_provider_media").doc(uid)
      .collection("items")};
  }
  const storagePath = (uid, id) => "service_provider_private_media/" + uid + "/" + id;
  async function list(request) {
    const {items} = await owner(request);
    const docs = (await items.orderBy("createdAt").limit(MAX_GALLERY * 2 + 2).get()).docs;
    return {items: docs.map((doc) => ({id: doc.id, kind: doc.get("kind")}))};
  }
  async function read(request) {
    const {uid, items} = await owner(request);
    const id = request.data?.id;
    if (typeof id !== "string" || !mediaId.test(id)) throw error("invalid-argument", "Invalid image.");
    if (!(await items.doc(id).get()).exists) throw error("not-found", "Image unavailable.");
    const [bytes] = await getBucket().file(storagePath(uid, id)).download();
    if (bytes.length > MAX_BYTES * 2) throw error("data-loss", "Image unavailable.");
    return {jpegBase64: bytes.toString("base64")};
  }
  async function add(request) {
    const scope = await owner(request);
    const kind = request.data?.kind;
    if (!KINDS.includes(kind)) throw error("invalid-argument", "Invalid image kind.");
    const bytes = sanitizedImage(request.data?.jpegBase64);
    if (!bytes) throw error("invalid-argument", "Unsupported image.");
    const digest = createHash("sha256").update(bytes).digest("hex");
    const {uid, db, items, account} = scope;
    const id = randomBytes(16).toString("hex");
    const bucket = getBucket();
    const object = bucket.file(storagePath(uid, id));
    await object.save(bytes, {resumable: false, metadata: {
      contentType: "image/jpeg", cacheControl: "private, no-store",
    }});
    let old = {sources: [], renditions: []};
    // Only explicitly designated profile images. Directory authorization
    // remains mandatory even when a draft has prepared its renditions.
    const publish = request.data.publicPhoto === true && ["logo", "cover", "gallery"].includes(kind);
    const key = randomBytes(16).toString("hex");
    const rendition = bucket.file(publicPath(uid, key));
    try {
      if (publish) {
        if (bytes.length > 2 * 1024 * 1024) throw error("invalid-argument", "Profile photo too large.");
        await rendition.save(bytes, {resumable: false, metadata: {
          contentType: "image/jpeg", cacheControl: "private, no-store",
        }});
      }
      old = await db.runTransaction(async (tx) => {
        const [identity, profile, flag, existing] = await Promise.all([
          tx.get(db.doc("users/" + uid)), tx.get(account),
          tx.get(db.doc("feature_flags/stroyka_services")),
          tx.get(items.where("kind", "==", kind).limit(MAX_GALLERY)),
        ]);
        if (!eligibleProvider(identity.data()) || profile.get("providerId") !== uid ||
            profile.get("publicationState") === "suspended" ||
            !serviceFeature(flag, "providerOnboarding") || !serviceFeature(flag, "catalogue")) {
          throw error("permission-denied", "Services account required.");
        }
        const duplicate = existing.docs.find((doc) =>
          doc.get("kind") === kind && doc.get("digest") === digest);
        if (duplicate) return {duplicate: duplicate.id};
        if (["gallery", "document"].includes(kind) && existing.size >= MAX_GALLERY) {
          throw error("resource-exhausted", "Private media safety limit reached.");
        }
        const replaced = ["gallery", "document"].includes(kind) ? [] : existing.docs;
        const sources = replaced.map((doc) => doc.id);
        const manifest = db.collection("service_provider_public_media").doc(uid);
        let renditions = [];
        if (publish) {
          const previous = (await tx.get(manifest)).data();
          const value = previous || {publicationState: "published", logo: null, cover: null, gallery: [], sourceById: {}};
          if (value.publicationState !== "published") throw error("failed-precondition", "Media publication restricted.");
          if (kind === "gallery") {
            if (value.gallery.length >= 24) throw error("resource-exhausted", "Gallery full.");
            value.gallery.push(key);
          } else {
            if (value[kind]) {
              renditions.push(value[kind]);
              delete value.sourceById[value[kind]];
            }
            value[kind] = key;
          }
          value.sourceById[key] = id;
          tx.set(manifest, value);
        } else {
          renditions = await removeRenditions(tx, manifest, sources);
        }
        for (const doc of replaced) tx.delete(doc.ref);
        tx.create(items.doc(id), {kind, digest, createdAt: serverTime()});
        // Serialize uploads and edits even when the query result was empty.
        tx.update(account, {mediaUpdatedAt: serverTime()});
        return {sources, renditions};
      });
    } catch (failure) {
      // Do not destroy a committed upload after a lost transaction response.
      const live = await items.doc(id).get().catch(() => null);
      if (live?.exists) return {id, kind};
      if (live) {
        await object.delete({ignoreNotFound: true}).catch(() => {});
        if (publish) await rendition.delete({ignoreNotFound: true}).catch(() => {});
      }
      throw failure;
    }
    if (old.duplicate) {
      if (publish) await rendition.delete({ignoreNotFound: true});
      await object.delete({ignoreNotFound: true});
      return {id: old.duplicate, kind};
    }
    await Promise.all([...old.sources.map((oldId) => storagePath(uid, oldId)),
      ...old.renditions.map((id) => publicPath(uid, id))].map((path) =>
      bucket.file(path).delete({ignoreNotFound: true}).catch(() => {})));
    return {id, kind};
  }
  async function remove(request) {
    const {uid, db, items} = await owner(request);
    const id = request.data?.id;
    if (typeof id !== "string" || !mediaId.test(id)) throw error("invalid-argument", "Invalid image.");
    const old = await db.runTransaction(async (tx) => {
      const renditions = await removeRenditions(tx, db.collection("service_provider_public_media").doc(uid), [id]);
      tx.delete(items.doc(id));
      return renditions;
    });
    await Promise.all([storagePath(uid, id), ...old.map((key) => publicPath(uid, key))].map((path) =>
      getBucket().file(path).delete({ignoreNotFound: true})));
    return {removed: true};
  }
  return {list, read, add, remove};
}

// Called only after the account linker has authorized the target identity.
async function linkedProviderAvatar(db, bucket, uid) {
  const items = await db.collection("service_provider_media").doc(uid)
    .collection("items").where("kind", "==", "logo").limit(1).get();
  const item = items.docs[0];
  if (!item || !mediaId.test(item.id)) return null;
  const file = bucket.file("service_provider_private_media/" + uid + "/" + item.id);
  const [meta] = await file.getMetadata();
  if (meta.contentType !== "image/jpeg" || Number(meta.size) > MAX_BYTES * 2) return null;
  const [bytes] = await file.download();
  const source = jpeg.decode(bytes, {useTArray: true, maxResolutionInMP: 4, maxMemoryUsageInMB: 48});
  const size = 96;
  const crop = Math.min(source.width, source.height);
  const data = Buffer.alloc(size * size * 4);
  for (let y = 0; y < size; y++) for (let x = 0; x < size; x++) {
    const sx = Math.floor((source.width - crop) / 2 + x * crop / size);
    const sy = Math.floor((source.height - crop) / 2 + y * crop / size);
    const from = (sy * source.width + sx) * 4;
    data.set(source.data.subarray(from, from + 4), (y * size + x) * 4);
  }
  return Buffer.from(jpeg.encode({data, width: size, height: size}, 75).data).toString("base64");
}

// Legacy onboarding saved sanitised profile pictures before a listing existed.
// Never merge into an existing selection: it may have been moderated or cleared.
async function seedPublishedPhotos(db, bucket, uid) {
  const {publicProviderProjection} = require("./service_provider_profiles");
  const {listing} = require("./service_directory");
  const manifest = db.doc("service_provider_public_media/" + uid);
  if (!(await db.doc("service_provider_directory_index/" + uid).get()).exists ||
      (await manifest.get()).exists) return;
  const refs = ["users", PRIVATE, "service_provider_entitlements", "service_provider_directory_index"]
    .map((name) => db.collection(name).doc(uid));
  const eligible = ([user, account, grant, entry]) => entry.exists && grant.exists &&
    publicProviderProjection(uid, user.data(), account.data()) && listing(grant.data(), Date.now());
  if (!eligible(await db.getAll(...refs))) return;
  const query = db.collection("service_provider_media").doc(uid).collection("items")
    .where("kind", "in", ["logo", "cover", "gallery"]).limit(83);
  const items = (await query.get()).docs;
  if (!items.length || items.length > MAX_GALLERY + 2) return;
  const value = {publicationState:"published",logo:null,cover:null,gallery:[],sourceById:{}};
  const files = [];
  try {
    for (const item of items.sort((a,b)=>(b.get("createdAt")?.toMillis() || 0)-(a.get("createdAt")?.toMillis() || 0))) {
      const kind = item.get("kind");
      if (item.get("blocked") || item.get("hidden") || item.get("removed") || item.get("private") ||
          item.get("publicPhoto") === false || item.get("moderationStatus") || !mediaId.test(item.id) || (kind === "gallery" ? value.gallery.length >= 24 : value[kind])) continue;
      const [bytes] = await bucket.file("service_provider_private_media/"+uid+"/"+item.id).download({validation:"crc32c"});
      if (bytes.length > 2*1024*1024 || createHash("sha256").update(bytes).digest("hex") !== item.get("digest") ||
          !sanitizedImage(bytes.toString("base64"))) continue;
      const key=randomBytes(16).toString("hex");
      const copy=bucket.file(publicPath(uid,key));
      files.push(copy);
      await copy.save(bytes,{resumable:false,preconditionOpts:{ifGenerationMatch:0},metadata:{contentType:"image/jpeg",cacheControl:"private, no-store"}});
      value.sourceById[key]=item.id;
      if (kind === "gallery") value.gallery.push(key);
      else value[kind]=key;
    }
    if (!files.length) return;
    await db.runTransaction(async tx=>{
      const [previous,...live]=await tx.getAll(manifest,...refs);
      if(previous.exists || !eligible(live))return;
      const current=await tx.get(query);
      if(current.size!==items.length || items.some(item=>!current.docs.some(d=>d.id===item.id && item.updateTime.isEqual(d.updateTime)))) return;
      tx.create(manifest,value);
    });
  } finally {
    const live=await manifest.get();
    await Promise.all(files.filter(f=>!live.data()?.["sourceById"]?.[f.name.split("/").pop()])
      .map(f=>f.delete({ignoreNotFound:true})));
  }
}

module.exports = {seedPublishedPhotos, createProviderMedia, sanitizedImage, linkedProviderAvatar};
