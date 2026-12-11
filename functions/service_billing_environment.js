"use strict";

function stageOrigin(value, project) {
  // This checkout is intentionally impossible to activate in the production
  // Firebase project, even if someone mistakenly sets the flag or secrets.
  if (project === "builder-jobs-app") return null;
  try {
    const url = new URL(value);
    if (url.protocol !== "https:" || url.username || url.password ||
        url.search || url.hash || url.pathname !== "/" ||
        ["stroyka.uk", "www.stroyka.uk", "builder-jobs-app.web.app",
          "builder-jobs-app.firebaseapp.com"].includes(url.hostname)) return null;
    return url.origin;
  } catch (_) { return null; }
}

module.exports = {stageOrigin};
