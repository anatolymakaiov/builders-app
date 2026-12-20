"use strict";

const test = require("node:test");
const assert = require("node:assert/strict");
const {errorMetadata, credentialShape} = require("../service_billing_diagnostics");

test("GoCardless diagnostics retain only known error categories", () => {
  assert.deepEqual(errorMetadata(401, {error: {code: 401, type: "invalid_api_usage",
    message: "private", request_id: "private", errors: [
      {reason: "access_token_not_found", message: "private"},
      {reason: "private-example-token", links: {customer: "private"}},
    ]}}), {status: 401, code: 401, type: "invalid_api_usage",
    reasons: ["access_token_not_found", "unclassified"]});
  assert.deepEqual(errorMetadata(503, {raw: "private"}),
    {status: 503, code: null, type: null, reasons: []});
});

test("credential diagnostics expose shape but no credential material", () => {
  assert.deepEqual(credentialShape(" example-token\n"), {present: true,
    outerWhitespace: true, innerWhitespace: false, bearerPrefix: false, wrappedInQuotes: false});
  assert.equal(credentialShape("Bearer example-token").bearerPrefix, true);
  assert.equal(credentialShape('"example-token"').wrappedInQuotes, true);
});
