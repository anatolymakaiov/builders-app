"use strict";

const assert = require("node:assert/strict");
const test = require("node:test");
const {withServiceTesterAccess, serviceFeature} = require("../service_tester_access");

test("universal Provider registration needs authentication but no grant or verified email", async () => {
  const values = new Map([
    ["feature_flags/stroyka_services", {universalAccessEnabled: true,
      catalogueEnabled: true, providerOnboardingEnabled: true}],
    ["users/worker", {role: "worker"}],
    ["users/employer", {role: "employer"}],
  ]);
  const doc = (path) => ({get: async () => record(path), path});
  const record = (path) => ({get: (key) => values.get(path)?.[key]});
  const opts = {db: () => ({doc, getAll: async (...refs) => refs.map(({path}) => record(path))}),
    project: () => "builder-jobs-app", error: (code) => Object.assign(Error(code), {code})};
  const call = (uid, verified = false) => ({auth: {uid, token: {email_verified: verified}}});
  const handler = async () => ({enabled: true});
  const ordinary = withServiceTesterAccess(handler, opts);
  await assert.rejects(ordinary({}), {code: "unauthenticated"});
  await assert.rejects(ordinary(call("no-profile")), {code: "permission-denied"});
  for (const role of ["worker", "employer"]) {
    assert.deepEqual(await ordinary(call(role)), {enabled: true});
  }
  const status = withServiceTesterAccess(handler, {...opts, availability: true, registrationStatus: true});
  assert.deepEqual(await status({}), {enabled: true});
  assert.deepEqual(await status(call("no-profile", true)), {enabled: true});
  const begin = withServiceTesterAccess(handler, {...opts, registration: true});
  await assert.rejects(begin({}), {code: "unauthenticated"});
  await assert.rejects(begin({auth: {uid: "anon", token: {firebase: {sign_in_provider: "anonymous"}}}}),
    {code: "unauthenticated"});
  assert.deepEqual(await begin(call("no-profile")), {enabled: true});
  assert.deepEqual(await begin(call("no-profile", true)), {enabled: true});
});

test("pilot flags cannot activate without a server-verified UID grant", async () => {
  const values = {testerAccessEnabled: true, "testerPilot.publicDirectory": true};
  const flags = {get: (key) => values[key]};
  const db = () => ({doc: (path) => path, getAll: async (grant) => [
    {get: () => grant === "service_tester_access/approved"}, flags,
  ]});
  const available = withServiceTesterAccess(async () => {
    await Promise.resolve();
    return {enabled: serviceFeature(flags, "publicDirectory")};
  }, {db, project: () => "builder-jobs-app", availability: true});
  assert.equal(serviceFeature(flags, "publicDirectory"), false);
  assert.deepEqual(await Promise.all([available({auth: {uid: "approved"}}),
    available({auth: {uid: "outside"}})]), [{enabled: true}, {enabled: false}]);
  assert.equal(serviceFeature(flags, "publicDirectory"), false);
  values.testerAccessEnabled = false;
  assert.deepEqual(await available({auth: {uid: "approved"}}), {enabled: false});
});

test("hosted Services requires an authenticated UID grant; registration has a separate grant", async () => {
  const values = new Map([
    ["feature_flags/stroyka_services", {testerAccessEnabled: true}],
    ["service_tester_access/worker", {enabled: true}],
    ["service_tester_access/provider", {enabled: true, providerRegistration: true}],
  ]);
  const doc = (path) => ({exists: values.has(path), get: (key) => values.get(path)?.[key]});
  const db = () => ({doc: (path) => ({path, get: async () => doc(path)}),
    getAll: async (...refs) => refs.map(({path}) => doc(path))});
  const options = {db, project: () => "builder-jobs-app",
    error: (code, message) => Object.assign(new Error(message), {code})};
  const handler = async () => ({enabled: true});
  const request = (uid, provider = "password", verified = true) =>
    ({auth: {uid, token: {email_verified: verified, firebase: {sign_in_provider: provider}}}});
  const availability = withServiceTesterAccess(handler,
    {...options, availability: true, registrationStatus: true});
  assert.deepEqual(await availability({}), {enabled: false});
  assert.deepEqual(await availability(request("provider", "anonymous")), {enabled: false});
  assert.deepEqual(await availability(request("unrelated")), {enabled: false});
  assert.deepEqual(await availability(request("worker")), {enabled: true});
  assert.deepEqual(await availability(request("provider")), {enabled: true, canBegin: true});
  assert.deepEqual(await availability(request("provider", "password", false)), {enabled: true, canBegin: true});
  values.set("users/provider", {role: "service_provider"});
  assert.deepEqual(await availability(request("provider")), {enabled: true, canBegin: false});
  const begin = withServiceTesterAccess(handler, {...options, registration: true});
  await assert.rejects(begin(request("worker")), {code: "permission-denied"});
  assert.deepEqual(await begin(request("provider", "password", false)), {enabled: true});
  assert.deepEqual(await begin(request("provider")), {enabled: true});
  values.set("feature_flags/stroyka_services", {testerAccessEnabled: false});
  assert.deepEqual(await availability(request("provider")), {enabled: false});
  await assert.rejects(begin(request("provider")), {code: "permission-denied"});
  for (const project of ["stroyka-staging", "demo-stroyka-qa"]) {
    const local = withServiceTesterAccess(handler, {...options, project: () => project});
    assert.deepEqual(await local({}), {enabled: true});
  }
});
