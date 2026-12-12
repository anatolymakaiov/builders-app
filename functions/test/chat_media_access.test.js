"use strict";

const assert = require("node:assert/strict");
const test = require("node:test");
const {chatIdForMedia, includesChatParticipant} = require("../chat_media_access");

test("image conversion recognizes the chat namespaces and actual membership", () => {
  assert.equal(chatIdForMedia("portfolio/owner/image"), null);
  assert.equal(chatIdForMedia("chat_attachments/chat/msg/sender/image"), "chat");
  assert.equal(chatIdForMedia("chat_voice/chat/voice"), "chat");
  assert.equal(chatIdForMedia("chat_attachments/"), "");
  for (const record of [{workerId: "worker"}, {participants: ["worker"]},
    {participantIds: {worker: true}}, {members: ["worker"]}, {userIds: ["worker"]}]) {
    assert.equal(includesChatParticipant(record, "worker"), true);
    assert.equal(includesChatParticipant(record, "outsider"), false);
  }
  assert.equal(includesChatParticipant({unreadFor: ["worker"]}, "worker"), false);
  assert.equal(includesChatParticipant(null, "worker"), false);
});
