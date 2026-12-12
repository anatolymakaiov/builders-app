"use strict";

const assert = require("node:assert/strict");
const test = require("node:test");
const {fields, planMembership} = require("../chat_membership_audit");
const {includesChatParticipant} = require("../chat_media_access");

test("normalization only adds an indexable copy of existing participants", () => {
  const before = {workerId: "worker", participants: {worker: true, member: true},
    participantIds: ["employer"], unreadFor: ["outsider"]};
  const plan = planMembership(before);
  assert.deepEqual(plan, {state: "wouldNormalize", participantIds: ["employer", "member", "worker"]});
  assert.ok(plan.participantIds.every((id) => includesChatParticipant(before, id)));
  assert.deepEqual(planMembership({...before, participantIds: plan.participantIds}), {state: "queryable"});
  assert.deepEqual(before.participantIds, ["employer"]);
  assert.ok(!fields.includes("unreadFor") && !fields.includes("lastMessage"));
});

test("unconfirmed maps and invalid member data are not changed", () => {
  assert.deepEqual(planMembership({participantIds: {worker: true}}), {state: "mapNeedsReview"});
  assert.deepEqual(planMembership({participants: {worker: false}}), {state: "ambiguous"});
  assert.deepEqual(planMembership({participants: ["worker", {id: "employer"}]}), {state: "ambiguous"});
  assert.deepEqual(planMembership({unreadFor: ["not-a-member"]}), {state: "empty"});
  assert.deepEqual(planMembership({workerId: "worker", userIds: {worker: true}}), {state: "queryable"});
});
