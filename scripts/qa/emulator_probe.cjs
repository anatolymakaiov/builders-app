"use strict";

const assert = require("node:assert/strict");
const {project, ports, requireEnvironment, requireHub} = require("./safety.cjs");

async function call(port, route, body, token) {
  return fetch(`http://127.0.0.1:${port}${route}`, {redirect: "error",
    signal: AbortSignal.timeout(12000), method: body ? "POST" : "GET",
    headers: {...(body ? {"content-type": "application/json"} : {}),
      ...(token ? {authorization: "Bearer " + token} : {})},
    body: body ? JSON.stringify(body) : undefined});
}
async function auth(method, email) {
  const r = await call(ports.auth,
    `/identitytoolkit.googleapis.com/v1/accounts:${method}?key=demo-local-only`,
    {email, password: "Local-emulator-only-7", returnSecureToken: true});
  assert.equal(r.status, 200, "Auth emulator request");
  return r.json();
}
async function probe() {
  requireEnvironment();
  await requireHub();
  const email = "provider-probe@example.invalid";
  const provider = await auth("signUp", email);
  const worker = await auth("signInWithPassword", "worker-a@example.invalid");
  const callable = `/${project}/us-central1/beginServiceProviderRegistration`;
  assert.equal((await call(ports.functions, callable, {data: {}}, provider.idToken)).status, 200);
  const reloaded = await auth("signInWithPassword", email);
  assert.equal(reloaded.localId, provider.localId);
  const profile = `/v1/projects/${project}/databases/(default)/documents/service_provider_accounts/${provider.localId}`;
  const owner = await call(ports.firestore, profile, null, reloaded.idToken);
  assert.equal(owner.status, 200, "own draft persisted and can be read in a new session");
  assert.equal((await owner.json()).fields.providerId.stringValue, provider.localId);
  assert.equal((await call(ports.firestore, profile, null, worker.idToken)).status, 403);
  assert.equal((await call(ports.firestore, profile)).status, 403);
  for (const [kind, fixture] of [["worker", "worker-a"], ["employer", "employer-a"]]) {
    const user = await auth("signInWithPassword", fixture + "@example.invalid");
    const record = `/v1/projects/${project}/databases/(default)/documents/users/${user.localId}`;
    const read = await call(ports.firestore, record, null, user.idToken);
    assert.equal(read.status, 200);
    assert.equal((await read.json()).fields.role.stringValue, kind);
  }
  console.log("Provider account persists after re-authentication; worker and anonymous reads denied.");
}
probe().catch((e) => { console.error(e.message); process.exitCode = 1; });
