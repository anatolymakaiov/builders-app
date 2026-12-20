"use strict";

const types = new Set(["invalid_api_usage", "invalid_state", "validation_failed", "gocardless"]);
const reasons = new Set([
  "access_token_not_found", "access_token_not_active", "access_token_revoked",
  "missing_authorization_header", "invalid_authorization_header", "forbidden",
  "insufficient_permissions", "insufficient_permissions_continue_on_dashboard",
  "invalid_api_version", "unsupported_api_version", "rate_limit_exceeded",
  "idempotent_creation_conflict", "invalid_state", "validation_failed",
  "invalid_document", "invalid_json", "not_found", "not_acceptable",
  "unsupported_media_type", "request_entity_too_large", "required", "invalid",
]);

// Only provider-defined categories are emitted. Never return free-text messages,
// resource IDs, request bodies, headers or bank/customer details.
function errorMetadata(status, body) {
  const error = body?.error;
  return {status, code: Number.isInteger(error?.code) && error.code >= 400 && error.code <= 599 ?
    error.code : null, type: types.has(error?.type) ? error.type : null,
  reasons: [...new Set((Array.isArray(error?.errors) ? error.errors : []).slice(0, 10)
    .map((item) => reasons.has(item?.reason) ? item.reason : "unclassified"))]};
}

function credentialShape(token) {
  return {present: typeof token === "string" && token.length > 0,
    outerWhitespace: typeof token === "string" && token !== token.trim(),
    innerWhitespace: typeof token === "string" && /\s/u.test(token.trim()),
    bearerPrefix: typeof token === "string" && /^Bearer\s/i.test(token.trim()),
    wrappedInQuotes: typeof token === "string" && /^(?:".*"|'.*')$/su.test(token.trim())};
}

module.exports = {errorMetadata, credentialShape};
