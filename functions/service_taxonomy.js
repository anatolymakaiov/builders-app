"use strict";

const {createHash} = require("node:crypto");
const {isDeepStrictEqual} = require("node:util");

const COLLECTION = "service_taxonomy";
const KEYS = "service_taxonomy_keys";
const BROWSE_KEYS = "browseKeys";
const LOCALES = ["en", "ru", "uk", "pl"];
const TYPES = new Set(["category", "subcategory", "service", "course", "qualification",
  "assessment", "test", "card_application_assistance", "card_renewal_assistance",
  "administrative_support"]);
const POLICIES = new Set(["activity_dependent", "administrative_only", "authorisation_required"]);
const ICONS = new Set(["folder", "accounting", "legal", "training", "construction", "business", "safety"]);
const ID = /^[a-z][a-z0-9_]{1,63}$/;
const OFQUAL = /^(\d{3})\/(\d{4})\/([0-9X])$/;
const ALLOWED = new Set(["id", "parentId", "rootId", "name", "type", "aliases", "active",
  "displayOrder", "labels", "officialCode", "codeSystem", "level",
  "awardingOrganisation", "sourceUrl", "lastChecked", "replacementId", "policy", "icon"]);
const hash = (value) => createHash("sha256").update(value).digest("hex");
function stableJson(value) {
  if (Array.isArray(value)) return "[" + value.map(stableJson).join(",") + "]";
  if (value !== null && typeof value === "object") {
    return "{" + Object.keys(value).sort().map((key) => JSON.stringify(key) +
      ":" + stableJson(value[key])).join(",") + "}";
  }
  return JSON.stringify(value);
}
const entryHash = (entry) => hash(stableJson(entry));

function normalize(value) {
  return value.normalize("NFKD").toLowerCase().replace(/ł/g, "l").replace(/\p{M}/gu, "")
    .replace(/[^\p{L}\p{N}]+/gu, " ").trim();
}

function httpsSource(value) {
  if (typeof value !== "string" || value.length > 800 || /\s/.test(value)) return false;
  try {
    const url = new URL(value);
    return url.protocol === "https:" && !url.username && !url.password && url.hostname.includes(".");
  } catch (_) {
    return false;
  }
}

function plain(value, max) {
  return typeof value === "string" && value.length > 0 && value.length <= max &&
    value === value.trim() && !/[\p{Cc}\p{Cf}]/u.test(value);
}

function validDate(value) {
  if (typeof value !== "string" || !/^\d{4}-\d{2}-\d{2}$/.test(value)) return false;
  const parsed = new Date(value + "T00:00:00Z");
  return !isNaN(parsed) && parsed.toISOString().slice(0, 10) === value;
}

function validateEntry(entry) {
  const bad = (field) => { throw Error((entry?.id || "entry") + ": invalid " + field); };
  if (!entry || typeof entry !== "object" || Array.isArray(entry) ||
      Object.keys(entry).some((key) => !ALLOWED.has(key))) bad("fields");
  if (typeof entry.id !== "string" || !ID.test(entry.id) ||
      typeof entry.rootId !== "string" || !ID.test(entry.rootId) ||
      !TYPES.has(entry.type)) bad("identity/type");
  const heading = entry.type === "category" || entry.type === "subcategory";
  if (entry.type === "category" ? entry.rootId !== entry.id || entry.parentId !== null :
    typeof entry.parentId !== "string" || !ID.test(entry.parentId) || entry.parentId === entry.id) bad("parent");
  if (!plain(entry.name, 200) || !normalize(entry.name) || typeof entry.active !== "boolean" ||
      !Number.isInteger(entry.displayOrder) || entry.displayOrder < 0 ||
      entry.displayOrder > 999999) bad("display fields");
  if (!Array.isArray(entry.aliases) || entry.aliases.length > 12 ||
      entry.aliases.some((alias) => !plain(alias, 80) || !normalize(alias)) ||
      new Set(entry.aliases.map(normalize)).size !== entry.aliases.length ||
      entry.aliases.some((alias) => normalize(alias) === normalize(entry.name))) bad("aliases");
  if (heading) {
    if (!entry.labels || Object.keys(entry.labels).length !== LOCALES.length ||
        LOCALES.some((locale) => !plain(entry.labels[locale], 100)) ||
        entry.labels.en !== entry.name) bad("localized labels");
  } else if (entry.labels !== undefined) bad("labels on canonical leaf");
  if (entry.policy !== undefined && !POLICIES.has(entry.policy)) bad("policy");
  if (entry.icon !== undefined && (!heading || !ICONS.has(entry.icon))) bad("icon");
  if (entry.awardingOrganisation !== undefined && !plain(entry.awardingOrganisation, 120)) bad("awarding organisation");
  if (entry.level !== undefined && !plain(entry.level, 35)) bad("level");
  if (entry.sourceUrl !== undefined || entry.lastChecked !== undefined) {
    if (!httpsSource(entry.sourceUrl) || !validDate(entry.lastChecked)) bad("source provenance");
  }
  if (entry.officialCode !== undefined || entry.codeSystem !== undefined) {
    if (!plain(entry.officialCode, 35) || typeof entry.codeSystem !== "string" ||
        !ID.test(entry.codeSystem) || !normalize(entry.officialCode) || !entry.sourceUrl ||
        (entry.codeSystem === "ofqual" && !OFQUAL.test(entry.officialCode))) bad("official code");
  }
  if (entry.type === "qualification" &&
      (!entry.sourceUrl || !entry.awardingOrganisation || !entry.level)) bad("qualification evidence");
  if (entry.replacementId !== undefined && (entry.active ||
      typeof entry.replacementId !== "string" || !ID.test(entry.replacementId) ||
      entry.replacementId === entry.id)) bad("replacement");
  return entry;
}

function uniqueness(entry) {
  return [
    "name:" + [entry.rootId, entry.type, normalize(entry.name)].join(":"),
    ...(entry.officialCode ? ["code:" + entry.codeSystem + ":" +
      normalize(entry.officialCode).replaceAll(" ", "")] : []),
  ];
}

function validateTree(entries) {
  const byId = new Map();
  const unique = new Map();
  for (const entry of entries) {
    validateEntry(entry);
    if (byId.has(entry.id)) throw Error("Duplicate ID: " + entry.id);
    byId.set(entry.id, entry);
    for (const key of uniqueness(entry)) {
      if (unique.has(key)) throw Error("Duplicate " + key + ": " + unique.get(key) + ", " + entry.id);
      unique.set(key, entry.id);
    }
  }
  for (const entry of entries) {
    if (entry.type !== "category") {
      const parent = byId.get(entry.parentId);
      const expected = entry.type === "subcategory" ? "category" : "subcategory";
      if (parent?.type !== expected || parent.rootId !== entry.rootId ||
          (entry.active && !parent.active)) throw Error("Invalid hierarchy: " + entry.id);
    }
    if (entry.replacementId) {
      const next = byId.get(entry.replacementId);
      if (!next?.active || next.type !== entry.type || next.rootId !== entry.rootId || next.policy !== entry.policy) {
        throw Error("Invalid replacement: " + entry.id);
      }
    }
  }
}

function plainEntry(data) {
  if (!data) return null;
  return Object.fromEntries(Object.entries(data).filter(([key]) => ALLOWED.has(key)));
}

function rank(entry) {
  return String(entry.displayOrder).padStart(6, "0") + ":" + entry.id;
}

function searchPhrases(entry) {
  const result = new Set();
  const phrases = [entry.name, ...entry.aliases, ...Object.values(entry.labels || {})];
  if (entry.officialCode) {
    phrases.push(entry.officialCode, normalize(entry.officialCode).replaceAll(" ", ""));
  }
  for (const phrase of phrases) {
    const words = normalize(phrase).split(" ");
    for (let i = 0; i < words.length; i++) {
      // Store all word-aligned starts, not every arbitrary substring.
      const suffix = Array.from(words.slice(i).join(" ")).slice(0, 64);
      for (let length = 2; length <= suffix.length; length++) {
        if (suffix[length - 1] !== " ") result.add(suffix.slice(0, length).join(""));
      }
    }
  }
  return result;
}

function indexEntry(entry) {
  const tokens = new Set();
  const browseKeys = [];
  const visibility = entry.active ? ["a", "i"] : ["i"];
  const scopes = entry.type === "category" ? ["roots"] : ["p:" + entry.parentId];
  for (const status of visibility) {
    for (const scope of scopes) {
      const key = status + "|" + scope;
      tokens.add(key);
      browseKeys.push(key);
    }
    for (const phrase of searchPhrases(entry)) {
      tokens.add(status + "|s|" + phrase);
      tokens.add(status + "|r:" + entry.rootId + "|" + phrase);
    }
  }
  if (tokens.size > 6000) throw Error("Search index too large: " + entry.id);
  return {rank: rank(entry), lookup: [...tokens], browseKeys};
}

async function saveEntry(db, tx, entry, options = {}) {
  validateEntry(entry);
  const collection = db.collection(COLLECTION);
  const entryRef = collection.doc(entry.id);
  const existing = await tx.get(entryRef);
  const current = plainEntry(existing.data());
  if (options.expectMissing && existing.exists) throw Error("Entry ID already exists");
  if (Object.hasOwn(options, "expected") && !isDeepStrictEqual(current, options.expected)) {
    throw Error("Entry changed after dry-run or planning: " + entry.id);
  }
  if (current && (current.rootId !== entry.rootId || current.type !== entry.type ||
      (current.parentId !== entry.parentId && !options.adminEdit) ||
      (!options.adminEdit && (current.officialCode !== entry.officialCode || current.codeSystem !== entry.codeSystem)))) {
    throw Error("Invalid change to canonical identity: " + entry.id);
  }
  const unique = uniqueness(entry);
  const previous = current ? uniqueness(current) : [];
  const claims = db.collection(KEYS);
  const refFor = (key) => claims.doc(hash(key));
  const all = [...new Set([...unique, ...previous])];
  const claimSnapshots = await tx.getAll(...all.map(refFor));
  for (const [i, doc] of claimSnapshots.entries()) {
    if (unique.includes(all[i]) && doc.exists && doc.data().entryId !== entry.id) {
      throw Error("Duplicate catalogue entry: " + all[i]);
    }
  }
  if (entry.parentId) {
    const parent = (await tx.get(collection.doc(entry.parentId))).data();
    const expected = entry.type === "subcategory" ? "category" : "subcategory";
    if (parent?.type !== expected || parent.rootId !== entry.rootId ||
        (entry.active && !parent.active)) throw Error("Invalid parent");
  }
  if (entry.replacementId) {
    const next = (await tx.get(collection.doc(entry.replacementId))).data();
    if (!next?.active || next.type !== entry.type || next.rootId !== entry.rootId ||
        next.policy !== entry.policy) {
      throw Error("Invalid replacement");
    }
  }
  if (current?.active && !entry.active) {
    const [children, redirects] = await Promise.all([
      tx.get(collection.where(BROWSE_KEYS, "array-contains", "a|p:" + entry.id).limit(1)),
      tx.get(collection.where("replacementId", "==", entry.id).limit(1)),
    ]);
    if (!children.empty || !redirects.empty) throw Error("Invalid retirement: active children or replacements reference this entry");
  }
  if (current && current.policy !== entry.policy &&
      !(await tx.get(collection.where("replacementId", "==", entry.id).limit(1))).empty) {
    throw Error("Invalid policy change for a replacement target");
  }
  // Seed metadata is kept only when applied by the seed; admin edits prevent
  // future seeds from silently replacing the edited entry.
  tx.set(entryRef, {...entry, ...indexEntry(entry),
    ...(options.seed ? {seedHash: entryHash(entry)} : {})});
  for (const key of unique) tx.set(refFor(key), {entryId: entry.id});
  for (const [i, key] of all.entries()) {
    if (!unique.includes(key) && claimSnapshots[i].data()?.entryId === entry.id) tx.delete(refFor(key));
  }
}

module.exports = {COLLECTION, ID, TYPES, hash, entryHash, normalize, plain, httpsSource, validateEntry,
  validateTree, plainEntry, indexEntry, saveEntry};
