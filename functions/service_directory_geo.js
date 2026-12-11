"use strict";

const MILE_METERS = 1609.344;
const EARTH_MILES = 6371008.8 / MILE_METERS;
const UK_BOUNDS = {south: 49, north: 61.5, west: -9, east: 2.5};
const RADII = new Set([5, 10, 25, 50, 100]);
const rad = (degrees) => degrees * Math.PI / 180;
const deg = (radians) => radians * 180 / Math.PI;

function ukPoint(value) {
  return value && Number.isFinite(value.lat) && Number.isFinite(value.lng) &&
    value.lat >= UK_BOUNDS.south && value.lat <= UK_BOUNDS.north &&
    value.lng >= UK_BOUNDS.west && value.lng <= UK_BOUNDS.east;
}

function miles(a, b) {
  const latitude = rad(b.lat - a.lat);
  const longitude = rad(b.lng - a.lng);
  const h = Math.sin(latitude / 2) ** 2 +
    Math.cos(rad(a.lat)) * Math.cos(rad(b.lat)) * Math.sin(longitude / 2) ** 2;
  return EARTH_MILES * 2 * Math.asin(Math.sqrt(Math.min(1, h)));
}

const cellDegrees = 0.5;
const index = (degree) => Math.floor(degree / cellDegrees);
const key = (lat, lng) => lat + ":" + lng;
const cell = (point) => key(index(point.lat), index(point.lng));

function cover(origin, radius) {
  const angular = radius / EARTH_MILES;
  const latDelta = deg(angular);
  const lngDelta = deg(Math.asin(Math.sin(angular) / Math.cos(rad(origin.lat))));
  const cells = [];
  for (let lat = index(Math.max(UK_BOUNDS.south, origin.lat - latDelta));
    lat <= index(Math.min(UK_BOUNDS.north, origin.lat + latDelta)); lat++) {
    for (let lng = index(Math.max(UK_BOUNDS.west, origin.lng - lngDelta));
      lng <= index(Math.min(UK_BOUNDS.east, origin.lng + lngDelta)); lng++) {
      cells.push(key(lat, lng));
    }
  }
  return cells;
}

function placeCandidate(place) {
  const point = {lat: place?.latitude, lng: place?.longitude};
  const name = typeof place?.name_1 === "string" ? place.name_1.trim().slice(0, 80) : "";
  if (!ukPoint(point) || !name || !/^(capital city|city|town|village|hamlet|other settlement|suburban area)$/i
    .test(place.local_type)) return null;
  const area = typeof place.county_unitary === "string" ? place.county_unitary.slice(0, 80) : "";
  const alternateName = typeof place.name_2 === "string" ? place.name_2.trim().slice(0, 80) : "";
  return {name, area, ...(alternateName ? {alternateName} : {}), ...point};
}

async function lookupPlaces(name, request = fetch) {
  const url = new URL("/places", "https://api.postcodes.io");
  url.searchParams.set("q", name);
  url.searchParams.set("limit", "20");
  const result = await request(url, {signal: AbortSignal.timeout(5000)});
  if (!result.ok) throw Error("Place lookup unavailable.");
  const payload = await result.json();
  if (!Array.isArray(payload.result)) throw Error("Invalid place response.");
  return payload.result.map(placeCandidate).filter(Boolean);
}

module.exports = {RADII, ukPoint, miles, cell, cover, lookupPlaces};
