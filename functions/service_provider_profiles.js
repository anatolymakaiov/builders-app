"use strict";

const {isDeepStrictEqual} = require("node:util");

const ROLE = "service_provider";
const PRIVATE = "service_provider_accounts";
const PUBLIC = "service_provider_public_profiles";
const TYPES = new Set([
  "individual_specialist", "independent_adviser", "administrative_assistant",
  "self_employed", "sole_trader", "limited_company", "training_organisation", "other",
]);

function isServiceProvider(data) {
  return data?.role === ROLE;
}

function canUseEmploymentFeatures(data) {
  // Some legacy employment paths supported missing profiles; preserve them.
  return !isServiceProvider(data);
}

function eligibleProvider(identity) {
  return isServiceProvider(identity) && identity.active !== false &&
    !["deleted", "accountDeleted", "anonymised", "moderationHold", "profileSuspended",
      "profileHold", "accountOnHold"].some((key) => identity[key] === true) &&
    !["suspended", "on_hold"].includes(identity.status);
}

function text(value, maximum) {
  return typeof value === "string" ? value.trim().slice(0, maximum) : "";
}

function publicArea(value) {
  if (!value || typeof value !== "object" || !/^[A-Z]{2}$/.test(value.countryCode)) {
    return null;
  }
  const townCity = text(value.townCity, 80);
  // Only allow a place label and an outward district, never a precise postcode.
  if (!townCity || !/^[\p{L}\p{M} .’'-]+$/u.test(townCity)) return null;
  const area = {countryCode: value.countryCode, townCity};
  if (area.countryCode === "GB" && /^[A-Z]{1,2}\d[A-Z\d]?$/.test(value.postcodeOutward)) {
    area.postcodeOutward = value.postcodeOutward;
  }
  return area;
}

function publicProviderProjection(providerId, identity, account) {
  if (!eligibleProvider(identity) || !account ||
      account.providerId !== providerId || account.publicationState !== "published" ||
      !TYPES.has(account.providerType)) return null;
  const displayName = text(account.displayName, 100);
  if (!displayName) return null;
  const location = publicArea(account.location);
  const serviceIds = Array.isArray(account.serviceIds) ?
    [...new Set(account.serviceIds.filter((id) =>
      typeof id === "string" && /^[a-z][a-z0-9_]{1,63}$/.test(id)))].slice(0, 30) : [];
  return {providerId, providerType: account.providerType, displayName,
    bio: text(account.bio, 1200), publicationState: "published",
    ...(location ? {location} : {}), serviceIds};
}

async function syncProviderProjection(db, providerId) {
  const identity = db.collection("users").doc(providerId);
  const account = db.collection(PRIVATE).doc(providerId);
  const projection = db.collection(PUBLIC).doc(providerId);
  await db.runTransaction(async (tx) => {
    const [user, source, previous] = await tx.getAll(identity, account, projection);
    const next = publicProviderProjection(providerId, user.data(), source.data());
    if (!next) {
      if (previous.exists) tx.delete(projection);
    } else if (!previous.exists || !isDeepStrictEqual(previous.data(), next)) {
      tx.set(projection, next);
    }
  });
}

module.exports = {ROLE, PRIVATE, PUBLIC, isServiceProvider, canUseEmploymentFeatures, eligibleProvider,
  publicProviderProjection, syncProviderProjection};
