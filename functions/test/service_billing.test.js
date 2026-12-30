"use strict";

const assert = require("node:assert/strict");
const fs = require("node:fs");
const test = require("node:test");
const {createHmac, timingSafeEqual} = require("node:crypto");
const {initializeApp, deleteApp} = require("firebase-admin/app");
const {getFirestore, Timestamp} = require("firebase-admin/firestore");
const {initializeTestEnvironment, assertFails} = require("@firebase/rules-unit-testing");
const {createServiceBilling, approvedCheckout} = require("../service_billing");
const {plans, calendarMonth} = require("../service_billing_plans");
const {listing, createDirectory} = require("../service_directory");
const {billState} = require("../service_billing_state");
const {stageOrigin} = require("../service_billing_environment");

const date = (day) => Date.parse(day);
const stamp = Timestamp.fromMillis;
const origin = "https://sandbox.stroyka.test";
const key = "example-local-webhook-key";
const sign = (body) => createHmac("sha256", key).update(body).digest("hex");
const verify = (body, signature, secret) =>
  secret === key && typeof signature === "string" && signature.length === 64 &&
  timingSafeEqual(Buffer.from(sign(body)), Buffer.from(signature));

test("canonical plans, dates, feature matrix and strict Sandbox links", () => {
  assert.deepEqual(plans().map((p) => [p.id, p.amountPence, p.features.statistics, p.features.sponsored]),
    [["service_basic", 1900, false, false], ["service_professional", 3900, true, false],
      ["service_featured", 7900, true, true]]);
  assert.equal(calendarMonth("2027-01-31"), "2027-02-28");
  assert.equal(calendarMonth("2028-01-31"), "2028-02-29");
  assert.equal(approvedCheckout("https://pay.gocardless.com/billing"), null);
  assert.equal(approvedCheckout("https://pay-sandbox.gocardless.com@other.test/"), null);
  assert.ok(approvedCheckout("https://pay-sandbox.gocardless.com/billing"));
  assert.equal(stageOrigin(origin, "builder-jobs-app"), null);
  assert.equal(stageOrigin("https://www.stroyka.uk", "demo"), null);
  assert.equal(stageOrigin("https://sandbox.stroyka.test/login", "demo"), null);
  assert.equal(stageOrigin(origin, "demo"), null);
  assert.equal(stageOrigin("https://stroyka-staging.web.app", "stroyka-staging"), "https://stroyka-staging.web.app");
  assert.equal(stageOrigin("https://stroyka-staging.web.app", "other-staging"), null);
  assert.equal(stageOrigin("https://stroyka-staging.web.app", "builder-jobs-app"), null);
  assert.equal(stageOrigin("https://demo-staging.web.app", "demo-staging"), null);
  assert.equal(stageOrigin("https://stroyka-staging.web.app/", "stroyka-staging"), null);
  const sub = {id: "SB123", status: "active", links: {mandate: "MD123"}};
  const contract = plans()[0];
  const input = {bill: {contract}, subscription: sub,
    mandate: {status: "active"}, now: date("2027-01-05")};
  const paid = {id: "PM123", charge_date: "2027-01-01", amount: 1900, currency: "GBP",
    links: {subscription: sub.id, mandate: "MD123"}, status: "paid_out"};
  assert.equal(billState({...input, payments: [paid]}).status, "active");
  assert.equal(billState({...input, payments: [{...paid, amount: 7900}]}).status, "pending");
  assert.equal(billState({...input, payments: [{...paid, links: {subscription: "SBOTHER"}}]}).status, "pending");
  assert.equal(billState({...input, payments: [{...paid, status: "charged_back"}]}).status, "past_due");
  assert.equal(billState({...input, payments: [paid], now: date("2027-02-01")}).status, "expired");
  const early = billState({...input, payments: [paid], now: date("2026-12-29")});
  assert.equal(early.status, "pending");
  assert.equal(early.coverage.start, date("2027-01-01"));
  assert.equal(early.coverage.end, date("2027-02-01"));
  const nextPaid = {...paid, id: "PM124", charge_date: "2027-02-01"};
  const overlapping = billState({...input, payments: [paid, nextPaid]});
  assert.equal(overlapping.status, "active");
  assert.equal(overlapping.coverage.paymentId, paid.id);
});

function fakeSandbox() {
  const objects = new Map(), operations = new Map(), checkoutRequests = [];
  let calls = 0;
  function write(path, payload, idempotency) {
    calls++;
    if (operations.has(idempotency)) return operations.get(idempotency);
    let result;
    if (path === "/payments") {
      const id = "PMADJ" + objects.size;
      const item = {...payload.payments,id,status:"pending_submission"};
      objects.set(id,item);
      result = {payments:item};
    } else if (path === "/billing_requests") {
      const id = "BRQ" + (objects.size + 1);
      const request = {id, status: "pending", metadata: payload.billing_requests.metadata, links: {}};
      objects.set(id, request);
      checkoutRequests.push(id);
      result = {billing_requests: request};
    } else if (path === "/billing_request_flows") {
      result = {billing_request_flows: {authorisation_url: "https://pay-sandbox.gocardless.com/billing/test"}};
    } else if (path === "/subscriptions") {
      const id = "SB" + (objects.size + 1);
      const data = payload.subscriptions;
      assert.equal(data.interval_unit, "monthly");
      assert.equal(Object.keys(data.metadata).length, 3);
      const sub = {id, ...data, status: "active", upcoming_payments: []};
      objects.set(id, sub);
      result = {subscriptions: sub};
    } else if (path.endsWith("/actions/cancel")) {
      const object = objects.get(path.split("/")[2]);
      object.status = "cancelled";
      result = {[path.split("/")[1]]: object};
    } else {
      throw Error("Unmocked write " + path);
    }
    operations.set(idempotency, result);
    return result;
  }
  return {objects, checkoutRequests, calls: () => calls,
    get: async (path) => {
      calls++;
      if (path.startsWith("/payments?")) {
        const id = new URL("https://example.test" + path).searchParams.get("subscription");
        return {payments: [...objects.values()].filter((item) => item.links?.subscription === id)};
      }
      const [collection, id] = path.split("/").slice(1);
      return {[collection]: objects.get(id)};
    },
    post: async (...args) => write(...args),
  };
}

test("local Sandbox contract: mandates, confirmed charges, plan changes and administrator grants", {
  skip: !process.env.FIRESTORE_EMULATOR_HOST,
}, async () => {
  const projectId = "demo-stroyka-services";
  const app = initializeApp({projectId}, "services-billing");
  const db = getFirestore(app);
  const env = await initializeTestEnvironment({projectId,
    firestore: {rules: fs.readFileSync("firestore.rules", "utf8")}});
  const remote = fakeSandbox();
  let clock = date("2027-01-02");
  const active = (value) => value && value.active !== false;
  const error = (code, message) => Object.assign(Error(message), {code});
  const now = () => clock;
  let sandboxOrigin = null;
  const billing = createServiceBilling({db: () => db, api: () => remote, stamp,
    error, verify, now, active, checkoutOrigin: () => sandboxOrigin, returnUrl: () => origin});
  const production = createServiceBilling({db: () => db, api: () => remote, stamp,
    error, verify, now, active, checkoutOrigin: () => sandboxOrigin, returnUrl: () => origin,
    productionTest: true});
  const directory = createDirectory({db: () => db, error, active, timestamp: stamp, clock: now});
  const fh = db.doc("feature_flags/stroyka_services");
  const rec = db.doc("service_provider_billing/owner");
  const rights = db.doc("service_provider_entitlements/owner");
  const req = (uid, data = {}, web = true) => ({auth: uid ? {uid} : null, data,
    rawRequest: {get: () => web ? origin : undefined}});
  const start = (id, version = 1, web = true) =>
    billing.start(req("owner", {planId: id, version, accepted: true}, web));
  const grant = () => rights.get().then((doc) => doc.data());
  async function event(id, type, links, action = "created") {
    const raw = Buffer.from(JSON.stringify({events: [{id, resource_type: type, action, links}]}));
    return billing.webhook(raw, sign(raw), key);
  }
  function fulfil(requestId, id) {
    const object = remote.objects.get(requestId);
    object.status = "fulfilled";
    object.links = {mandate_request_mandate: id, customer: "CU" + id};
    remote.objects.set(id, {id, scheme: "bacs", status: "active",
      links: {customer: "CU" + id}, next_possible_charge_date: "2027-01-10"});
  }
  function payment(id, subscription, chargeDate, status) {
    const sub = remote.objects.get(subscription);
    const row = {id, charge_date: chargeDate, status, amount: sub.amount, currency: "GBP",
      links: {subscription, mandate: sub.links.mandate}};
    remote.objects.set(id, row);
    return row;
  }
  async function prepare(uid) {
    await db.doc("users/" + uid).set({role: "service_provider", active: true});
    await db.doc("service_provider_accounts/" + uid).set({providerId: uid, onboardingComplete: true,
      providerType: "sole_trader", publicationState: "published", displayName: "Training",
      serviceIds: ["test_course"], online: true});
  }
  try {
    await env.clearFirestore();
    await Promise.all([prepare("owner"), prepare("grantee"), prepare("trial-owner"),
      db.doc("users/admin").set({role: "admin"}),
      db.doc("users/employer").set({role: "employer", active: true,
        billing: {planId: "growth", subscriptionStatus: "active"}}),
      db.doc("service_taxonomy/test_course").set({active: true, name: "Test course", type: "course"}),
      fh.set({providerOnboardingEnabled: true, catalogueEnabled: true, publicDirectoryEnabled: true}),
    ]);
    const status = () => billing.status(req("owner"));
    const trial = await billing.startTrial(req("trial-owner", {planId: "service_featured", version: 1, accepted: true}));
    assert.equal(trial.status, "trial");
    assert.equal(trial.entitled, true);
    assert.equal(trial.accessGrant.kind, "trial");
    assert.equal(trial.accessGrant.endsAt, Date.parse(calendarMonth(new Date(clock).toISOString().slice(0, 10))) + (clock % 86400000));
    assert.equal(remote.calls(), 0);
    await billing.cancelTrial(req("trial-owner"));
    await assert.rejects(billing.startTrial(req("trial-owner", {planId: "service_basic", version: 1, accepted: true})), {code: "failed-precondition"});
    sandboxOrigin = origin;
    assert.equal((await status()).sandboxCheckout, false);
    await assert.rejects(start("service_basic"), {code: "permission-denied"});
    await fh.update({sandboxBillingEnabled: true});
    await fh.update({sandboxTesterUids: ["owner"], sandboxTestProviderUids: ["owner"]});
    const internalRequest = req("owner", {nativeSandboxTest: true}, false);
    assert.equal((await production.status(internalRequest)).sandboxCheckout, false);
    assert.equal((await production.status(req("owner", {}, false))).sandboxCheckout, false);
    await fh.update({sandboxNativeInternalTestingEnabled: true});
    assert.equal((await production.status(internalRequest)).sandboxCheckout, true);
    // Store/native clients may omit the legacy hint. It is not proof of access.
    const mobile = req("owner", {}, false);
    assert.equal((await production.status({...internalRequest,rawRequest:{get:()=>"https://invalid.example"}})).sandboxCheckout, false);
    const ready = await production.status(mobile);
    assert.equal(ready.sandboxCheckout, true);
    assert.equal(ready.canStart, true);
    assert.equal(ready.sandboxTrialAvailable, true);
    assert.deepEqual(ready.plans.map(p=>p.id), ["service_basic","service_professional","service_featured"]);
    const foreign = {...internalRequest,rawRequest:{get:()=>"https://other.example"}};
    assert.equal((await production.status(foreign)).sandboxCheckout,false);
    assert.equal((await production.status({...internalRequest,rawRequest:{get:()=>"null"}})).sandboxCheckout,false);
    await assert.rejects(production.start(foreign),{code:"permission-denied"});
    await assert.rejects(production.change(foreign),{code:"permission-denied"});
    await assert.rejects(production.start(req("grantee",{},false)),{code:"permission-denied"});
    assert.equal(remote.calls(), 0);
    assert.equal((await production.status(req("grantee", {nativeSandboxTest: true}, false))).sandboxCheckout, false);
    assert.equal((await billing.status(internalRequest)).sandboxCheckout, false);
    await fh.update({sandboxTesterUids: [], sandboxTestProviderUids: [], sandboxNativeInternalTestingEnabled: false});
    await assert.rejects(billing.startTrial(req("owner", {planId: "service_basic", version: 1, accepted: true})), {code: "failed-precondition"});
    await assert.rejects(start("service_basic", 1, false), {code: "permission-denied"});
    await assert.rejects(billing.status(req("employer")), {code: "permission-denied"});
    await assert.rejects(billing.start(req("owner", {planId: "growth", version: 1, accepted: true})),
      {code: "invalid-argument"});
    assert.equal((await start("service_basic")).checkoutUrl, "https://pay-sandbox.gocardless.com/billing/test");
    const br = remote.checkoutRequests[0];
    assert.equal((await start("service_basic")).checkoutUrl, "https://pay-sandbox.gocardless.com/billing/test");
    assert.equal(remote.checkoutRequests.length, 1);
    assert.equal((await status()).status, "pending");
    assert.equal(listing(await grant(), clock), null);
    assert.equal(await billing.webhook(Buffer.from("{}"), "x".repeat(64), key), 401);
    assert.equal(await event("EV001", "billing_requests", {billing_request: br}), 204);
    assert.equal((await status()).status, "pending");
    fulfil(br, "MD101");
    await rec.update({trialUsedAt: stamp(clock - 5 * 86400000)});
    remote.objects.get("MD101").status = "pending_submission";
    await event("EV002", "billing_requests", {billing_request: br}, "fulfilled");
    const original = (await rec.get()).get("subscriptionId");
    assert.ok(original);
    assert.equal((await status()).sandboxTrialAvailable, false);
    assert.equal((await status()).entitled, true);
    const initialEnd = (await status()).accessGrant.endsAt;
    remote.objects.get("MD101").status = "submitted";
    await billing.refresh(req("owner"));
    assert.equal(remote.objects.get(original).start_date,"2027-02-02");
    assert.equal((await rec.get()).get("subscriptionId"), original);
    assert.equal((await status()).accessGrant.endsAt, initialEnd);
    assert.equal((await status()).status, "trial");
    remote.objects.get("MD101").status = "active";
    await billing.refresh(req("owner"));
    assert.equal((await rec.get()).get("mandateStatus"), "active");
    assert.equal((await status()).sandboxTrialAvailable, false);
    assert.equal((await status()).accessGrant.startsAt, clock);
    await event("EV002A", "mandates", {mandate: "MD101"}, "active");
    let organic = (await rec.get()).get("subscriptionId");
    assert.ok(organic.startsWith("SB"));
    assert.equal(remote.objects.get(organic).start_date, "2027-02-02");
    assert.equal((await status()).status, "trial");
    assert.equal((await status()).canChange, true);
    assert.equal((await status()).changeDate, "2027-02-02");
    const originalEnd = (await status()).accessGrant.endsAt;
    await fh.update({sandboxTesterUids: ["owner","employer"], sandboxTestProviderUids: ["owner"], sandboxNativeInternalTestingEnabled: true});
    const trialMobile = await production.status(mobile);
    assert.equal(trialMobile.canStart,false);
    assert.equal(trialMobile.canCancel,true);
    assert.equal(trialMobile.canChange,true);
    assert.deepEqual(trialMobile.quotes,(await production.status(internalRequest)).quotes);
    assert.equal(Object.keys(trialMobile.quotes).length,2);

    for (const id of ["service_professional","service_featured","service_basic"]) {
      const before = await production.status(mobile);
      assert.equal(before.quotes[id].amount,0);
      const after = await production.change(req("owner",{planId:id,version:1,accepted:true,
        date:before.changeDate,review:before.quotes[id].review},false));
      assert.equal(after.currentPlan.id,id);
      assert.equal(after.accessGrant.endsAt,originalEnd);
      assert.equal(remote.objects.get(organic).status,"cancelled");
      organic = (await rec.get()).get("subscriptionId");
      assert.equal(remote.objects.get(organic).start_date,"2027-02-02");
    }
    // A date mismatch must leave the active trial and mandate untouched.
    await assert.rejects(billing.change(req("owner", {planId:"service_featured", version:1,
      accepted:true, date:"2027-02-01"})), {code:"failed-precondition"});
    assert.equal((await grant()).source, "gocardless_sandbox");
    assert.ok(listing(await grant(), clock));
    await assert.rejects(billing.cancelTrial(req("owner")), {code: "failed-precondition"});
    clock = date("2027-02-02");
    assert.equal(listing(await grant(), clock), null);
    remote.objects.get(organic).upcoming_payments = [{charge_date: "2027-03-02", amount: 1900}];
    const first = payment("PM101", organic, "2027-02-02", "confirmed");
    await event("EV003", "payments", {payment: first.id}, "confirmed");
    const calls = remote.calls();
    await event("EV003", "payments", {payment: first.id}, "confirmed");
    assert.equal(remote.calls(), calls);
    assert.equal((await status()).status, "active");
    assert.equal((await grant()).statistics, false);
    assert.equal((await grant()).gallery, false);
    assert.equal(listing(await grant(), clock).featured, false);
    await fh.update({sandboxBillingEnabled: false});
    assert.equal((await status()).entitled, false);
    await assert.rejects(directory.profile(req("employer", {providerId: "owner"})), {code: "not-found"});
    await fh.update({sandboxBillingEnabled: true});
    assert.equal((await directory.profile(req("employer", {providerId: "owner"}))).providerId, "owner");
    const edit = {type: "price", planId: "service_basic", amountPence: 2100, reason: "New terms only"};
    await assert.rejects(billing.changeAdmin(req("owner", edit)), {code: "permission-denied"});
    await billing.changeAdmin(req("admin", edit));
    assert.equal((await status()).currentPlan.amountPence, 1900);
    assert.equal((await status()).plans.find((p) => p.id === "service_basic").amountPence, 2100);

    const change = async (id, version, day) => billing.change(req("owner", {
      planId: id, version, accepted: true, date: day, review:(await status()).quotes[id]?.review,
    }));
    first.status = "failed";
    await event("EV004", "payments", {subscription: organic}, "failed");
    assert.equal((await status()).status, "past_due");
    assert.equal(listing(await grant(), clock), null);
    await event("EV005", "payments", {subscription: organic}, "confirmed");
    assert.equal((await status()).status, "past_due");
    first.status = "paid_out";
    await event("EV006", "payments", {subscription: organic}, "paid_out");
    const pendingUpgrade = await change("service_featured", 1, "2027-03-02");
    assert.equal(pendingUpgrade.currentPlan.id, "service_basic");
    const adjustment = (await rec.get()).get("adjustment");
    assert.equal(adjustment.amount,6000);
    assert.equal(remote.objects.get(organic).status,"active");
    remote.objects.get(adjustment.id).status = "confirmed";
    await event("EV006B","payments",{payment:adjustment.id},"confirmed");
    const upgraded = await status();
    assert.equal(upgraded.currentPlan.id, "service_featured");
    assert.equal(upgraded.nextPlan, null);
    assert.equal(upgraded.currentPlan.amountPence, 7900);
    assert.equal(remote.objects.get(organic).status, "cancelled");
    const featured = (await rec.get()).get("subscriptionId");
    assert.equal(remote.objects.get(featured).start_date, "2027-03-02");
    assert.equal((await grant()).featured, true);
    clock = date("2027-03-02");
    payment("PM102", featured, "2027-03-02", "confirmed");
    remote.objects.get(featured).upcoming_payments = [{charge_date: "2027-04-02", amount: 7900}];
    await event("EV007", "payments", {subscription: featured}, "confirmed");
    assert.equal(listing(await grant(), clock).featured, true);
    assert.equal((await grant()).statistics, true);
    await db.doc("service_provider_media/owner/items/photo").set({kind: "gallery"});
    await change("service_basic", 2, "2027-04-02");
    assert.equal((await grant()).gallery, true);
    assert.equal((await status()).quotes.service_featured.action,"undo");
    const restored = await change("service_featured",1,"2027-04-02");
    assert.equal(restored.nextPlan,null);
    assert.equal(restored.currentPlan.id,"service_featured");
    await change("service_basic",2,"2027-04-02");
    const downgraded = (await rec.get()).get("subscriptionId");
    clock = date("2027-04-02");
    payment("PM103", downgraded, "2027-04-02", "paid_out");
    await event("EV008", "payments", {subscription: downgraded}, "paid_out");
    assert.equal((await grant()).gallery, false);
    assert.equal((await grant()).statistics, false);
    assert.equal(listing(await grant(), clock).featured, false);
    assert.equal((await db.doc("service_provider_media/owner/items/photo").get()).exists, true);
    const cancelled = await production.cancel(mobile);
    assert.equal(cancelled.status, "cancelled");
    assert.equal(cancelled.entitled, true);
    assert.ok(listing(await grant(), clock));
    clock = date("2027-05-02");
    assert.equal(listing(await grant(), clock), null);
    assert.equal((await status()).status, "expired");
    assert.equal((await status()).canStart, true);
    const expiredMobile = await production.status(mobile);
    assert.equal(expiredMobile.reactivating, true);
    assert.equal(expiredMobile.sandboxTrialAvailable, false);
    assert.equal(expiredMobile.canStart, true);
    const hosted = await production.start(req("owner", {planId:"service_professional", version:1, accepted:true}, false));
    assert.equal(hosted.checkoutUrl, "https://pay-sandbox.gocardless.com/billing/test");
    await fh.update({sandboxTesterUids: [], sandboxTestProviderUids: [], sandboxNativeInternalTestingEnabled: false});
    const next = remote.checkoutRequests.at(-1);
    fulfil(next, "MD111");
    await event("EV009", "billing_requests", {billing_request: next}, "fulfilled");
    const reactivated = (await rec.get()).get("subscriptionId");
    assert.equal((await status()).sandboxTrialAvailable, false);
    assert.equal((await status()).status, "pending");
    assert.equal((await status()).entitled, false);
    payment("PM104", reactivated, "2027-05-02", "confirmed");
    await event("EV010", "payments", {subscription: reactivated}, "confirmed");
    assert.equal((await grant()).statistics, true);
    assert.equal(listing(await grant(), clock).featured, false);

    await billing.changeAdmin(req("admin", {type: "grant", providerId: "grantee", planId: "service_professional",
      kind: "complimentary", startsAt: clock, endsAt: clock + 100000, reason: "Isolated complimentary test"}));
    const grantee = await db.doc("service_provider_entitlements/grantee").get();
    assert.equal(grantee.get("source"), "complimentary");
    assert.equal(grantee.get("gallery"), true);
    assert.ok(listing(grantee.data(), clock));
    assert.equal(listing(grantee.data(), clock + 100000), null);
    assert.deepEqual((await db.doc("users/employer").get()).get("billing"),
      {planId: "growth", subscriptionStatus: "active"});
    const auth = env.authenticatedContext("owner").firestore();
    await assertFails(auth.doc(rec.path).get());
    await assertFails(auth.doc(rights.path).update({featured: true}));
    await assertFails(auth.doc("service_plan_catalogue/current").update({version: 99}));
    assert.doesNotMatch(JSON.stringify(await status()), /mandateId|billingRequestId|customerId|checkoutUrl|subscriptionId/);
  } finally {
    await env.clearFirestore();
    await env.cleanup();
    await deleteApp(app);
  }
});
