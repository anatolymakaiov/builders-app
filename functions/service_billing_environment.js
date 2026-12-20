"use strict";

const isStagingProject = (id) => typeof id === "string" &&
  !id.startsWith("demo-") && /^[a-z][a-z0-9-]{4,28}[a-z0-9]$/.test(id) &&
  id.split("-").includes("staging");

function stageOrigin(value, project) {
  if (!isStagingProject(project)) return null;
  const origin = `https://${project}.web.app`;
  return value === origin ? origin : null;
}

function testOrigin(value, project) {
  return project === "builder-jobs-app" && value === "https://www.stroyka.uk" ? value : null;
}

function sandboxTester(flags, uid) {
  return typeof uid === "string" && Array.isArray(flags.get("sandboxTesterUids")) &&
    flags.get("sandboxTesterUids").includes(uid);
}

function sandboxVisible(rights, flags, provider, viewer) {
  const testProviders = flags.get("sandboxTestProviderUids");
  if (Array.isArray(testProviders) && testProviders.includes(provider)) {
    return sandboxTester(flags, provider) && sandboxTester(flags, viewer) &&
      (rights?.source !== "gocardless_sandbox" || flags.get("sandboxBillingEnabled") === true);
  }
  if (rights?.source !== "gocardless_sandbox") return true;
  return flags.get("sandboxBillingEnabled") === true &&
    (!rights.sandboxTestOnly || (sandboxTester(flags, provider) && sandboxTester(flags, viewer)));
}

module.exports = {isStagingProject, stageOrigin, testOrigin, sandboxTester, sandboxVisible};
