"use strict";

const version = 1;
const names = ["basic", "professional", "featured"];
const PLAN_IDS = names.map((name) => "service_" + name);
const DEFAULTS = Object.fromEntries(PLAN_IDS.map((id, index) => [id, {
  id, plan: names[index], amountPence: [1900, 3900, 7900][index],
  currency: "GBP", interval: "monthly", version,
  features: {listing: true, gallery: index > 0, statistics: index > 0, sponsored: index === 2},
}]));
const PATH = "service_plan_catalogue/current";
const validAmount = (value) => Number.isSafeInteger(value) && value >= 100 && value <= 1000000;
const ms = (value) => typeof value?.toMillis === "function" ? value.toMillis() : NaN;
const DAY = 86400000;
const validDate = (value) => typeof value === "string" && /^\d{4}-\d{2}-\d{2}$/.test(value) &&
  Number.isFinite(Date.parse(value)) && new Date(value).toISOString().slice(0, 10) === value;
const dateKey = (value) => new Date(value).toISOString().slice(0, 10);

function plans(data) {
  return PLAN_IDS.map((id) => {
    const amount = data?.prices?.[id];
    const features = data?.features?.[id];
    return {...DEFAULTS[id], ...(validAmount(amount) ?
      {amountPence: amount} : {}), ...(validFeatures(id, features) ? {features} : {}),
    version: data?.revisions?.[id] ?? (validAmount(amount) ? data.version ?? version : version)};
  });
}

function validFeatures(id, value) {
  return PLAN_IDS.includes(id) && value && typeof value === "object" && Object.keys(value).length === 4 &&
    value.listing === true && ["statistics", "gallery", "sponsored"].every((key) =>
      typeof value[key] === "boolean" && (DEFAULTS[id].features[key] || !value[key]));
}

function calendarMonth(date) {
  const start = new Date(date);
  const year = start.getUTCFullYear(), month = start.getUTCMonth(), day = start.getUTCDate();
  const last = new Date(Date.UTC(year, month + 2, 0)).getUTCDate();
  return dateKey(Date.UTC(year, month + 1, Math.min(day, last)));
}

function entitlement({contract, start, end, source}, stamp) {
  const features = contract.features;
  const until = stamp(end), from = stamp(start);
  return {status: "active", source, productFamily: "services", plan: contract.plan,
    planId: contract.id, listing: true, listingStartsAt: from, listingExpiresAt: until,
    statistics: features.statistics, gallery: features.gallery, galleryExpiresAt: until,
    featured: features.sponsored, featuredStartsAt: from, featuredExpiresAt: until};
}

module.exports = {PATH, PLAN_IDS, DEFAULTS, plans, validAmount, validFeatures, DAY, ms,
  validDate, dateKey, calendarMonth, entitlement};
