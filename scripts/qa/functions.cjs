"use strict";

const {requireEnvironment, project, isLoopback} = require("./safety.cjs");
if (process.env.GCLOUD_PROJECT !== project) throw Error("QA demo project required");
if (process.env.FUNCTION_TARGET) requireEnvironment();

function localOnly(input) {
  let host;
  try {
    if (typeof input === "string" || input instanceof URL || typeof input?.url === "string") {
      host = new URL(input?.url || input).hostname;
    } else {
      host = input?.hostname || input?.host || "localhost";
    }
  } catch (_) {
    throw Error("QA rejected an invalid outbound target");
  }
  if (!isLoopback(host)) throw Error("QA blocked an outbound request");
}
for (const protocol of ["node:http", "node:https"]) {
  const mod = require(protocol);
  for (const name of ["request", "get"]) {
    const original = mod[name];
    mod[name] = function (input, ...args) {
      localOnly(input);
      return original.call(this, input, ...args);
    };
  }
}
const fetchOriginal = global.fetch;
global.fetch = function (input, args = {}) {
  localOnly(input);
  return fetchOriginal(input, {...args, redirect: "error"});
};
const functions = require("./entry.json").source;
const source = require(functions);
for (const name of [
  "checkRegistrationIdentity",
  "serviceProviderRegistrationAvailable", "beginServiceProviderRegistration",
  "getServiceProviderWorkspace", "saveServiceProviderWorkspace",
  "browseServiceTaxonomy", "getServiceTaxonomyEntry",
]) exports[name] = source[name];
