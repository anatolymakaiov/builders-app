"use strict";

const {serviceFeature} = require("./service_tester_access");
const {sandboxVisible} = require("./service_billing_environment");

const {isDeepStrictEqual} = require("node:util");
const {COLLECTION, ID, hash, normalize} = require("./service_taxonomy");
const {PRIVATE, publicProviderProjection} = require("./service_provider_profiles");
const {RADII, ukPoint, miles, cell, cover, lookupPlaces} = require("./service_directory_geo");

const INDEX = "service_provider_directory_index";
const FLAGS = "feature_flags/stroyka_services";
const ENTITLEMENTS = "service_provider_entitlements";
const MAX_CANDIDATES = 360;
const MEDIA_ID = /^[a-f0-9]{32}$/;
const REASONS = new Set(["misleading", "contacts", "content", "claims", "fraud"]);
const validId = (value) => typeof value === "string" && ID.test(value);
const validProvider = (value) => typeof value === "string" && /^[A-Za-z0-9_-]{1,128}$/.test(value);
const compare = (a, b) => a < b ? -1 : a === b ? 0 : 1;
const millis = (value) => typeof value?.toMillis === "function" ? value.toMillis() : NaN;
const tidy = (value, limit) => typeof value === "string" ? value.trim().slice(0, limit) : "";
const languages = (value) => [...new Set(normalize(tidy(value, 160)).split(" ").filter(Boolean))];
const taxonomyLeaf = (entry) => entry?.active === true &&
  entry.type !== "category" && entry.type !== "subcategory";
const serviceAllowed = (entry, approvals, now) => entry?.policy !== "authorisation_required" ||
  (Number.isSafeInteger(approvals?.[entry.id]) && approvals[entry.id] > now);
const directoryEnabled = (flag) => serviceFeature(flag, "publicDirectory") &&
  serviceFeature(flag, "catalogue");

function listing(entitlement, now) {
  const expires = millis(entitlement?.listingExpiresAt);
  const started = entitlement?.listingStartsAt == null ? -Infinity : millis(entitlement.listingStartsAt);
  if ((entitlement?.productFamily && entitlement.productFamily !== "services") ||
      entitlement?.status !== "active" || entitlement.listing !== true ||
      !(started <= now && now < expires)) return null;
  const featuredUntil = millis(entitlement.featuredExpiresAt);
  const featuredStarts = entitlement.featuredStartsAt == null ? -Infinity :
    millis(entitlement.featuredStartsAt);
  return {expires, featured: entitlement.featured === true &&
    featuredStarts <= now && now < Math.min(featuredUntil, expires),
  };
}

function geocodedProviderPoint(record, publicTown) {
  return record?.town === publicTown && ukPoint(record?.area) ? record.area : null;
}

function namePrefixes(name) {
  const normalized = normalize(name);
  // Bound the index for long names while keeping word and full-name prefixes.
  const starts = normalized.split(" ").slice(0, 8).map((_, i) =>
    normalized.split(" ").slice(i).join(" "));
  return [...new Set(starts.flatMap((word) => Array.from(
    {length: Math.max(0, Math.min(40, word.length) - 1)}, (_, i) => word.slice(0, i + 2))))];
}

function publicReview(value) {
  if (value?.publicationState !== "published") return null;
  const rating = Number.isInteger(value.rating) && value.rating >= 1 && value.rating <= 5 ? value.rating : null;
  if (!rating) return null;
  return {rating, author: tidy(value.authorDisplayName, 80), text: tidy(value.text, 1200),
    ...(validId(value.serviceId) ? {serviceId: value.serviceId} : {}),
    ...(value.serviceName ? {serviceName: tidy(value.serviceName, 120)} : {}),
    ...(typeof value.response === "string" ? {response: tidy(value.response, 1200)} : {})};
}

function publicMedia(value, entitlement, now) {
  if (value?.publicationState !== "published") return {logo: null, cover: null, gallery: []};
  const valid = (id) => typeof id === "string" && MEDIA_ID.test(id);
  const logo = valid(value?.logo) ? value.logo : null;
  const expanded = entitlement.gallery === true && now < millis(entitlement.galleryExpiresAt);
  const cover = expanded && valid(value?.cover) ? value.cover : null;
  const gallery = expanded && Array.isArray(value?.gallery) ?
    [...new Set(value.gallery.filter(valid))].slice(0, 24) : [];
  return {logo, cover, gallery};
}

function matchedServices(projection, services, filters, termIds, approvals, now) {
  const matches = projection.serviceIds.map((id) => {
    const entry = services.get(id);
    if (taxonomyLeaf(entry)) return serviceAllowed(entry, approvals, now) ? entry : null;
    const replacement = services.get(entry?.replacementId);
    return taxonomyLeaf(replacement) && replacement.policy === entry?.policy &&
      serviceAllowed(replacement, approvals, now) ? replacement : null;
  }).filter((item) => item && (!filters.serviceId || item.id === filters.serviceId) &&
    (!filters.categoryId || item.rootId === filters.categoryId) &&
    (!filters.subcategoryId || item.parentId === filters.subcategoryId) &&
    (!filters.query || termIds.has(item.id) || termIds.has(item.rootId) ||
      termIds.has(item.parentId) || namePrefixes(projection.displayName).includes(filters.query)));
  return [...new Map(matches.map((entry) => [entry.id, entry])).values()];
}

function sortKey(row, sort = "distance") {
  const orderValue = sort === "rating" ? -(row.rating ?? 0) : row.distanceMiles ?? 0;
  return [0, orderValue,
    normalize(row.displayName), row.providerId];
}

function order(a, b) {
  for (let i = 0; i < a.length; ++i) {
    const result = compare(a[i], b[i]);
    if (result) return result;
  }
  return 0;
}

async function getDocs(db, refs, fields) {
  const docs = [];
  for (let i = 0; i < refs.length; i += 200) {
    docs.push(...await db.getAll(
      ...refs.slice(i, i + 200), ...(fields ? [{fieldMask: fields}] : [])));
  }
  return docs;
}

function createDirectory({db: getDb, error, clock = Date.now, timestamp,
  places = lookupPlaces, bucket, active}) {
  const invalid = (message = "Invalid directory input.") => { throw error("invalid-argument", message); };
  async function viewer(request, availability = false) {
    const uid = request.auth?.uid;
    if (!uid) throw error("unauthenticated", "Sign in required.");
    const db = getDb();
    const [person, flag] = await db.getAll(db.doc("users/" + uid), db.doc(FLAGS));
    const allowed = ["worker", "employer"].includes(person.get("role")) && active(person.data()) &&
      person.get("profileHold") !== true && person.get("accountOnHold") !== true &&
      directoryEnabled(flag);
    if (!allowed && !availability) throw error("permission-denied", "Directory unavailable.");
    return {uid, db, allowed, flag};
  }
  async function availability(request) {
    return {enabled: (await viewer(request, true)).allowed};
  }
  async function locality(request) {
    await viewer(request);
    const name = request.data?.name;
    if (typeof name !== "string" || !/^[\p{L}\p{M} .’'-]{2,80}$/u.test(name.trim())) invalid();
    try {
      return {items: await places(name.trim())};
    } catch (_) {
      throw error("unavailable", "Place lookup unavailable.");
    }
  }
  async function loadTaxonomy(db, ids) {
    const fields = ["active", "type", "name", "officialCode", "rootId", "parentId", "policy", "replacementId"];
    const collection = db.collection(COLLECTION);
    const docs = await getDocs(db, [...new Set(ids)].filter(validId).map((id) => collection.doc(id)), fields);
    const known = new Set(docs.map((doc) => doc.id));
    const extra = [...new Set(docs.map((doc) => doc.get("replacementId")))].filter((id) => validId(id) && !known.has(id));
    docs.push(...await getDocs(db, extra.map((id) => collection.doc(id)), fields));
    return new Map(docs.filter((doc) => doc.exists)
      .map((doc) => [doc.id, {...doc.data(), id: doc.id}]));
  }
  async function sync(providerId) {
    const db = getDb();
    const refs = ["users", PRIVATE, ENTITLEMENTS, INDEX].map((name) => db.collection(name).doc(providerId));
    const [identity, source, entitlement, previous, flags] = await db.getAll(...refs, db.doc(FLAGS));
    const projection = publicProviderProjection(providerId, identity.data(), source.data());
    const town = projection?.location?.countryCode === "GB" ? projection.location.townCity : "";
    let area = geocodedProviderPoint(previous.data(), town);
    if (projection?.inPerson && town && !area &&
        (entitlement.get("source") !== "gocardless_sandbox" || flags.get("sandboxBillingEnabled") === true) &&
        entitlement.get("status") === "active" &&
        entitlement.get("listing") === true && millis(entitlement.get("listingExpiresAt")) > clock()) {
      const cache = db.collection("service_directory_localities").doc(hash(normalize(town)));
      const stored = await cache.get();
      if (stored.exists && millis(stored.get("until")) > clock()) {
        area = stored.get("point");
      } else {
        const matches = (await places(town)).filter((match) =>
          [match.name, match.alternateName].some((name) =>
            typeof name === "string" && normalize(name) === normalize(town)));
        // Do not silently choose between different settlements with the same name.
        const point = matches.length === 1 ? {lat: matches[0].lat, lng: matches[0].lng} : null;
        area = ukPoint(point) ? point : null;
        await cache.set({point: area, until: timestamp(clock() + (area ? 30 : 1) * 86400000)});
      }
    }
    // Legacy records may have IDs but no selection summaries.
    const services = projection ? await loadTaxonomy(db, projection.serviceIds) : new Map();
    await db.runTransaction(async (tx) => {
      const [user, profile, rights, old] = await tx.getAll(...refs);
      const live = publicProviderProjection(providerId, user.data(), profile.data());
      const grant = rights.data();
      if (!live || grant?.status !== "active" || grant.listing !== true ||
          !Number.isFinite(millis(grant.listingExpiresAt))) {
        if (old.exists) tx.delete(old.ref);
        return;
      }
      // A newer event has its own trigger; don't apply an older locality or service set.
      if (!projection || !isDeepStrictEqual(live.location, projection.location) ||
          !isDeepStrictEqual(live.serviceIds, projection.serviceIds)) return;
      const keys = new Set(["all", ...namePrefixes(live.displayName).map((term) => "name:" + term)]);
      for (const entry of services.values()) {
        // Preserve source keys during a taxonomy merge so existing selections remain searchable.
        if (!taxonomyLeaf(entry) && !entry.replacementId) continue;
        keys.add("service:" + entry.id);
        if (validId(entry.rootId)) keys.add("service:" + entry.rootId);
        if (validId(entry.parentId)) keys.add("service:" + entry.parentId);
      }
      const coverage = [...(live.online ? ["online"] : []),
        ...(live.inPerson && ukPoint(area) ? [cell(area)] : [])];
      const next = {keys: coverage.flatMap((zone) => [...keys].sort().map((key) => zone + "|" + key)),
        town, area: ukPoint(area) ? area : null,
        expiresAt: grant.listingExpiresAt,
      };
      if (!old.exists || !isDeepStrictEqual(old.data(), next)) tx.set(old.ref, next);
    });
  }

  async function details(db, ids, now, viewerUid, flag) {
    const collections = ["users", PRIVATE, ENTITLEMENTS,
      "service_provider_review_summaries", "service_provider_public_media"];
    const [flags, snapshots] = await Promise.all([flag ?? db.doc(FLAGS).get(), getDocs(db, ids.flatMap((id) => collections.map((name) => db.collection(name).doc(id))))]);
    const rows = [];
    for (let i = 0; i < ids.length; i++) {
      const docs = snapshots.slice(i * collections.length, (i + 1) * collections.length);
      const rights = docs[2].data();
      if (!sandboxVisible(rights, flags, ids[i], viewerUid)) continue;
      const grant = listing(rights, now);
      const profile = grant && publicProviderProjection(ids[i], docs[0].data(), docs[1].data());
      if (!profile) continue;
      const summary = docs[3].data();
      const count = Number.isSafeInteger(summary?.publishedCount) && summary.publishedCount > 0
        ? summary.publishedCount : 0;
      const rating = count && typeof summary.publishedRating === "number" &&
        summary.publishedRating >= 1 && summary.publishedRating <= 5 ? summary.publishedRating : null;
      rows.push({profile, grant: {...grant, featured: grant.featured && docs[1].get("sponsoredSuspended") !== true},
        approvals: docs[1].get("authorizedServices"), rating, count, media: publicMedia(docs[4].data(), rights, now)});
    }
    return rows;
  }
  const brief = (item) => ({id: item.id, name: item.name,
    ...(item.officialCode ? {code: item.officialCode} : {})});

  async function search(request) {
    const {db, uid, flag} = await viewer(request);
    const input = request.data || {};
    const {categoryId, subcategoryId, serviceId, cursor, mode, origin, radius,
      sort = "distance"} = input;
    const serviceIds = Array.isArray(input.serviceIds) ? [...new Set(input.serviceIds)] : [];
    if ((input.serviceIds != null && !Array.isArray(input.serviceIds)) || serviceIds.length > 12 ||
        !serviceIds.every(validId) || (input.matchAny != null && typeof input.matchAny !== "boolean") ||
        (serviceIds.length && (categoryId || subcategoryId || serviceId))) invalid();
    if (![categoryId, subcategoryId, serviceId].every((value) => value == null || validId(value)) ||
        !["local", "online"].includes(mode) ||
        !["distance", "rating"].includes(sort) ||
        (mode === "local" && (!ukPoint(origin) || !RADII.has(radius))) ||
        (mode === "online" && (origin != null || radius != null)) ||
        (input.query != null && (typeof input.query !== "string" || input.query.length > 80)) ||
        (input.language != null && (typeof input.language !== "string" || input.language.length > 160)) ||
        (cursor != null && (typeof cursor !== "string" || cursor.length > 512))) invalid();
    const query = normalize(input.query ?? "");
    const language = normalize(input.language ?? "");
    if (query && (query.length < 2 || query.length > 40)) invalid();
    const filters = {mode, categoryId, subcategoryId, serviceId, serviceIds, matchAny: input.matchAny === true, query, language, sort,
      ...(mode === "local" ? {origin: {lat: origin.lat, lng: origin.lng}, radius} : {})};
    const sig = hash(JSON.stringify([uid, filters])).slice(0, 24);
    let after = null;
    if (cursor) {
      try {
        const [key, data] = JSON.parse(Buffer.from(cursor, "base64url").toString());
        if (key !== sig || !Array.isArray(data) || data.length !== 4 ||
            ![0, 1].includes(data[0]) || !Number.isFinite(data[1]) ||
            typeof data[2] !== "string" || !validProvider(data[3])) invalid();
        after = data;
      } catch (_) { invalid("Invalid page cursor."); }
    }
    const scope = serviceId || subcategoryId || categoryId;
    const terms = query ? (await db.collection(COLLECTION)
      .where("lookup", "array-contains", "a|s|" + query).orderBy("rank")
      .limit(31).select().get()).docs : [];
    if (terms.length > 30) throw error("resource-exhausted", "Refine the service search.");
    const termIds = new Set(terms.map((doc) => doc.id));
    const wanted = [...new Set([scope, ...serviceIds, ...termIds].filter(Boolean))];
    const aliases = [];
    for (let i = 0; i < wanted.length; i += 30) {
      aliases.push(db.collection(COLLECTION).where("replacementId", "in", wanted.slice(i, i + 30))
        .limit(61).select().get());
    }
    const previous = (await Promise.all(aliases)).flatMap(page => page.docs);
    if (previous.length > 60) throw error("resource-exhausted", "Refine the service search.");
    const keys = serviceIds.length ? serviceIds.map((id) => "service:" + id) : scope ? ["service:" + scope] : query
      ? ["name:" + query, ...terms.map((doc) => "service:" + doc.id)] : ["all"];
    keys.push(...previous.map((doc) => "service:" + doc.id));
    if (subcategoryId && !serviceId) {
      const children = (await db.collection(COLLECTION).where("parentId", "==", subcategoryId)
        .where("active", "==", true).limit(201).select().get()).docs;
      if (children.length > 200) throw error("resource-exhausted", "Choose a specific service.");
      keys.push(...children.map((doc) => "service:" + doc.id));
    }
    const cells = mode === "online" ? ["online"] : cover(origin, radius);
    const lookup = cells.flatMap((area) => keys.map((key) => area + "|" + key));
    const now = clock();
    const candidates = new Map();
    const partitions = [];
    for (let i = 0; i < lookup.length; i += 30) partitions.push(lookup.slice(i, i + 30));
    for (let i = 0; i < partitions.length; i += 6) {
      const found = await Promise.all(partitions.slice(i, i + 6).map((part) =>
        db.collection(INDEX).where("keys", "array-contains-any", part)
          .where("expiresAt", ">", timestamp(now))
          .limit(MAX_CANDIDATES + 1).select("area", "town").get()));
      for (const page of found) for (const doc of page.docs) candidates.set(doc.id, doc.data());
      if (candidates.size > MAX_CANDIDATES) {
        throw error("resource-exhausted", "Refine the service search.");
      }
    }
    const within = new Map();
    for (const [id, row] of candidates) {
      if (!validProvider(id)) continue;
      if (mode === "online") within.set(id, null);
      else if (ukPoint(row.area) && miles(origin, row.area) <= radius) {
        within.set(id, miles(origin, row.area));
      }
    }
    const ids = [...within.keys()];
    const providers = details(db, ids, now, uid, flag);
    const [rows, catalogue] = await Promise.all([providers,
      serviceId && ids.length ? loadTaxonomy(db, [serviceId, ...previous.map((row) => row.id)]) :
        providers.then(list => loadTaxonomy(db, list.flatMap(({profile}) => profile.serviceIds)))]);
    const results = [];
    const availableLanguages = new Set();
    for (const {profile, grant, rating, count, media, approvals} of rows) {
      if (mode === "online" ? !profile.online : !profile.inPerson ||
          candidates.get(profile.providerId)?.town !== profile.location?.townCity) continue;
      let matched = matchedServices(profile, catalogue, filters, termIds, approvals, now);
      if (serviceIds.length) {
        matched = matched.filter((item) => serviceIds.includes(item.id));
        if (!filters.matchAny && !serviceIds.every((id) => matched.some((item) => item.id === id))) continue;
      }
      if (!matched.length) continue;
      for (const word of languages(profile.spokenLanguages)) availableLanguages.add(word);
      if (language && !language.split(" ").every((word) => languages(profile.spokenLanguages).includes(word))) continue;
      results.push({providerId: profile.providerId, displayName: profile.displayName,
        townCity: profile.location?.townCity ?? "", distanceMiles: within.get(profile.providerId),
        online: profile.online === true, spokenLanguages: profile.spokenLanguages ?? "",
        services: matched.slice(0, 4).map(brief), rating, reviewCount: count,
        logo: media.logo});
    }
    results.sort((a, b) => order(sortKey(a, sort), sortKey(b, sort)));
    const remaining = after ? results.filter((row) => order(sortKey(row, sort), after) > 0) : results;
    const items = remaining.slice(0, 16);
    const nextCursor = remaining.length > items.length ? Buffer.from(
      JSON.stringify([sig, sortKey(items.at(-1), sort)])).toString("base64url") : null;
    return {items, nextCursor, availableLanguages: [...availableLanguages].sort()};
  }
  async function reviewPage(db, id, cursor) {
    const collection = db.collection("service_provider_published_reviews").doc(id).collection("entries");
    let query = collection.where("publicationState", "==", "published")
      .orderBy("publishedAt", "desc").limit(21);
    if (cursor != null) {
      if (!validProvider(cursor)) invalid();
      const doc = await collection.doc(cursor).get();
      if (!doc.exists || !doc.get("publishedAt")) {
        throw error("aborted", "Review page changed. Reload the profile.");
      }
      query = query.startAfter(doc);
    }
    const page = (await query.get()).docs;
    return {items: page.slice(0, 20).flatMap((doc) => {
      const result = publicReview(doc.data());
      return result ? [{...result, reviewId: doc.id}] : [];
    }), nextCursor: page.length > 20 ? page[19].id : null};
  }
  async function listReviews(request) {
    const {db, uid, flag} = await viewer(request);
    const {providerId, cursor} = request.data || {};
    if (!validProvider(providerId)) invalid();
    if (!await visibleProfile(db, providerId, clock(), uid, flag)) {
      throw error("not-found", "Profile unavailable.");
    }
    return reviewPage(db, providerId, cursor);
  }
  async function visibleProfile(db, id, now, viewerUid, flag) {
    const [row] = await details(db, [id], now, viewerUid, flag);
    if (!row) return null;
    const catalogue = await loadTaxonomy(db, row.profile.serviceIds);
    const services = matchedServices(row.profile, catalogue, {}, new Set(), row.approvals, now).map(brief);
    return services.length ? {...row, services} : null;
  }
  async function profile(request, onView) {
    const {db, uid, flag} = await viewer(request);
    const id = request.data?.providerId;
    if (!validProvider(id)) invalid();
    const [row, reviews] = await Promise.all([visibleProfile(db, id, clock(), uid, flag), reviewPage(db, id)]);
    if (!row) throw error("not-found", "Profile unavailable.");
    if (onView) await onView(db, uid, id, "view").catch(() => {});
    const {displayName, bio, location, spokenLanguages, online, inPerson, contacts,
      providerType, professionalInfo, professionalDetails, professionalDocuments} = row.profile;
    return {providerId: id, displayName, bio, providerType, townCity: location?.townCity ?? "",
      ...(professionalInfo ? {professionalInfo} : {}),
      ...(professionalDetails ? {professionalDetails} : {}),
      ...(professionalDocuments?.length ? {professionalDocuments} : {}),
      spokenLanguages: spokenLanguages ?? "", online: online === true, inPerson: inPerson === true,
      contacts: contacts ?? {}, services: row.services, rating: row.rating, reviewCount: row.count,
      media: row.media, reviews: reviews.items, reviewCursor: reviews.nextCursor};
  }
  async function image(request) {
    const {db, uid, flag} = await viewer(request);
    const {providerId, id} = request.data || {};
    if (!validProvider(providerId) || typeof id !== "string" || !MEDIA_ID.test(id)) invalid();
    const row = await visibleProfile(db, providerId, clock(), uid, flag);
    if (!row || ![row.media.logo, row.media.cover, ...row.media.gallery].includes(id)) {
      throw error("not-found", "Image unavailable.");
    }
    // These are separately moderated, server-owned renditions, never draft photos.
    const file = bucket().file("service_provider_public_media/" + providerId + "/" + id);
    const [metadata] = await file.getMetadata();
    if (metadata.contentType !== "image/jpeg" || !(Number(metadata.size) <= 2 * 1024 * 1024)) {
      throw error("not-found", "Image unavailable.");
    }
    const [bytes] = await file.download({validation: "crc32c"});
    if (bytes.length > 2 * 1024 * 1024 || bytes[0] !== 255 || bytes[1] !== 216) {
      throw error("not-found", "Image unavailable.");
    }
    return {jpegBase64: bytes.toString("base64")};
  }
  async function report(request) {
    const {db, uid, flag} = await viewer(request);
    const {providerId, reason, note} = request.data || {};
    if (!validProvider(providerId) || !REASONS.has(reason) ||
        (note != null && (typeof note !== "string" || note.length > 600))) invalid();
    if (!await visibleProfile(db, providerId, clock(), uid, flag)) throw error("not-found", "Profile unavailable.");
    const day = new Date(clock()).toISOString().slice(0, 10);
    const limit = db.collection("service_provider_report_limits").doc(hash(uid));
    const ref = db.collection("service_provider_reports").doc(hash([uid, providerId, reason, day].join("|")));
    await db.runTransaction(async (tx) => {
      const [quota, existing] = await tx.getAll(limit, ref);
      if (existing.exists) return;
      const count = quota.get("day") === day ? quota.get("count") || 0 : 0;
      if (count >= 5) throw error("resource-exhausted", "Daily report limit reached.");
      tx.create(ref, {providerId, reporterId: uid, reason, note: tidy(note, 600),
        status: "pending", createdAt: timestamp(clock())});
      tx.set(limit, {day, count: count + 1});
    });
    return {submitted: true};
  }
  return {availability, viewer, locality, sync, search, profile, visibleProfile, listReviews, image, report};
}

module.exports = {createDirectory, listing, namePrefixes, order, sortKey, validProvider, serviceAllowed};
