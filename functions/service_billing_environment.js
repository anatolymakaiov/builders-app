"use strict";

const isStagingProject = (id) => typeof id === "string" &&
  !id.startsWith("demo-") && /^[a-z][a-z0-9-]{4,28}[a-z0-9]$/.test(id) &&
  id.split("-").includes("staging");

function stageOrigin(value, project) {
  if (!isStagingProject(project)) return null;
  const origin = `https://${project}.web.app`;
  return value === origin ? origin : null;
}

module.exports = {isStagingProject, stageOrigin};
