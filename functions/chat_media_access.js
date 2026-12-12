"use strict";

const chatRoots = new Set([
  "chat_media", "chat_audio", "chat_video", "chat_voice", "chat_attachments",
]);

function chatIdForMedia(path) {
  const [root, chatId] = path.split("/");
  if (!chatRoots.has(root)) return null;
  return chatId && ![".", ".."].includes(chatId) ? chatId : "";
}

function includesChatParticipant(chat, uid) {
  if (!chat || !uid) return false;
  if (["workerId", "employerId", "senderId", "receiverId", "targetProfileId"]
    .some((key) => chat[key] === uid)) return true;
  return ["participants", "participantIds", "members", "userIds"].some((key) => {
    const entry = chat[key];
    return Array.isArray(entry) ? entry.includes(uid) :
      entry && typeof entry === "object" && Object.hasOwn(entry, uid);
  });
}

module.exports = {chatIdForMedia, includesChatParticipant};
