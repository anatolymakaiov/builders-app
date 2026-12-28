"use strict";

const assert = require("node:assert/strict");
const fs = require("node:fs");
const test = require("node:test");
const {initializeApp, deleteApp} = require("firebase-admin/app");
const {getFirestore, Timestamp} = require("firebase-admin/firestore");
const {initializeTestEnvironment, assertFails} = require("@firebase/rules-unit-testing");
const {createDirectory, listing} = require("../service_directory");
const {lookupPlaces, miles, cell, cover} = require("../service_directory_geo");

const birmingham = {lat: 52.4797, lng: -1.9027};
const manchester = {lat: 53.4808, lng: -2.2426};
const NOW = Date.UTC(2026, 11, 11);
const stamp = Timestamp.fromMillis;
const ends = stamp(NOW + 86400000);

test("rating orders confirmed scores ahead of unrated organic results without removing sponsorship", () => {
  const {order, sortKey} = require("../service_directory");
  const rows = [
    {providerId: "unrated", displayName: "A", rating: null, distanceMiles: 1},
    {providerId: "rated", displayName: "B", rating: 4.4, distanceMiles: 7},
    {providerId: "sponsored", displayName: "C", rating: null, sponsored: true},
  ];
  const sort = (mode) => [...rows].sort((a, b) => order(sortKey(a, mode), sortKey(b, mode)))
    .map((row) => row.providerId);
  assert.deepEqual(sort("rating"), ["rated", "unrated", "sponsored"]);
  assert.deepEqual(sort("distance"), ["sponsored", "unrated", "rated"]);
});

test("miles and bounding cells cover the radius, including near cell edges", () => {
  assert.ok(miles(birmingham, manchester) > 70 && miles(birmingham, manchester) < 72);
  assert.ok(!cover(birmingham, 25).includes(cell(manchester)));
  assert.ok(cover(birmingham, 100).includes(cell(manchester)));
  for (const radius of [5, 10, 25, 50, 100]) {
    for (let y = -0.3; y < 0.3; y += 0.013) {
      for (let x = -0.3; x < 0.3; x += 0.02) {
        const point = {lat: birmingham.lat + y, lng: birmingham.lng + x};
        if (miles(birmingham, point) <= radius) {
          assert.ok(cover(birmingham, radius).includes(cell(point)));
        }
      }
    }
  }
});

test("locality lookup accepts settlements, not streets, and expiry is strict", async () => {
  const matches = await lookupPlaces("Birmingham", async (url) => {
    assert.equal(url.searchParams.get("q"), "Birmingham");
    return {ok: true, json: async () => ({result: [
      {name_1: "Birmingham", local_type: "City", latitude: 52.48, longitude: -1.9},
      {name_1: "High Street", local_type: "Named Road", latitude: 52.48, longitude: -1.9},
    ]})};
  });
  assert.deepEqual(matches.map((row) => row.name), ["Birmingham"]);
  assert.equal(listing({status: "active", listing: true, listingExpiresAt: stamp(NOW)}, NOW), null);
  assert.equal(listing({status: "active", listing: true, listingExpiresAt: ends,
    featured: true, featuredExpiresAt: stamp(NOW)}, NOW).featured, false);
});

test("directory uses indexed geography, relevancy, live grants and safe projection", {
  skip: !process.env.FIRESTORE_EMULATOR_HOST,
}, async () => {
  const projectId = "demo-stroyka-services";
  const app = initializeApp({projectId}, "directory");
  const db = getFirestore(app);
  const env = await initializeTestEnvironment({projectId,
    firestore: {rules: fs.readFileSync("firestore.rules", "utf8")}});
  const flags = db.doc("feature_flags/stroyka_services");
  const logo = "a".repeat(32), gallery = "b".repeat(32);
  let requestedImage;
  const directory = createDirectory({
    db: () => db, clock: () => NOW, timestamp: stamp,
    error: (code, message) => Object.assign(new Error(message), {code}),
    active: (user) => user && user.active !== false,
    places: async (name) => {
      assert.ok(!name.includes("Secret"));
      const known = {Birmingham: birmingham, Manchester: manchester,
        Solihull: {lat: 52.413, lng: -1.777}};
      return known[name] ? [{name, area: "", ...known[name]}] : [];
    },
    bucket: () => ({file: (path) => {
      requestedImage = path;
      return {getMetadata: async () => [{contentType: "image/jpeg", size: 4}],
        download: async () => [Buffer.from([255, 216, 255, 217])]};
    }}),
  });
  const call = (handler, uid, data = {}) => directory[handler]({auth: uid ? {uid} : null, data});
  async function provider(id, {town = "Birmingham", type = "ipaf_3a", featured = false,
    name = id, entitlement, state = "published", suspended = false, online = true} = {}) {
    await Promise.all([
      db.doc("users/" + id).set({role: "service_provider", active: !suspended,
        email: "private@example.test"}),
      db.doc("service_provider_accounts/" + id).set({providerId: id,
        providerType: "limited_company", displayName: name, publicationState: state,
        serviceIds: [type, type], location: {townCity: town, countryCode: "GB",
          lat: 0, lng: 0}, telephone: "0121 123 4567", publishTelephone: true,
        businessEmail: "private@example.test", bio: "Training provider",
        address: "Secret street", postcode: "B1 1AB", spokenLanguages: "English, Polski",
        online, inPerson: true, rating: 5}),
      db.doc("service_provider_entitlements/" + id).set(entitlement ??
        {status: "active", listing: true, listingExpiresAt: ends, featured, featuredExpiresAt: ends}),
    ]);
    await directory.sync(id);
  }
  const local = {mode: "local", origin: birmingham, radius: 25, serviceId: "ipaf_3a"};
  try {
    await env.clearFirestore();
    await Promise.all([
      db.doc("users/worker").set({role: "worker", active: true, location: "Manchester"}),
      db.doc("users/employer").set({role: "employer", active: true}),
      db.doc("users/notactive").set({role: "employer", active: false}),
      db.doc("service_taxonomy/ipaf_3a").set({active: true, type: "course",
        name: "Mobile Vertical", officialCode: "IPAF 3a", rootId: "training",
        parentId: "ipaf", lookup: ["a|s|3a", "a|s|ipaf 3a"], rank: "000001:ipaf_3a"}),
      db.doc("service_taxonomy/tax_cis").set({active: true, type: "service",
        name: "CIS Tax Refunds", rootId: "accounting", parentId: "tax",
        lookup: ["a|s|cis", "a|s|cross"], rank: "000002:tax_cis"}),
      db.doc("service_taxonomy/training").set({type: "category", active: true,
        lookup: ["a|s|cross"], rank: "000003:training"}),
    ]);
    assert.deepEqual(await call("availability", "worker"), {enabled: false});
    await flags.set({catalogueEnabled: true, publicDirectoryEnabled: true});
    assert.deepEqual(await call("availability", "worker"), {enabled: true});
    assert.deepEqual(await call("availability", "employer"), {enabled: true});
    await assert.rejects(call("search", "notactive", local), {code: "permission-denied"});
    await assert.rejects(call("search", "", local), {code: "unauthenticated"});
    assert.equal((await call("locality", "worker", {name: "Birmingham"})).items.length, 1);
    await provider("normal", {name: "Midlands Training"});
    await provider("sponsor_near", {name: "Alpha Training", featured: true});
    await provider("sponsor_next", {town: "Solihull", featured: true});
    await provider("sponsor_far", {town: "Manchester", featured: true});
    await provider("wrong_trade", {type: "tax_cis", featured: true});
    const multi = await call("search", "worker", {mode: "online", serviceIds: ["ipaf_3a", "tax_cis"], matchAny: false});
    assert.equal(multi.items.length, 0);
    const either = await call("search", "worker", {mode: "online", serviceIds: ["ipaf_3a", "tax_cis"], matchAny: true});
    assert.ok(either.items.some((row) => row.providerId === "wrong_trade"));
    assert.ok(either.items.some((row) => row.providerId === "normal"));
    assert.ok(either.availableLanguages.includes("english"));
    await provider("ineligible", {suspended: true});
    await provider("draft", {state: "draft"});
    await provider("expired", {entitlement: {status: "active", listing: true, listingExpiresAt: stamp(NOW)}});
    await provider("no_listing", {entitlement: {status: "active", listing: false, listingExpiresAt: ends}});
    let result = await call("search", "worker", local);
    assert.deepEqual(result.items.map((row) => row.providerId),
      ["sponsor_near", "normal", "sponsor_next"]);
    assert.equal(result.items[0].sponsored, undefined);
    assert.ok(result.items[2].distanceMiles > result.items[0].distanceMiles);
    assert.equal((await call("search", "employer", {...local, radius: 5})).items.length, 2);
    assert.deepEqual((await call("search", "employer", {...local, origin: manchester})).items
      .map((row) => row.providerId), ["sponsor_far"]);
    assert.deepEqual((await call("search", "worker", {mode: "online", query: "Midlands"})).items
      .map((row) => row.providerId), ["normal"]);
    assert.equal((await call("search", "worker", {mode: "online", query: "cross", language: "Polski"}))
      .items.length, 5);
    assert.equal((await call("search", "worker", {mode: "online", query: "3a", language: "Deutsch"}))
      .items.length, 0);
    assert.equal((await call("search", "worker", {mode: "online", query: "IPAF 3a"})).items.length, 4);
    await db.doc("service_provider_entitlements/sponsor_next").update({listingExpiresAt: stamp(NOW)});
    await assert.rejects(call("profile", "worker", {providerId: "sponsor_next"}), {code: "not-found"});
    assert.equal((await call("search", "employer", local)).items.some((row) => row.providerId === "sponsor_next"), false);
    await db.doc("service_provider_public_media/normal").set({logo, gallery: [gallery],
      publicationState: "pending", unpublishedStorageToken: "not public"});
    await assert.rejects(call("image", "worker", {providerId: "normal", id: logo}), {code: "not-found"});
    await db.doc("service_provider_public_media/normal").update({publicationState: "published"});
    await db.doc("service_provider_review_summaries/normal").set({publishedRating: 4.5,
      publishedCount: 2, hiddenReviewerId: "not public"});
    await db.doc("service_provider_published_reviews/normal/entries/good").set({
      publicationState: "published", rating: 4, authorDisplayName: "Customer", text: "Good job",
      email: "private@example.test", authorId: "unpublished-uid", publishedAt: stamp(NOW)});
    await db.doc("service_provider_published_reviews/normal/entries/hidden").set({
      publicationState: "pending", rating: 1, text: "Secret review"});
    const profile = await call("profile", "worker", {providerId: "normal"});
    assert.deepEqual(profile.contacts, {telephone: "0121 123 4567"});
    assert.deepEqual(profile.media, {logo, cover: null, gallery: []});
    assert.deepEqual(profile.reviews, [{reviewId: "good", rating: 4, author: "Customer", text: "Good job"}]);
    await Promise.all(Array.from({length: 20}, (_, i) =>
      db.doc("service_provider_published_reviews/normal/entries/page_" + i).set({
        publicationState: "published", rating: 4, text: "Published",
        publishedAt: stamp(NOW + (i + 1) * 1000),
      })));
    const firstPage = await call("profile", "worker", {providerId: "normal"});
    assert.ok(firstPage.reviewCursor);
    const rest = await call("listReviews", "employer",
      {providerId: "normal", cursor: firstPage.reviewCursor});
    assert.equal(rest.items.length, 1);
    assert.equal(rest.items[0].reviewId, "good");
    assert.doesNotMatch(JSON.stringify(profile), /Secret|private@|B1 1AB|unpublished|hiddenReviewer/);
    await assert.rejects(call("image", "worker", {providerId: "normal", id: gallery}), {code: "not-found"});
    await call("image", "worker", {providerId: "normal", id: logo});
    assert.equal(requestedImage, "service_provider_public_media/normal/" + logo);
    await db.doc("service_provider_entitlements/normal").update({
      gallery: true, galleryExpiresAt: ends,
    });
    assert.deepEqual((await call("profile", "worker", {providerId: "normal"})).media.gallery, [gallery]);
    const reporter = env.authenticatedContext("worker").firestore();
    await assertFails(reporter.collection("service_provider_directory_index").get());
    await assertFails(reporter.doc("service_provider_reports/test").set({status: "approved"}));
    await call("report", "worker", {providerId: "normal", reason: "contacts", note: "Wrong number"});
    await call("report", "worker", {providerId: "normal", reason: "contacts", note: "duplicate"});
    assert.equal((await db.collection("service_provider_reports").get()).size, 1);
    await assertFails(reporter.collection("service_provider_reports").get());
    for (let i = 0; i < 17; i++) await provider("paging_" + i);
    result = await call("search", "worker", {mode: "online", serviceId: "ipaf_3a"});
    assert.equal(result.items.length, 16);
    assert.ok(result.nextCursor);
    await assert.rejects(call("search", "employer", {mode: "online",
      serviceId: "ipaf_3a", cursor: result.nextCursor}), {code: "invalid-argument"});
    const next = await call("search", "worker", {mode: "online",
      serviceId: "ipaf_3a", cursor: result.nextCursor});
    const all = [...result.items, ...next.items];
    assert.equal(new Set(all.map((row) => row.providerId)).size, 20);
    assert.ok(all.every((row) => row.distanceMiles === null));
  } finally {
    await env.clearFirestore();
    await env.cleanup();
    await deleteApp(app);
  }
});
