"use strict";

const project = "demo-stroyka-qa";
const ports = {auth: 19099, firestore: 18080, storage: 19199, functions: 15001, hub: 14400};
const environment = {FIREBASE_AUTH_EMULATOR_HOST: ports.auth,
  FIRESTORE_EMULATOR_HOST: ports.firestore, FIREBASE_STORAGE_EMULATOR_HOST: ports.storage};
const isLoopback = (host) => ["127.0.0.1", "localhost", "[::1]", "::1"].includes(host);

function requireEnvironment(env = process.env) {
  if (env.GCLOUD_PROJECT !== project) throw Error("QA demo project required");
  for (const [key, port] of Object.entries(environment)) {
    if (!["127.0.0.1", "localhost"].some((host) => env[key] === `${host}:${port}`)) {
      throw Error(`Missing or unsafe ${key}`);
    }
  }
}

async function requireHub({backendOnly = false} = {}) {
  const response = await fetch(`http://127.0.0.1:${ports.hub}/emulators`,
    {signal: AbortSignal.timeout(3000), redirect: "error"});
  if (!response.ok) throw Error("QA Emulator Hub unavailable");
  const emulators = await response.json();
  for (const [name, port] of Object.entries(ports)) {
    if (name === "hub" || (backendOnly && ["auth", "functions"].includes(name))) continue;
    const target = emulators[name];
    if (!target || !isLoopback(target.host) || target.port !== port) {
      throw Error(`QA Emulator Hub missing ${name}`);
    }
  }
}

module.exports = {project, ports, environment, isLoopback, requireEnvironment, requireHub};
