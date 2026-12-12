"use strict";

const {isStagingProject} = require("./service_billing_environment");

function requiresTesterAccess(project) {
  return !(/^demo-[a-z0-9-]+$/.test(project) || isStagingProject(project));
}

function withServiceTesterAccess(handler, {db, project, error, availability = false,
  registration = false, registrationStatus = false}) {
  return async (request) => {
    if (!requiresTesterAccess(project())) return handler(request);
    const uid = request.auth?.uid;
    if (!uid || request.auth.token?.firebase?.sign_in_provider === "anonymous") {
      if (availability) return {enabled: false};
      throw error("unauthenticated", "Sign in required.");
    }
    const firestore = db();
    const [access, flags] = await firestore.getAll(
      firestore.doc("service_tester_access/" + uid),
      firestore.doc("feature_flags/stroyka_services"),
    );
    if (flags.get("testerAccessEnabled") !== true || access.get("enabled") !== true) {
      if (availability) return {enabled: false};
      throw error("permission-denied", "Services is limited to approved testers.");
    }
    if (registration && (access.get("providerRegistration") !== true ||
        request.auth.token?.email_verified !== true)) {
      throw error("permission-denied", "Provider registration requires a tester grant.");
    }
    const result = await handler(request);
    if (!registrationStatus || !result.enabled ||
        access.get("providerRegistration") !== true ||
        request.auth.token?.email_verified !== true) {
      return result;
    }
    const person = await firestore.doc("users/" + uid).get();
    return {...result, canBegin: !person.exists};
  };
}

module.exports = {requiresTesterAccess, withServiceTesterAccess};
