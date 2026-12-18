# Services conversations rollout

Service threads and their messages live under `service_conversations`. Each participant reads their own `service_conversation_inbox/{uid}/threads` only. Firestore mutations and access to private attachments go through the Services Callables. There are no download tokens or reusable private media URLs. Published profile logos are separate from conversation attachments.

The production rules inspected for this task still allowed broad employment-session access to legacy chat documents and Storage paths. This work does not migrate those conversations or switch their access policy. In particular, the shipped `storage.rules` contains pre-existing employment changes that must not be accidentally applied as part of this rollout.

1. Compare the active production rules with the reviewed Services additions. Prepare from the active releases; apply only the Services paths, the `service_conversations` exclusion from Storage's permissive catch-all and safeguards for service notification/report fields. Keep the legacy employment rule sections unchanged. Verify the coordinator can deploy the rules in advance of any service messages being stored.
2. Apply the `threads` search index, the Services quota TTL and the two-field notification index for read receipts. Wait for the search index to become ready. Verify non-participant reads and direct Storage downloads are denied before enabling clients.
3. Deploy `sendServiceConversationMessage`, `manageServiceConversation`, `readServiceConversationAttachment`, `readServiceConversationAvatar`, `bindServiceConversationDevice`, `getServiceProviderStatistics` and the revised `sendUserNotificationPush`. No migration to or from `chats` is required.
4. Deploy paired client versions and verify the Worker, Employer and Provider flows with tester accounts. Verify opening old notifications after switching accounts does not open another account's conversation. Real subject/body content is not included in service push notifications.

`New enquiries` and `Customer-initiated conversations` count first submissions (one per Provider/customer relationship). Changes to service context do not increment them. `Client conversations` counts conversations still marked Client that were classified within the selected period. Archive is independent; it does not change classification or affect the customer.
