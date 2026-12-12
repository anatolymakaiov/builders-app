"use strict";

const assert = require("node:assert/strict");
const test = require("node:test");
const {project, environment, requireEnvironment} = require("./safety.cjs");

test("QA requires the one demo project and all three exact local services", () => {
  const valid = {GCLOUD_PROJECT: project, ...Object.fromEntries(
    Object.entries(environment).map(([k, port]) => [k, "127.0.0.1:" + port]))};
  assert.doesNotThrow(() => requireEnvironment(valid));
  for (const id of ["builder-jobs-app", "stroyka-staging", "demo-other"]) {
    assert.throws(() => requireEnvironment({...valid, GCLOUD_PROJECT: id}), /demo project/);
  }
  for (const [key, port] of Object.entries(environment)) {
    for (const value of [undefined, "8.8.8.8:" + port, "127.0.0.1:1",
      "127.0.0.1:" + port + "@example.invalid"]) {
      assert.throws(() => requireEnvironment({...valid, [key]: value}), /unsafe/);
    }
  }
});
