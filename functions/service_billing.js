"use strict";

const {serviceFeature} = require("./service_tester_access");
const {sandboxTester} = require("./service_billing_environment");

const {randomUUID} = require("node:crypto");
const {quote} = require("./service_plan_changes");
const {hash, plain} = require("./service_taxonomy");
const {eligibleProvider, PRIVATE} = require("./service_provider_profiles");
const {billState, TERMINATED, MANDATE_ENDED} = require("./service_billing_state");
const {listing} = require("./service_directory");
const {PATH, plans, validAmount, validFeatures, DAY, ms, validDate, dateKey, entitlement, calendarMonth} =
  require("./service_billing_plans");

const BILL = "service_provider_billing";
const RIGHTS = "service_provider_entitlements";
const FLAGS = "feature_flags/stroyka_services";
const PROOF = "service_billing_webhook_events";
const KEY = "service_billing_provider_resources";
const ACTIONS = ["complimentary", "promotional", "testing"];
const leased = 115000;
const valId = (value) => typeof value === "string" && /^[A-Za-z0-9_-]{1,128}$/.test(value);
const valResource = (value, prefix) => typeof value === "string" && value.startsWith(prefix) &&
  /^[A-Z0-9]{3,45}$/u.test(value);
const baseEnabled = (flags) => serviceFeature(flags, "providerOnboarding") &&
  serviceFeature(flags, "catalogue");
const sandboxEnabled = (flags) => baseEnabled(flags) && flags.get("sandboxBillingEnabled") === true;
const ownerKey = (uid) => hash("stroyka-services:" + uid).slice(0, 32);
const meta = (uid, attempt) => ({family: "stroyka_services", owner: ownerKey(uid), attempt});
const ours = (item, uid, attempt) => item?.metadata?.family === "stroyka_services" &&
  item.metadata.owner === ownerKey(uid) && item.metadata.attempt === attempt;
const publicTerm = (contract) => contract ? {
  id: contract.id, currency: contract.currency, amountPence: contract.amountPence,
  version: contract.version, interval: contract.interval, features: contract.features,
} : null;

function approvedCheckout(url) {
  if (typeof url !== "string") return null;
  try {
    const value = new URL(url);
    return value.origin === "https://pay-sandbox.gocardless.com" && !value.username &&
      !value.password ? value.toString() : null;
  } catch (_) {
    return null;
  }
}

function createServiceBilling({db: getDb, error, api, stamp, verify, active,
  checkoutOrigin = () => null, returnUrl, now = Date.now, productionTest = false}) {
  const sandboxAllowed = (flags, uid) => sandboxEnabled(flags) && !!checkoutOrigin() &&
    (!productionTest || (sandboxTester(flags, uid) &&
      Array.isArray(flags.get("sandboxTestProviderUids")) && flags.get("sandboxTestProviderUids").includes(uid)));
  const invalid = (message = "Invalid billing request.") => { throw error("invalid-argument", message); };
  const denied = () => { throw error("permission-denied", "Services billing is unavailable for this account."); };
  const blocked = (message) => { throw error("failed-precondition", message); };
  const mismatch = () => blocked("Payment resource does not match the Services subscription.");
  const unavailable = () => { throw error("unavailable", "Sandbox billing is temporarily unavailable."); };
  const billRef = (db, uid) => db.collection(BILL).doc(uid);
  const person = (db, uid) => db.doc("users/" + uid);
  const account = (db, uid) => db.doc(PRIVATE + "/" + uid);
  const admin = (doc) => active(doc.data()) && doc.get("role") === "admin" &&
    doc.get("profileHold") !== true && doc.get("accountOnHold") !== true;
  const resource = (db, id) => db.collection(KEY).doc(id);
  const auth = (request) => {
    if (!request.auth?.uid) throw error("unauthenticated", "Sign in required.");
    return request.auth.uid;
  };
  const provider = (doc, profile) => eligibleProvider(doc.data()) &&
    profile.get("providerId") === doc.id && profile.get("onboardingComplete") === true &&
    profile.get("publicationState") !== "suspended";
  const validSubscription = (sub, uid, state) => ours(sub, uid, state.attempt) &&
    sub.links?.mandate === state.mandateId && sub.currency === state.contract.currency &&
    sub.amount === state.contract.amountPence;
  const owner = (doc, profile) => doc.get("role") === "service_provider" &&
    profile.get("providerId") === doc.id && profile.get("onboardingComplete") === true;
  async function scope(request, action = "") {
    const uid = auth(request);
    const db = getDb();
    const [user, profile, flags, catalogue, bill, grant] = await db.getAll(person(db, uid),
      account(db, uid), db.doc(FLAGS), db.doc(PATH), billRef(db, uid), db.doc(RIGHTS + "/" + uid));
    const ownerCanManage = ["", "cancel"].includes(action) && owner(user, profile);
    if ((!provider(user, profile) && !ownerCanManage) || !baseEnabled(flags)) denied();
    const staging = checkoutOrigin();
    const origin = request.rawRequest?.get?.("origin");
    const web = !!staging && origin === staging;
    const allowed = sandboxAllowed(flags, uid);
    // A client hint can be absent or forged. Only the server grants Sandbox
    // access; native callables have no Origin. Never accept a foreign Web origin.
    const nativeTest = productionTest && allowed && origin == null &&
      flags.get("sandboxNativeInternalTestingEnabled") === true;
    const checkout = web || nativeTest;
    if (action && (!allowed || (action !== "cancel" && action !== "refresh" && !checkout))) denied();
    return {db, uid, flags, catalogue, bill, grant, web, allowed, checkout};
  }

  // An active mandate can have a scheduled subscription but no paid coverage yet.
  function changeBoundary(bill, time) {
    if (!bill?.subscriptionId || bill.suspended || bill.cancelRequested || bill.stopped) return null;
    if (bill.status === "active" && ms(bill.coverage?.endAt) > time) return dateKey(ms(bill.coverage.endAt));
    const trial = bill.grant;
    if (trial?.kind !== "trial" || !trial.sandbox || bill.coverage || bill.status !== "pending" ||
        !["active","pending_submission","submitted"].includes(bill.mandateStatus) || !(ms(trial.startsAt) <= time && ms(trial.endsAt) > time)) return null;
    return bill.upcoming || dateKey(Math.ceil(ms(trial.endsAt) / DAY) * DAY);
  }

  function current(bill, grant, sandbox = false) {
    const time = now();
    const paid = bill?.coverage;
    const complimentary = bill?.grant;
    const grantActive = ms(complimentary?.startsAt) <= time && ms(complimentary?.endsAt) > time;
    const futureGrant = ms(complimentary?.startsAt) > time;
    const entitled = !!listing(grant, time) && (grant.source !== "gocardless_sandbox" || sandbox) && !bill?.suspended;
    const visibleUntil = entitled ? ms(grant.listingExpiresAt) : NaN;
    const expired = !entitled && [grant?.listingExpiresAt, paid?.endAt, complimentary?.endsAt].some((end) => ms(end) <= time);
    const selected = (paid && bill.upgrade?.paymentId === paid.paymentId ? bill.upgrade.contract : paid?.contract) ?? (grantActive && complimentary.sandbox ? complimentary.contract : bill?.contract);
    const boundary = changeBoundary(bill, time);
    return {status: bill?.suspended ? "suspended" : futureGrant ? "pending" :
      entitled ? (complimentary?.kind === "trial" && grantActive ? "trial" : bill?.status === "cancelled" ? "cancelled" : "active") :
      ["pending", "past_due"].includes(bill?.status) ? bill.status : expired ? "expired" :
      bill?.status === "active" ? "inactive" : bill?.status ?? "inactive",
      entitled, entitlementSource: entitled ? grant.source ?? null : null,
      currentPlan: publicTerm(selected),
      ...(grantActive || futureGrant ? {accessGrant: {kind: complimentary.kind,
        plan: publicTerm(complimentary.contract), startsAt: ms(complimentary.startsAt),
        endsAt: ms(complimentary.endsAt)}} : {}),
      nextPlan: selected && bill?.contract &&
        (selected.id !== bill?.contract?.id ||
          selected.version !== bill?.contract?.version) ? publicTerm(bill.contract) : null,
      renewalDate: bill?.upcoming ?? null,
      subscriptionStartedAt: bill?.subscriptionId && Number.isFinite(ms(bill?.subscriptionStartedAt ?? bill?.trialUsedAt ?? paid?.startAt))
        ? ms(bill.subscriptionStartedAt ?? bill.trialUsedAt ?? paid?.startAt) : null,
      nextPaymentAmountPence: bill?.upcoming && bill?.contract ? bill.contract.amountPence : null,
      directDebit: !!bill?.mandateId && sandbox,
      autoRenew: !!bill?.subscriptionId && !bill?.stopped && !bill?.cancelRequested && sandbox,
      estimatedFirstTrialCharge: dateKey(Math.ceil((Date.parse(calendarMonth(dateKey(time))) + (time % DAY)) / DAY) * DAY),
      effectiveDate: bill?.change?.effectiveAt ?? bill?.effectiveAt ?? null,
      changeDate: boundary,
      accessUntil: Number.isFinite(visibleUntil) ? visibleUntil : null,
      history: bill?.history ?? [], sandbox: true,
      canStartTrial: !sandbox && !bill?.trialUsedAt && !bill?.suspended && !bill?.change && !grantActive && !futureGrant &&
        (!bill?.attempt || bill.stopped === true) && !(ms(paid?.endAt) > time),
      canCancel: !bill?.stopped &&
        !!(bill?.billingRequestId || bill?.subscriptionId || bill?.attempt),
      canChange: !!boundary && !bill.change && !bill.adjustment,
      reactivating: !!bill?.stopped,
      ...(bill?.adjustment ? {adjustment: {amount:bill.adjustment.amount, status:bill.adjustment.status,
        plan:publicTerm(bill.adjustment.contract)}} : {}),
      canStart: !bill?.suspended && !bill?.change &&
        (!bill?.attempt || bill.stopped === true) && !grantActive && !futureGrant &&
        !(ms(paid?.endAt) > time),
      canResume: !bill?.suspended && !bill?.cancelRequested && !bill?.stopped &&
        !!bill?.attempt && !bill?.subscriptionId && !bill?.change,
    };
  }

  // Legacy, non-DD trials used the same timestamp. Subscription mappings
  // survive cancellation, even when checkout clears the subscription ID.
  async function debitTrialAvailable(db, uid, bill) {
    if (bill?.debitTrialUsedAt || bill?.subscriptionId || bill?.grant?.sandbox ||
        bill?.coverage || bill?.history?.length) return false;
    if (!bill?.trialUsedAt) return true;
    const prior = await db.collection(KEY).where("uid", "==", uid)
      .orderBy("__name__").startAt("SB").endBefore("SC").limit(1).get();
    return prior.empty;
  }

  async function status(request) {
    const {flags, catalogue, bill, grant, checkout, allowed, uid} = await scope(request);
    const result = current(bill.data(), grant.data(), allowed);
    if (checkoutOrigin() && (!productionTest || sandboxTester(flags, uid))) result.canStartTrial = false;
    const terms = plans(catalogue.data());
    const quotes = {};
    if (result.canChange && checkout && allowed) {
      for (const option of terms) {
        const q = quote(bill.data(), option, now(), result.changeDate);
        if (q) quotes[option.id] = {action:q.action, amount:q.amount, date:q.date,
          trial:q.trial, current:q.current, price:q.contract.amountPence,
          review:hash([q.expected,q.date,q.boundary,q.contract.id,q.contract.version,q.amount].join(":"))};
      }
    }
    return {...result, quotes, plans: terms.map(publicTerm),
      sandboxCheckout: checkout && allowed,
      sandboxTrialAvailable: (checkout || (productionTest && allowed)) &&
        await debitTrialAvailable(flags.ref.firestore, uid, bill.data()),
      sandboxManagement: allowed};
  }

  async function startTrial(request) {
    const uid = auth(request);
    const db = getDb();
    const {planId, version, accepted} = request.data || {};
    if (accepted !== true || !Number.isSafeInteger(version)) invalid();
    await db.runTransaction(async (tx) => {
      const [user, profile, flags, catalog, bill, rights] = await tx.getAll(person(db, uid),
        account(db, uid), db.doc(FLAGS), db.doc(PATH), billRef(db, uid), db.doc(RIGHTS + "/" + uid));
      if (!provider(user, profile) || !baseEnabled(flags)) denied();
      if (checkoutOrigin() && (!productionTest || sandboxTester(flags, uid))) blocked("Start a Sandbox checkout to authorize the trial and renewal.");
      const state = bill.data() || {};
      const time = now();
      const contract = plans(catalog.data()).find((p) => p.id === planId && p.version === version);
      if (!contract) invalid("Plan or price changed.");
      if (state.trialUsedAt || state.suspended || state.change || ms(state.leaseUntil) > time ||
          (state.attempt && !state.stopped) || ms(state.grant?.endsAt) > time ||
          ms(state.coverage?.endAt) > time || listing(rights.data(), time)) blocked("A trial or subscription is already available or has been used.");
      const midnight = Date.parse(dateKey(time));
      const end = Date.parse(calendarMonth(dateKey(time))) + (time - midnight);
      const patch = {trialUsedAt: stamp(time), grant: {kind: "trial", contract, startsAt: stamp(time), endsAt: stamp(end)}, status: "active"};
      tx.set(bill.ref, patch, {merge: true});
      applyRights(tx, db, uid, {...state, ...patch}, false);
    });
    return status(request);
  }

  async function cancelTrial(request) {
    const uid = auth(request);
    const db = getDb();
    await db.runTransaction(async (tx) => {
      const [user, profile, bill] = await tx.getAll(person(db, uid), account(db, uid), billRef(db, uid));
      if (!owner(user, profile)) denied();
      const state = bill.data() || {};
      if (state.grant?.kind !== "trial" || state.grant.sandbox === true || ms(state.leaseUntil) > now()) blocked("No cancellable trial.");
      const patch = {grant: null, status: "cancelled"};
      tx.set(bill.ref, patch, {merge: true});
      applyRights(tx, db, uid, {...state, ...patch}, false);
    });
    return status(request);
  }

  async function exclusive(db, uid, operation) {
    const ref = billRef(db, uid);
    const holder = randomUUID();
    const original = await db.runTransaction(async (tx) => {
      const doc = await tx.get(ref);
      const state = doc.data() ?? {};
      if (ms(state.leaseUntil) > now()) throw error("aborted", "A billing operation is already running. Try again.");
      tx.set(ref, {lease: holder, leaseUntil: stamp(now() + leased)}, {merge: true});
      return state;
    });
    async function save(value, links = [], event = null) {
      await db.runTransaction(async (tx) => {
        const doc = await tx.get(ref);
        const refs = links.map((id) => resource(db, id));
        const prior = refs.length ? await tx.getAll(...refs) : [];
        const [flags, identity, profile] = await tx.getAll(db.doc(FLAGS), person(db, uid), account(db, uid));
        if (doc.get("lease") !== holder || !(ms(doc.get("leaseUntil")) > now())) {
          throw error("aborted", "Billing operation expired.");
        }
        for (const item of prior) {
          if (item.exists && item.get("uid") !== uid) mismatch();
        }
        tx.set(ref, {...value, updatedAt: stamp(now())}, {merge: true});
        for (const mapping of refs) tx.set(mapping, {uid}, {merge: true});
        if (event) tx.set(db.collection(PROOF).doc(event), {processedAt: stamp(now()),
          expiresAt: stamp(now() + 90 * DAY)});
        applyRights(tx, db, uid, {...doc.data(), ...value,
          removed: !provider(identity, profile)}, sandboxAllowed(flags, uid));
      });
    }
    try {
      return await operation(original, save);
    } finally {
      await db.runTransaction(async (tx) => {
        const doc = await tx.get(ref);
        if (doc.get("lease") === holder) tx.update(ref, {lease: null, leaseUntil: null});
      });
    }
  }

  function applyRights(tx, db, uid, state, sandbox) {
    const candidates = [];
    if (state.grant && ms(state.grant.endsAt) > now() &&
        (!state.grant.sandbox || (sandbox && !state.cancelRequested && !state.stopped))) {
      candidates.push({contract: state.grant.contract, start: ms(state.grant.startsAt),
        end: ms(state.grant.endsAt), source: state.grant.sandbox ? "gocardless_sandbox" : state.grant.kind});
    }
    if (sandbox && state.coverage && ms(state.coverage.endAt) > now()) {
      candidates.push({contract: state.upgrade?.paymentId === state.coverage.paymentId ? state.upgrade.contract : state.coverage.contract, start: ms(state.coverage.startAt),
        end: ms(state.coverage.endAt), source: "gocardless_sandbox"});
    }
    // Paid and complimentary periods do not overwrite one another. Grants are
    // deliberately refused while paid access or a checkout is in progress.
    const candidate = candidates.sort((a, b) => a.start - b.start)[0];
    const ref = db.doc(RIGHTS + "/" + uid);
    if (candidate && !state.suspended && !state.removed) {
      tx.set(ref, {...entitlement(candidate, stamp), ...(productionTest && candidate.source === "gocardless_sandbox" ? {sandboxTestOnly: true} : {})});
    } else {
      tx.set(ref, {productFamily: "services", status: state.suspended ? "suspended" : "inactive",
        listing: false, gallery: false, statistics: false, featured: false});
    }
  }

  async function getBillingRequest(uid, state, remote) {
    if (!valResource(state.billingRequestId, "BRQ")) mismatch();
    const req = (await remote.get("/billing_requests/" + state.billingRequestId)).billing_requests;
    if (req?.id !== state.billingRequestId || !ours(req, uid, state.attempt)) mismatch();
    return req;
  }

  async function remoteSubscription(uid, state, remote, id = state.subscriptionId) {
    if (!valResource(id, "SB")) mismatch();
    const sub = (await remote.get("/subscriptions/" + id)).subscriptions;
    if (sub?.id !== id || !validSubscription(sub, uid, state)) mismatch();
    return sub;
  }

  async function start(request) {
    const {db, uid, catalogue} = await scope(request, "start");
    const {planId, version, accepted} = request.data || {};
    if (accepted !== true || !Number.isSafeInteger(version)) invalid();
    const plan = plans(catalogue.data()).find((option) => option.id === planId);
    if (!plan) invalid();
    const target = returnUrl();
    if (!target) return unavailable();
    return exclusive(db, uid, async (before, save) => {
      if (before.suspended || before.change || ms(before.grant?.endsAt) > now()) blocked("A grant or another billing change is in effect.");
      let state = before;
      if (!before.attempt || before.stopped) {
        if (plan.version !== version) blocked("Price changed. Refresh before confirming.");
        state = {attempt: randomUUID().replaceAll("-", ""), contract: plan,
          history: before.history ?? [], status: "pending", subscriptionId: null,
          mandateId: null, mandateStatus: null, customerId: null, billingRequestId: null, stopped: false,
          cancelRequested: false, checkoutUrl: null, checkoutValidUntil: null, coverage: before.coverage ?? null, adjustment:null, upgrade:null,
          upcoming: null, effectiveAt: null, trialSetup: null, subscriptionStartedAt: null};
        if (ms(state.coverage?.endAt) > now()) {
          blocked("Cancel the current renewal and wait until the paid period ends before reactivating.");
        }
        await save(state);
      } else if (before.cancelRequested || before.subscriptionId ||
          before.contract.id !== plan.id || before.contract.version !== version) {
        blocked("Resolve the existing subscription before starting another.");
      }
      const remote = api();
      let billingRequestId = state.billingRequestId;
      if (!billingRequestId) {
        const outcome = await remote.post("/billing_requests", {billing_requests: {
          mandate_request: {scheme: "bacs", currency: "GBP"}, metadata: meta(uid, state.attempt),
        }}, "services-request-" + state.attempt);
        billingRequestId = outcome.billing_requests?.id;
        if (!valResource(billingRequestId, "BRQ")) unavailable();
        await save({billingRequestId}, [billingRequestId]);
      } else if ((await getBillingRequest(uid, state, remote)).status !== "pending") {
        blocked("Direct Debit setup is no longer open. Refresh billing.");
      }
      if (state.checkoutUrl && ms(state.checkoutValidUntil) > now()) {
        return {checkoutUrl: approvedCheckout(state.checkoutUrl)};
      }
      const flow = (await remote.post("/billing_request_flows", {billing_request_flows: {
        redirect_uri: target, exit_uri: target, show_success_redirect_button: true,
        links: {billing_request: billingRequestId},
      }}, "services-flow-" + state.attempt + "-" + Math.floor(now() / (10 * 60000)))).billing_request_flows;
      const checkoutUrl = approvedCheckout(flow?.authorisation_url);
      if (!checkoutUrl) mismatch();
      await save({checkoutUrl, checkoutValidUntil: stamp(now() + 8 * 60000)});
      return {checkoutUrl};
    });
  }

  async function createSubscription(uid, state, remote, startDate) {
    const payload = {amount: state.contract.amountPence, currency: state.contract.currency,
      name: "STROYKA " + state.contract.id.replace("service_", "Services "),
      interval_unit: "monthly", interval: 1, links: {mandate: state.mandateId},
      metadata: meta(uid, state.attempt),
      ...(startDate ? {start_date: startDate} : {})};
    const sub = (await remote.post("/subscriptions", {subscriptions: payload},
      "services-subscription-" + state.attempt)).subscriptions;
    if (!valResource(sub?.id, "SB") || !validSubscription(sub, uid, state)) unavailable();
    return sub.id;
  }

  async function cancelRemote(uid, state, remote) {
    const sub = await remoteSubscription(uid, state, remote);
    if (TERMINATED.has(sub.status)) return;
    const id = state.subscriptionId;
    const removed = (await remote.post("/subscriptions/" + id + "/actions/cancel",
      {}, "services-cancel-" + id)).subscriptions;
    if (removed?.id !== id || removed.status !== "cancelled") unavailable();
  }

  async function reconcile(db, uid, event, userAction = "") {
    return exclusive(db, uid, async (old, save) => {
      if (!old.attempt || old.removed) return;
      const [flags, identity, profile] = await db.getAll(db.doc(FLAGS), person(db, uid), account(db, uid));
      if (!sandboxAllowed(flags, uid)) return;
      if (event && (await db.collection(PROOF).doc(event.id).get()).exists) return;
      const remote = api();
      let state = {...old};
      const write = async (patch, links = [], done = false) => {
        state = {...state, ...patch};
        await save(patch, links, done ? event?.id : null);
      };
      if (userAction === "cancel") {
        if (state.adjustment && !state.adjustment.id) blocked("Refresh the pending payment before cancellation.");
        await write({cancelRequested: true, status: "cancelled"});
      }
      if (!state.cancelRequested && (!provider(identity, profile) || state.suspended) &&
          (state.change || state.adjustment || !state.subscriptionId)) {
        await write({status: "suspended"}, [], true);
        return;
      }
      if (state.adjustment || (state.upgrade && state.coverage && state.upgrade.paymentId === state.coverage.paymentId && ms(state.coverage.endAt) > now())) {
        const a = state.adjustment || state.upgrade;
        if (state.cancelRequested && state.adjustment?.id) {
          const pending = (await remote.get("/payments/" + a.id)).payments;
          if (!ours(pending, uid, a.attempt) || pending.links?.mandate !== a.mandate) mismatch();
          if (["pending_submission","pending_customer_approval"].includes(pending.status)) {
            await remote.post("/payments/" + a.id + "/actions/cancel", {}, "services-stop-" + a.id);
          }
        }
        const payment = a.id ? (await remote.get("/payments/" + a.id)).payments :
          (await remote.post("/payments", {payments: {amount: a.amount, currency: "GBP",
            description: "STROYKA plan upgrade", links: {mandate: a.mandate},
            metadata: meta(uid, a.attempt)}}, "services-adjust-" + a.attempt)).payments;
        if (!valResource(payment?.id, "PM") || (a.id && a.id !== payment.id) ||
            payment.links?.mandate !== a.mandate || !ours(payment, uid, a.attempt) ||
            payment.currency !== "GBP" || payment.amount !== a.amount) mismatch();
        const confirmed = ["confirmed", "paid_out"].includes(payment.status);
        if (state.adjustment) {
          const failed = state.cancelRequested || ["failed","cancelled","charged_back","customer_approval_denied"].includes(payment.status);
          if (confirmed && !state.cancelRequested && !state.suspended && provider(identity, profile) &&
              state.coverage?.paymentId === a.paymentId && ms(state.coverage.endAt) > now()) {
            await write({adjustment: null, upgrade: {...a, id:payment.id},
              change:{contract:a.contract, effectiveAt:a.effectiveAt, attempt:a.attempt}}, [payment.id]);
          } else {
            await write({adjustment: failed || confirmed ? null : {...a,id:payment.id,status:payment.status}}, [payment.id]);
          }
        } else if (!confirmed) {
          await write({upgrade:null});
        }
      }
      if (state.change && state.cancelRequested) {
        // Only discover a replacement if an earlier execution tried creating
        // one. Cancellation must not create another subscription itself.
        if (state.change.creating) {
          const existing = await remote.get("/subscriptions?mandate=" + state.mandateId + "&limit=100");
          const match = (existing.subscriptions ?? []).find((item) => ours(item, uid, state.change.attempt));
          if (match) {
            await cancelRemote(uid, {...state, ...state.change, subscriptionId: match.id}, remote);
          } else if (existing.meta?.cursors?.after) {
            blocked("A replacement subscription could not be checked safely.");
          }
        }
        await write({change: null});
      }
      if (state.change) {
        const {contract, effectiveAt, attempt} = state.change;
        if (!state.change.creating && !state.change.cancelling) {
          const scheduled = await remote.get("/payments?subscription="+state.subscriptionId+"&limit=100");
          if (effectiveAt <= dateKey(now()) || scheduled.payments.some(item=>item.charge_date >= effectiveAt &&
              !["cancelled","failed","charged_back"].includes(item.status))) {
            await write({change:null});
            blocked("Renewal has already been scheduled.");
          }
          await write({change:{...state.change,cancelling:true}});
        }
        await cancelRemote(uid, state, remote);
        if (!state.change.creating) await write({change: {...state.change, creating: true}});
        const replacement = {...state, contract, attempt};
        const subscriptionId = await createSubscription(uid, replacement, remote, effectiveAt);
        await write({contract, attempt, subscriptionId, change: null, stopped: false,
          ...(state.grant?.sandbox && !state.coverage ? {grant:{...state.grant,contract}} : {}),
          effectiveAt, billingRequestId: null, checkoutUrl: null}, [subscriptionId]);
      }
      if (!state.subscriptionId && state.billingRequestId) {
        const br = await getBillingRequest(uid, state, remote);
        if (br.status !== "fulfilled") {
          if (br.status === "cancelled") {
            await write({stopped: true, status: "cancelled", checkoutUrl: null}, [], true);
            return;
          }
          if (state.cancelRequested) {
            const outcome = await remote.post("/billing_requests/" + state.billingRequestId + "/actions/cancel", {},
              "services-cancel-br-" + state.attempt);
            if (outcome.billing_requests?.id !== state.billingRequestId ||
                outcome.billing_requests.status !== "cancelled") unavailable();
            await write({stopped: true, status: "cancelled", checkoutUrl: null}, [], true);
            return;
          }
          await write({status: "pending"}, [], true);
          return;
        }
        const id = br.links?.mandate_request_mandate || br.links?.mandate ||
          br.mandate_request?.links?.mandate;
        if (!valResource(id, "MD") || (state.mandateId && state.mandateId !== id)) mismatch();
        const mandate = (await remote.get("/mandates/" + id)).mandates;
        if (mandate?.id !== id || mandate.scheme !== "bacs" ||
            !valResource(mandate.links?.customer, "CU") ||
            (br.links?.customer && mandate.links?.customer !== br.links.customer)) mismatch();
        if (state.cancelRequested || MANDATE_ENDED.has(mandate.status)) {
          await write({mandateId: id, mandateStatus: mandate.status, stopped: true, status: "cancelled", checkoutUrl: null, trialSetup: null}, [id], true);
          return;
        }
        if (!state.mandateId || state.mandateStatus !== mandate.status) {
          await write({mandateId: id, customerId: mandate.links?.customer ?? null,
            mandateStatus: mandate.status, checkoutUrl: null}, [id]);
        }
        // Fulfilment and account ownership have been checked above. A Bacs
        // mandate can be configured before a bank confirms its first collection.
        if (!["pending_submission","submitted","active"].includes(mandate.status)) {
          await write({status: "pending"}, [], true);
          return;
        }
        // Persist the agreed trial schedule before creating the external resource
        // so retries use exactly the same date and idempotency key.
        // A replacement mandate can only resume the original, unexpired window.
        const remaining = state.debitTrialWindow;
        if (!state.trialSetup && state.debitTrialUsedAt && remaining &&
            ms(remaining.startsAt) === ms(state.debitTrialUsedAt) && ms(remaining.endsAt) > now() &&
            !state.coverage && !state.history?.length) {
          const min = mandate.next_possible_charge_date;
          const first = dateKey(Math.ceil(ms(remaining.endsAt) / DAY) * DAY);
          if (!validDate(min)) unavailable();
          await write({trialSetup:{...remaining, firstCharge: min > first ? min : first}});
        }
        if (!state.trialSetup && await debitTrialAvailable(db, uid, state)) {
          const time = now();
          const end = Date.parse(calendarMonth(dateKey(time))) + (time % DAY);
          const first = dateKey(Math.ceil(end / DAY) * DAY);
          const min = mandate.next_possible_charge_date;
          if (!validDate(min)) unavailable();
          await write({trialSetup: {startsAt: stamp(time), endsAt: stamp(end),
            firstCharge: min > first ? min : first}});
        }
        const trial = state.trialSetup;
        if (trial && (!validDate(trial.firstCharge) || !Number.isFinite(ms(trial.endsAt)))) {
          blocked("Trial schedule expired. Reconcile the existing subscription before retrying.");
        }
        const subscriptionId = await createSubscription(uid, state, remote, trial?.firstCharge);
        await write({subscriptionId, subscriptionStartedAt: stamp(now()), checkoutUrl: null, ...(trial ? {
          trialUsedAt: state.trialUsedAt ?? trial.startsAt, debitTrialUsedAt: trial.startsAt,
          debitTrialWindow: {startsAt: trial.startsAt, endsAt: trial.endsAt},
          grant: {kind: "trial", sandbox: true,
            contract: state.contract, startsAt: trial.startsAt, endsAt: trial.endsAt},
          trialSetup: null,
        } : {})}, [subscriptionId]);
      }
      if (!state.subscriptionId) {
        if (state.cancelRequested) {
          if (state.billingRequestId) unavailable();
          // Resolve a possibly timed-out request before allowing another one.
          const found = (await remote.post("/billing_requests", {billing_requests: {
            mandate_request: {scheme: "bacs", currency: "GBP"}, metadata: meta(uid, state.attempt),
          }}, "services-request-" + state.attempt)).billing_requests;
          if (!valResource(found?.id, "BRQ")) unavailable();
          await write({billingRequestId: found.id}, [found.id]);
          blocked("Repeat cancellation to close the recovered setup request.");
        }
        return;
      }
      if (state.cancelRequested && !state.stopped) await cancelRemote(uid, state, remote);
      const [subscription, mandateResponse, paymentResponse] = await Promise.all([
        remoteSubscription(uid, state, remote),
        remote.get("/mandates/" + state.mandateId),
        remote.get("/payments?subscription=" + state.subscriptionId + "&limit=100"),
      ]);
      const mandate = mandateResponse.mandates;
      if (mandate?.id !== state.mandateId || mandate.scheme !== "bacs" ||
          (state.customerId && mandate.links?.customer !== state.customerId)) mismatch();
      const fallbackId = state.coverage?.subscriptionId;
      const fallbackPayment = state.coverage?.paymentId;
      if (fallbackId && fallbackId !== subscription.id && valResource(fallbackPayment, "PM") &&
          ms(state.coverage.endAt) > now()) {
        const prior = (await remote.get("/payments/" + fallbackPayment)).payments;
        if (prior?.id !== fallbackPayment || prior.links?.subscription !== fallbackId ||
            prior.amount !== state.coverage.contract.amountPence || prior.currency !== "GBP" ||
            !["confirmed", "paid_out"].includes(prior.status)) state.coverage = null;
      }
      const snapshot = billState({bill: state, subscription, mandate,
        payments: paymentResponse.payments ?? [], now: now()});
      const coverage = snapshot.coverage?.end ? {...snapshot.coverage,
        endAt: stamp(snapshot.coverage.end), startAt: stamp(snapshot.coverage.start)} : snapshot.coverage;
      if (coverage) { delete coverage.start; delete coverage.end; }
      const ended = MANDATE_ENDED.has(mandate.status);
      const previousTrial = state.grant?.sandbox && state.grant.kind === "trial" &&
        ms(state.grant.startsAt) === ms(state.debitTrialUsedAt);
      await write({status: snapshot.status, mandateStatus: mandate.status, coverage: ended ? null : coverage,
        ...(previousTrial && !state.debitTrialWindow ? {debitTrialWindow: {
          startsAt: state.grant.startsAt, endsAt: state.grant.endsAt}} : {}),
        ...(state.grant?.sandbox && (snapshot.stopped || state.cancelRequested ||
          snapshot.status === "suspended" || snapshot.status === "past_due") ? {grant: null} : {}),
        stopped: snapshot.stopped, upcoming: snapshot.upcoming, unsettled: snapshot.unsettled,
        history: [...snapshot.history, ...(fallbackId && fallbackId !== subscription.id ?
          state.history ?? [] : [])].slice(0, 12)}, [], true);
    });
  }

  async function refresh(request) {
    const {db, uid} = await scope(request, "refresh");
    await reconcile(db, uid);
    return status(request);
  }

  async function cancel(request) {
    const {db, uid} = await scope(request, "cancel");
    await reconcile(db, uid, null, "cancel");
    return status(request);
  }

  async function change(request) {
    const {db, uid, catalogue} = await scope(request, "change");
    const {planId, version, date, accepted} = request.data || {};
    if (accepted !== true || !validDate(date)) invalid();
    const plan = plans(catalogue.data()).find((item) => item.id === planId && item.version === version);
    if (!plan) blocked("Price changed. Refresh before confirming.");
    await exclusive(db, uid, async (state, save) => {
      if (state.change) {
        if (state.change.contract.id !== plan.id || state.change.contract.version !== version ||
            state.change.effectiveAt !== date) blocked("A change is already pending.");
        return;
      }
      if (state.change || state.adjustment || changeBoundary(state, now()) !== date) blocked("Refresh before changing plans.");
      const q = quote(state, plan, now(), date);
      if (!q || request.data.review !== hash([q.expected,q.date,q.boundary,q.contract.id,q.contract.version,q.amount].join(":"))) {
        blocked("Review the updated plan and amount before confirming.");
      }
      const remote = api();
      const sub = await remoteSubscription(uid, state, remote);
      const paymentResponse = await remote.get("/payments?subscription=" + state.subscriptionId + "&limit=100");
      const payments = paymentResponse.payments ?? [];
      const mandate = (await remote.get("/mandates/" + state.mandateId)).mandates;
      const min = mandate?.next_possible_charge_date;
      if (sub.status !== "active" || mandate?.id !== state.mandateId ||
          !["active","pending_submission","submitted"].includes(mandate?.status) || mandate.scheme !== "bacs" ||
          (state.customerId && mandate.links?.customer !== state.customerId) ||
          !validDate(min) || min > date || date < dateKey(now() + 7 * DAY) ||
          payments.some((item) => item.charge_date >= date &&
            !["cancelled", "failed", "charged_back"].includes(item.status))) {
        blocked("The next charge is already scheduled or too close to change. No change was made.");
      }
      const current = billState({bill: state, subscription: sub, mandate, payments, now: now()});
      if (state.grant?.sandbox && !state.coverage) {
        if (current.coverage || current.status !== "pending" || (current.upcoming || sub.start_date) !== date ||
            changeBoundary(state, now()) !== date) blocked("Trial schedule changed. Refresh before confirming.");
      } else if (!current.coverage || current.coverage.paymentId !== state.coverage?.paymentId ||
          dateKey(current.coverage.end ?? ms(current.coverage.endAt)) !== date) {
        blocked("Payment status has changed. Refresh before confirming.");
      }
      const intent = {attempt:randomUUID().replaceAll("-", ""),contract:q.contract,effectiveAt:date};
      if (q.amount) {
        await save({adjustment:{...intent,amount:q.amount,mandate:state.mandateId,
          paymentId:state.coverage.paymentId,status:"pending"}});
      } else {
        await save({change:intent});
      }
    });
    await reconcile(db, uid);
    return status(request);
  }

  async function changeAdmin(request) {
    const adminUid = auth(request);
    const db = getDb();
    const {type, providerId, planId, amountPence, features, startsAt, endsAt, reason} = request.data || {};
    const catalogueChange = ["price", "features"].includes(type);
    if (!["price", "features", "grant", "revoke", "suspend", "restore"].includes(type) ||
        !plain(reason, 300) || (!valId(providerId) && !catalogueChange)) invalid();
    const audit = db.collection("service_billing_audit").doc();
    if (catalogueChange) {
      if (!plans().some((plan) => plan.id === planId) ||
          (type === "price" ? !validAmount(amountPence) : !validFeatures(planId, features))) invalid();
      return db.runTransaction(async (tx) => {
        const [actor, catalog] = await tx.getAll(person(db, adminUid), db.doc(PATH));
        if (!admin(actor)) denied();
        const version = (catalog.get("version") ?? 1) + 1;
        const previous = plans(catalog.data()).find((p) => p.id === planId);
        tx.set(catalog.ref, {version, ...(type === "price" ? {prices: {...catalog.get("prices"), [planId]: amountPence}} :
          {features: {...catalog.get("features"), [planId]: features}}),
        revisions: {...catalog.get("revisions"), [planId]: version}}, {merge: true});
        tx.create(audit, {type, planId, reason, adminUid, at: stamp(now()),
          ...(type === "price" ? {previous: previous.amountPence, amountPence} : {previous: previous.features, features})});
        return {version};
      });
    }
    const kind = request.data?.kind;
    if (type === "grant" && (!ACTIONS.includes(kind) || !Number.isSafeInteger(startsAt) ||
        !Number.isSafeInteger(endsAt) || startsAt < now() - DAY || endsAt <= Math.max(now(), startsAt) ||
        endsAt > startsAt + 366 * DAY)) invalid();
    return db.runTransaction(async (tx) => {
      const [actor, user, profile, bill, catalog, flags] = await tx.getAll(person(db, adminUid),
        person(db, providerId), account(db, providerId), billRef(db, providerId), db.doc(PATH), db.doc(FLAGS));
      if (!admin(actor) || !provider(user, profile) || providerId === adminUid) denied();
      const state = bill.data() ?? {};
      if (ms(state.leaseUntil) > now()) throw error("aborted", "Billing operation in progress.");
      let patch;
      if (type === "grant") {
        const contract = plans(catalog.data()).find((item) => item.id === planId);
        if (!contract || (state.attempt && !state.stopped) || ms(state.coverage?.endAt) > now() ||
          (ms(state.grant?.endsAt) > now() && state.grant.kind !== "testing" && kind === "testing")) {
          blocked("Cannot add a grant during an active or pending subscription.");
        }
        patch = {grant: {kind, contract, startsAt: stamp(startsAt), endsAt: stamp(endsAt)},
          status: "active"};
      } else if (type === "revoke") {
        patch = {grant: null, ...(state.attempt ? {} : {status: "inactive"})};
      } else {
        patch = {suspended: type === "suspend",
          ...(type === "restore" && state.status === "suspended" ?
            {status: ms(state.coverage?.endAt) > now() || ms(state.grant?.endsAt) > now() ?
              "active" : state.attempt ? "pending" : "inactive"} : {})};
      }
      tx.set(bill.ref, patch, {merge: true});
      applyRights(tx, db, providerId, {...state, ...patch}, sandboxAllowed(flags, providerId));
      tx.create(audit, {type, providerId, adminUid, reason, at: stamp(now()),
        ...(type === "grant" ? {kind, planId, startsAt: stamp(startsAt), endsAt: stamp(endsAt)} : {})});
      return {saved: true};
    });
  }

  async function webhook(raw, signature, secret) {
    if (!Buffer.isBuffer(raw) || raw.length > 512000 || !verify(raw, signature, secret)) return 401;
    let events;
    try { events = JSON.parse(raw.toString()).events; } catch (_) { return 400; }
    if (!Array.isArray(events) || events.length > 250) return 400;
    const db = getDb();
    if (!checkoutOrigin() || !sandboxEnabled(await db.doc(FLAGS).get())) return 204;
    for (const event of events) {
      const {resource_type: type, links} = event || {};
      if (!valResource(event?.id, "EV") || !["billing_requests", "mandates", "subscriptions", "payments"].includes(type)) continue;
      if ((await db.collection(PROOF).doc(event.id).get()).exists) continue;
      let id = links?.billing_request || links?.subscription || links?.mandate;
      if (!id && type === "payments" && valResource(links?.payment, "PM")) {
        const payment = (await api().get("/payments/" + links.payment)).payments;
        id = payment?.links?.subscription || links.payment;
      }
      if (!valResource(id, "BRQ") && !valResource(id, "SB") && !valResource(id, "MD") && !valResource(id, "PM")) continue;
      const uid = (await resource(db, id).get()).get("uid");
      if (valId(uid)) await reconcile(db, uid, event);
    }
    return 204;
  }
  return {status, startTrial, cancelTrial, start, refresh, cancel, change, changeAdmin, webhook};
}

module.exports = {createServiceBilling, approvedCheckout};
