"use strict";

const {AsyncLocalStorage} = require("node:async_hooks");
const {isStagingProject} = require("./service_billing_environment");
const authorizedPilot = new AsyncLocalStorage();

function serviceFeature(flags, name) {
  return flags.get(name + "Enabled") === true ||
    (!!authorizedPilot.getStore() && flags.get("testerAccessEnabled") === true &&
      flags.get("testerPilot." + name) === true);
}

function requiresTesterAccess(project) {
  return !(/^demo-[a-z0-9-]+$/.test(project) || isStagingProject(project));
}

function withServiceTesterAccess(handler, {db, project, error, availability = false,
  registration = false, registrationStatus = false}) {
  return async (request) => {
    if (!requiresTesterAccess(project())) return handler(request);
    const uid = request.auth?.uid;
    const firestore = db();
    const flagsRef = firestore.doc("feature_flags/stroyka_services");
    if (!uid || request.auth.token?.firebase?.sign_in_provider === "anonymous") {
      if (registrationStatus) {
        const flags = await flagsRef.get();
        return {enabled: flags.get("universalAccessEnabled") === true &&
          flags.get("providerOnboardingEnabled") === true && flags.get("catalogueEnabled") === true};
      }
      if (availability) return {enabled: false};
      throw error("unauthenticated", "Sign in required.");
    }
    const [access, flags] = await firestore.getAll(
      firestore.doc("service_tester_access/" + uid),
      flagsRef,
    );
    if (flags.get("universalAccessEnabled") === true) {
      if (registration && request.auth.token?.email_verified !== true) {
        throw error("permission-denied", "Verify your email before registering.");
      }
      if (!registration && !registrationStatus) {
        const person = await firestore.doc("users/" + uid).get();
        if (!["worker", "employer", "admin", "service_provider"].includes(person.get("role"))) {
          if (availability) return {enabled: false};
          throw error("permission-denied", "An eligible account is required.");
        }
      }
      // Do not redirect ordinary employment sign-ups to Provider registration.
      return handler(request);
    }
    if (flags.get("testerAccessEnabled") !== true || access.get("enabled") !== true) {
      if (availability) return {enabled: false};
      throw error("permission-denied", "Services is limited to approved testers.");
    }
    if (registration && (access.get("providerRegistration") !== true ||
        request.auth.token?.email_verified !== true)) {
      throw error("permission-denied", "Provider registration requires a tester grant.");
    }
    // Only a verified UID grant can make pilot flags visible to a handler.
    const result = await authorizedPilot.run(uid, () => handler(request));
    if (!registrationStatus || !result.enabled ||
        access.get("providerRegistration") !== true ||
        request.auth.token?.email_verified !== true) {
      return result;
    }
    const person = await firestore.doc("users/" + uid).get();
    return {...result, canBegin: !person.exists};
  };
}

module.exports = {requiresTesterAccess, withServiceTesterAccess, serviceFeature};
