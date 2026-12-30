const crypto = require("crypto");
const { onDocumentCreated, onDocumentUpdated, onDocumentWritten } = require("firebase-functions/v2/firestore");
const { HttpsError, onCall, onRequest } = require("firebase-functions/v2/https");
const { onSchedule } = require("firebase-functions/v2/scheduler");
const { onInit } = require("firebase-functions/v2/core");
const { defineSecret } = require("firebase-functions/params");
const {getApp, initializeApp} = require("firebase-admin/app");
const {getAuth} = require("firebase-admin/auth");
const {FieldPath, FieldValue, getFirestore, Timestamp} = require("firebase-admin/firestore");
const {getMessaging} = require("firebase-admin/messaging");
const {getStorage} = require("firebase-admin/storage");
const {convertHeicToJpeg} = require("./web_image_derivative");
const {chatIdForMedia, includesChatParticipant} = require("./chat_media_access");
const {
  SUCCESSFUL_PAYMENT_STATUSES,
  PENDING_PAYMENT_STATUSES,
  nextScheduledCharge,
  latestConfirmedPayment,
} = require("./gocardless_state");
const {
  hasAcceptedWorkRelationship,
} = require("./review_eligibility");
const {
  normalizedMemberIds,
  selectAuthorizedAccountLinkGroup,
} = require("./account_linking");
const {report: adminAnalyticsReport} = require("./admin_analytics");
const {isOpenForHiring} = require("./vacancy_state");
const {normalized: adminDirectoryNormalized, filterDirectoryRecord,
  broadcastTargetId, matchesBroadcastAudience} =
  require("./admin_directory");
const {adminSubscriptionSummary} = require("./admin_subscription_summary");
const {publicProfile} = require("./profile_projections");
const {createTaxonomyHandlers} = require("./service_taxonomy_api");
const {createProviderWorkspace} = require("./service_provider_workspace");
const {createProviderMedia, linkedProviderAvatar} = require("./service_provider_media");
const {createProviderDocuments} = require("./service_provider_documents");
const {createDirectory} = require("./service_directory");
const {createServiceConversations} = require("./service_conversations");
const {createServiceReviews} = require("./service_reviews");
const {createProviderStats} = require("./service_provider_stats");
const {createServiceBilling} = require("./service_billing");
const {errorMetadata: servicesApiError, credentialShape} = require("./service_billing_diagnostics");
const {createServiceAdmin} = require("./service_admin");
const {createServiceAdminMedia} = require("./service_admin_media");
const {withServiceTesterAccess} = require("./service_tester_access");
const {isStagingProject, stageOrigin, testOrigin} = require("./service_billing_environment");
const {PRIVATE: serviceProviderAccounts, isServiceProvider, eligibleProvider,
  canUseEmploymentFeatures, syncProviderProjection} =
  require("./service_provider_profiles");
const {identityInUse} = require("./registration_identity_lookup");
const {inviteWorkers, respondToInvitation, closeInvitations,
  markApplicationInvitations} = require("./vacancy_invitations");
const {PLANS: STROYKA_COMMERCIAL_PLANS, planForBilling,
  resolveEmployerEntitlements} =
  require("./employer_entitlements");
const {createAcceptedAssignments} = require("./site_assignments");
const {recomputeWorkerAvailability} = require("./recompute_worker_availability");
const {validOffsets, syncReminders, deliverDueReminders} =
  require("./operational_reminders");
const {safeState: safeAskState, safeProfile: safeAskProfile,
  interpretWithOpenAI, failureCategory: askFailureCategory,
  requestProblem: askRequestProblem,
  rateLimitExceeded: askRateLimitExceeded, ukDateIso,
  requestLocalDate: askRequestLocalDate} =
  require("./ask_stroyka_intent");
const {validateVoiceRequest, transcribeWithOpenAI, voiceRoleAllowed} =
  require("./ask_stroyka_voice");

initializeApp();

const functionsProject = process.env.GCLOUD_PROJECT || process.env.GCP_PROJECT ||
  getApp().options.projectId || "";
const servicesSandboxStaging = isStagingProject(functionsProject);
// Firebase resolves declared parameters even for filtered deployments.
// Never provision unrelated production credentials in the Services sandbox.
const productionSecret = (name) => servicesSandboxStaging ? {name, value: () => {
  throw new HttpsError("failed-precondition", "This integration is unavailable in Services staging.");
}} : defineSecret(name);

function serviceResources(options = {}) {
  return servicesSandboxStaging ? {...options, minInstances: 0,
    maxInstances: Math.min(options.maxInstances || 3, 3)} : options;
}

function serviceCall(handler, {availability = false, registration = false,
  registrationStatus = false, ...options} = {}) {
  return onCall(serviceResources(options), withServiceTesterAccess(handler, {
    db: getFirestore, project: () => process.env.GCLOUD_PROJECT ||
      process.env.GCP_PROJECT || getApp().options.projectId || "",
    error: (code, message) => new HttpsError(code, message),
    availability, registration, registrationStatus,
  }));
}

const providerWorkspace = createProviderWorkspace(() => getFirestore(),
  (code, message, details) => new HttpsError(code, message, details),
  () => FieldValue.serverTimestamp());
exports.serviceProviderRegistrationAvailable = serviceCall(providerWorkspace.availability,
  {availability: true, registrationStatus: true});
exports.beginServiceProviderRegistration = serviceCall(providerWorkspace.begin, {registration: true});
exports.getServiceProviderWorkspace = serviceCall(providerWorkspace.get);
exports.saveServiceProviderWorkspace = serviceCall(providerWorkspace.save);
const providerMedia = createProviderMedia(() => getFirestore(), () => getStorage().bucket(),
  (code, message) => new HttpsError(code, message), () => FieldValue.serverTimestamp());
exports.listServiceProviderMedia = serviceCall(providerMedia.list);
exports.readServiceProviderMedia = serviceCall(providerMedia.read, {memory: "256MiB", concurrency: 4, maxInstances: 6});
exports.addServiceProviderMedia = serviceCall(providerMedia.add, {memory: "256MiB", concurrency: 4, maxInstances: 6});
exports.removeServiceProviderMedia = serviceCall(providerMedia.remove);
exports.manageServiceProviderDocuments = serviceCall(createProviderDocuments({db: () => getFirestore(),
  bucket: () => getStorage().bucket(), active: isActiveUserDocument,
  error: (code, message) => new HttpsError(code, message), stamp: (time) => Timestamp.fromMillis(time)}),
  {memory: "256MiB", concurrency: 2, maxInstances: 3});

const serviceTaxonomy = createTaxonomyHandlers(() => getFirestore(),
  (code, message) => new HttpsError(code, message),
  (date) => Timestamp.fromDate(date), undefined, async (tx, owner, id, status, person) => {
    const locale = String(person.settings?.language || person.language || "en").split(/[-_]/)[0];
    const labels = {
      approved: ["Service request approved", "Запрос услуги одобрен", "Запит послуги схвалено", "Zatwierdzono prośbę o usługę"],
      merged: ["Service request matched to an existing entry", "Запрос связан с существующей услугой", "Запит пов’язано з наявною послугою", "Połączono prośbę z istniejącą usługą"],
      rejected: ["Service request declined", "Запрос услуги отклонён", "Запит послуги відхилено", "Odrzucono prośbę o usługę"],
      clarification: ["Clarification requested for a service", "Нужно уточнение по услуге", "Потрібне уточнення послуги", "Potrzebne jest wyjaśnienie usługi"],
    };
    const title = labels[status][Math.max(0, ["en", "ru", "uk", "pl"].indexOf(locale))];
    await reviewNotification(tx, owner, "service-proposal-" + id, {type: "service_proposal_" + status,
      category: "system", title, body: "STROYKA Services", targetType: "service_proposal", targetId: id});
  });
exports.browseServiceTaxonomy = serviceCall(serviceTaxonomy.browse);
exports.getServiceTaxonomySnapshot = serviceCall(serviceTaxonomy.snapshot);
exports.getServiceTaxonomyEntry = serviceCall(serviceTaxonomy.get);
exports.proposeServiceTaxonomyEntry = serviceCall(serviceTaxonomy.propose);
exports.reviewServiceTaxonomyProposal = serviceCall(serviceTaxonomy.review);
exports.putServiceTaxonomyEntry = serviceCall(serviceTaxonomy.put);
exports.manageOwnServiceProposals = serviceCall(serviceTaxonomy.ownerRequests);

const serviceDirectory = createDirectory({
  db: () => getFirestore(),
  error: (code, message) => new HttpsError(code, message),
  timestamp: (time) => Timestamp.fromMillis(time),
  bucket: () => getStorage().bucket(),
  active: isActiveUserDocument,
});
exports.serviceDirectoryAvailable = serviceCall(serviceDirectory.availability, {availability: true});
exports.findServiceDirectoryLocalities = serviceCall(serviceDirectory.locality);
exports.searchServiceDirectory = serviceCall(serviceDirectory.search);
const serviceConversations = createServiceConversations({db: () => getFirestore(),
  bucket: () => getStorage().bucket(), directory: serviceDirectory, active: isActiveUserDocument,
  error: (code, message) => new HttpsError(code, message),
  timestamp: (ms) => Timestamp.fromMillis(ms), increment: (value) => FieldValue.increment(value)});
const serviceMessageResources = serviceResources({memory: "512MiB", concurrency: 4, maxInstances: 12});
const startServiceConversation = withServiceTesterAccess(serviceConversations.send, {
  db: getFirestore, project: () => process.env.GCLOUD_PROJECT || getApp().options.projectId || "",
  error: (code, message) => new HttpsError(code, message),
});
exports.sendServiceConversationMessage = onCall(serviceMessageResources, (request) =>
  request.data?.conversationId == null ? startServiceConversation(request) : serviceConversations.send(request));
exports.manageServiceConversation = onCall(serviceResources(), serviceConversations.action);
exports.readServiceConversationAttachment = onCall(serviceMessageResources, serviceConversations.readAttachment);
exports.readServiceConversationAvatar = onCall(serviceMessageResources, serviceConversations.readAvatar);
exports.getServiceConversationContact = serviceCall(serviceConversations.callContact);
exports.bindServiceConversationDevice = onCall(serviceResources(), serviceConversations.bindDevice);
const serviceReviewError = (code, message) => new HttpsError(code, message);
const serviceReviewStamp = (time) => Timestamp.fromMillis(time);
const serviceAdmin = createServiceAdmin({db: () => getFirestore(), error: serviceReviewError,
  active: isActiveUserDocument, stamp: serviceReviewStamp});
exports.readServiceManagement = serviceCall(serviceAdmin.read);
exports.updateServiceManagement = serviceCall(serviceAdmin.act);
exports.manageServiceProviderPhotos = serviceCall(createServiceAdminMedia({db: () => getFirestore(), bucket: () => getStorage().bucket(),
    active: isActiveUserDocument, error: serviceReviewError, stamp: serviceReviewStamp}), {memory: "256MiB", concurrency: 2, maxInstances: 5, timeoutSeconds: 120});
const providerStats = createProviderStats({
  db: () => getFirestore(), directory: serviceDirectory, error: serviceReviewError,
  timestamp: serviceReviewStamp, increment: (amount) => FieldValue.increment(amount),
});
exports.getServiceDirectoryProfile = serviceCall((request) =>
  serviceDirectory.profile(request, providerStats.record));
exports.listPublicServiceReviews = serviceCall(serviceDirectory.listReviews);
exports.recordServiceProviderContact = serviceCall(providerStats.interaction);
exports.getServiceProviderStatistics = serviceCall(providerStats.dashboard);
const serviceReviews = createServiceReviews({
  db: () => getFirestore(), error: serviceReviewError, active: isActiveUserDocument,
  notify: reviewNotification, stamp: serviceReviewStamp,
  identityEmail: async (uid) => {
    try {
      return (await getAuth().getUser(uid)).email;
    } catch (error) {
      if (error.code === "auth/user-not-found") return null;
      throw error;
    }
  },
});
exports.submitServiceReview = serviceCall(serviceReviews.submit);
exports.getOwnServiceReview = serviceCall(serviceReviews.mine);
exports.getServiceReviewNotice = serviceCall(serviceReviews.notice);
exports.decideServiceReview = serviceCall(serviceReviews.decide);
exports.listProviderServiceReviews = serviceCall(serviceReviews.owned);
exports.respondToServiceReview = serviceCall(serviceReviews.respond);
exports.reportServiceReview = serviceCall(serviceReviews.report);
exports.listServiceReviewModeration = serviceCall(serviceReviews.queue);
exports.moderateServiceReview = serviceCall(serviceReviews.moderate);
exports.getServiceDirectoryImage = serviceCall(serviceDirectory.image, {memory: "256MiB", concurrency: 6, maxInstances: 8});
exports.reportServiceDirectoryProvider = serviceCall(serviceDirectory.report);

const askStroykaApiKey = productionSecret("ASK_STROYKA_OPENAI_API_KEY");

const employerVacancyAi = require("./employer_vacancy_ai").createHandlers({
  getDb: () => getFirestore(),
  secret: () => askStroykaApiKey.value(),
  error: (code, reason) => new HttpsError(code, "Vacancy assistant request failed.", {reason}),
  active: isActiveUserDocument,
  timestampFromMillis: (millis) => Timestamp.fromMillis(millis),
});
const employerVacancyAiOptions = {secrets: [askStroykaApiKey],
  timeoutSeconds: 60, memory: "256MiB", maxInstances: 10};
exports.transcribeEmployerVacancyVoice = onCall(
  employerVacancyAiOptions, employerVacancyAi("transcribe"));
exports.extractEmployerVacancyDraft = onCall(
  employerVacancyAiOptions, employerVacancyAi("extract"));

exports.transcribeAskStroykaVoice = onCall({secrets: [askStroykaApiKey],
  timeoutSeconds: 60, memory: "256MiB"}, async (request) => {
  const validation = validateVoiceRequest(request.auth, request.data);
  if (validation.problem) {
    if (validation.problem === "invalid-argument") {
      console.warn("ASK_STROYKA_VOICE_REJECTED", {stage: "audio_validation",
        platform: request.data?.platform === "android" ? "android" :
          request.data?.platform === "ios" ? "ios" : "unknown",
        encodedLength: typeof request.data?.audioBase64 === "string" ?
          request.data.audioBase64.length : 0,
        mimeType: request.data?.mimeType === "audio/mp4" ? "audio/mp4" : "other",
        durationMs: Number.isInteger(request.data?.durationMs) ?
          request.data.durationMs : null});
    }
    throw new HttpsError(validation.problem,
      validation.problem === "unauthenticated" ? "Sign in required." :
        "Record a supported voice request.");
  }
  const uid = request.auth.uid;
  const db = getFirestore();
  const [profile, settings] = await Promise.all([
    db.collection("users").doc(uid).get(),
    db.collection("feature_flags").doc("ask_stroyka").get(),
  ]);
  if (!profile.exists ||
      !voiceRoleAllowed(profile.get("role"), request.data?.mode)) {
    throw new HttpsError("permission-denied", "Account not allowed to transcribe.");
  }
  if (settings.get("enabled") === false || !askStroykaApiKey.value()) {
    throw new HttpsError("unavailable", "Voice search is temporarily unavailable.");
  }
  const now = new Date();
  const day = ukDateIso(now);
  const minute = Math.floor(now.getTime() / 60000);
  const limitRef = db.collection("ai_voice_limits").doc(`${uid}_${day}`);
  await db.runTransaction(async (tx) => {
    const snapshot = await tx.get(limitRef);
    const count = snapshot.get("count") || 0;
    const minuteCount = snapshot.get("minute") === minute ?
      snapshot.get("minuteCount") || 0 : 0;
    if (count >= 40 || minuteCount >= 5) {
      throw new HttpsError("resource-exhausted", "Please try again later.");
    }
    tx.set(limitRef, {count: count + 1, minute,
      minuteCount: minuteCount + 1,
      expiresAt: Timestamp.fromMillis(now.getTime() + 172800000)},
    {merge: true});
  });
  const started = Date.now();
  try {
    const text = await transcribeWithOpenAI({apiKey: askStroykaApiKey.value(),
      audio: validation.audio});
    console.info("ASK_STROYKA_VOICE", {ok: true,
      latencyMs: Date.now() - started, durationMs: validation.durationMs});
    return {text};
  } catch (error) {
    const reason = askFailureCategory(error);
    console.warn("ASK_STROYKA_VOICE_FAILED", {latencyMs: Date.now() - started,
      reason});
    if (reason === "provider_http_400") {
      throw new HttpsError("invalid-argument", "Record a supported voice request.");
    }
    if (reason === "provider_http_413" || reason === "provider_http_429") {
      throw new HttpsError("resource-exhausted", "Please try again later.");
    }
    throw new HttpsError("unavailable", "Voice search is temporarily unavailable.");
  }
});

exports.interpretAskStroyka = onCall({secrets: [askStroykaApiKey],
  timeoutSeconds: 25, memory: "256MiB"}, async (request) => {
  const text = request.data?.text;
  const requestError = askRequestProblem(request.auth, request.data);
  if (requestError === "unauthenticated") {
    throw new HttpsError("unauthenticated", "Sign in required.");
  }
  if (requestError) {
    throw new HttpsError("invalid-argument", "Enter a short job search request.");
  }
  const uid = request.auth.uid;
  const db = getFirestore();
  const [profile, settings] = await Promise.all([
    db.collection("users").doc(uid).get(),
    db.collection("feature_flags").doc("ask_stroyka").get(),
  ]);
  if (!profile.exists || profile.get("role") !== "worker") {
    throw new HttpsError("permission-denied", "Worker account required.");
  }
  if (settings.get("enabled") === false || !askStroykaApiKey.value()) {
    throw new HttpsError("unavailable", "Ask STROYKA is temporarily unavailable.");
  }
  const now = new Date();
  const day = ukDateIso(now);
  const minute = Math.floor(now.getTime() / 60000);
  const limitRef = db.collection("ai_request_limits").doc(`${uid}_${day}`);
  await db.runTransaction(async (tx) => {
    const snapshot = await tx.get(limitRef);
    const count = snapshot.get("count") || 0;
    const minuteCount = snapshot.get("minute") === minute ?
      snapshot.get("minuteCount") || 0 : 0;
    if (askRateLimitExceeded(count, minuteCount)) {
      throw new HttpsError("resource-exhausted", "Please try again later.");
    }
    tx.set(limitRef, {count: count + 1, minute,
      minuteCount: minuteCount + 1,
      expiresAt: Timestamp.fromMillis(now.getTime() + 172800000)},
    {merge: true});
  });
  const started = Date.now();
  try {
    const context = safeAskProfile(profile.data());
    const result = await interpretWithOpenAI({apiKey: askStroykaApiKey.value(),
      text: text.trim(), state: safeAskState(request.data.state),
      profile: context, now: askRequestLocalDate(request.data, now)});
    console.info("ASK_STROYKA", {intent: result.intent.intent,
      latencyMs: Date.now() - started, tokens: result.usage});
    if (result.intent.intent !== "find_job") return result.intent;
    return {...result.intent,
      tradePhrase: result.intent.tradePhrase || context.primaryTradeId ||
        context.tradeIds[0] || null,
      location: result.intent.location || context.city || context.region || null,
      availableFrom: result.intent.availableFrom ||
        (context.availabilityStatus === "available_from" ?
          context.availableFrom : null)};
  } catch (error) {
    console.warn("ASK_STROYKA_FAILED", {latencyMs: Date.now() - started,
      reason: askFailureCategory(error)});
    throw new HttpsError("unavailable", "Ask STROYKA is temporarily unavailable.");
  }
});

exports.syncSiteEventReminders = onDocumentWritten("site_events/{eventId}", async (event) => {
  await syncReminders(getFirestore(), "site_event", event.params.eventId,
    event.data?.after?.data(), FieldValue);
});

exports.syncWorkerCalendarReminders = onDocumentWritten(
  "users/{workerId}/calendar_events/{eventId}", async (event) => {
    const data = event.data?.after?.data();
    await syncReminders(getFirestore(), "worker_event",
      `${event.params.workerId}:${event.params.eventId}`,
      data?.workerId === event.params.workerId ? data : null,
      FieldValue);
  });

exports.syncAssignmentReminders = onDocumentWritten("assignments/{assignmentId}", async (event) => {
  await syncReminders(getFirestore(), "assignment", event.params.assignmentId,
    event.data?.after?.data(), FieldValue);
});

exports.deliverOperationalReminders = onSchedule({
  schedule: "every 1 minutes", timeZone: "Etc/UTC",
}, async () => {
  await deliverDueReminders(getFirestore(), new Date(), FieldValue);
});

exports.setAssignmentReminderPreferences = onCall(async (request) => {
  if (!request.auth) throw new HttpsError("unauthenticated", "Sign in required.");
  const {assignmentId, startOffsets, finishOffsets} = request.data || {};
  if (typeof assignmentId !== "string" ||
      !/^[A-Za-z0-9_-]{10,150}$/.test(assignmentId) ||
      !validOffsets(startOffsets) || !validOffsets(finishOffsets)) {
    throw new HttpsError("invalid-argument", "Invalid reminder preferences.");
  }
  const db = getFirestore();
  const [user, assignment] = await Promise.all([
    db.collection("users").doc(request.auth.uid).get(),
    db.collection("assignments").doc(assignmentId).get(),
  ]);
  if (!["employer", "company"].includes(user.data()?.role) ||
      assignment.data()?.employerContextId !== request.auth.uid) {
    throw new HttpsError("permission-denied", "Assignment owner required.");
  }
  await assignment.ref.update({startReminderOffsetsMinutes: startOffsets,
    finishReminderOffsetsMinutes: finishOffsets,
    updatedAt: FieldValue.serverTimestamp()});
  return {updated: true};
});

exports.getAssignmentReminderPreferences = onCall(async (request) => {
  if (!request.auth) throw new HttpsError("unauthenticated", "Sign in required.");
  const assignmentId = request.data?.assignmentId;
  if (typeof assignmentId !== "string" ||
      !/^[A-Za-z0-9_-]{10,150}$/.test(assignmentId)) {
    throw new HttpsError("invalid-argument", "Invalid assignment.");
  }
  const db = getFirestore();
  const [user, assignment] = await Promise.all([
    db.collection("users").doc(request.auth.uid).get(),
    db.collection("assignments").doc(assignmentId).get(),
  ]);
  if (!["employer", "company"].includes(user.data()?.role) ||
      assignment.data()?.employerContextId !== request.auth.uid) {
    throw new HttpsError("permission-denied", "Assignment owner required.");
  }
  const data = assignment.data();
  return {
    startOffsets: data.startReminderOffsetsMinutes ?? [2880, 1440],
    finishOffsets: data.finishReminderOffsetsMinutes ?? [1440],
  };
});

exports.inviteWorkersToVacancy = onCall(async (request) => {
  if (!request.auth) throw new HttpsError("unauthenticated", "Sign in required.");
  return inviteWorkers(getFirestore(), request.auth.uid, request.data);
});

exports.getEmployerEntitlements = onCall(async (request) => {
  if (!request.auth) throw new HttpsError("unauthenticated", "Sign in required.");
  const uid = request.auth.uid;
  const db = getFirestore();
  const now = new Date();
  const month = now.toISOString().slice(0, 7).replace("-", "");
  const [user, usage] = await Promise.all([
    db.collection("users").doc(uid).get(),
    db.collection("employer_usage").doc(`${uid}_${month}`).get(),
  ]);
  if (!user.exists || !["employer", "company"].includes(user.data()?.role)) {
    throw new HttpsError("permission-denied", "Employer account required.");
  }
  return {
    ...resolveEmployerEntitlements(user.data(), now),
    plans: publicPlanList(),
    usage: {
      vacancyInvitations: Number(usage.data()?.vacancyInvitations || 0),
      talentOutreach: Number(usage.data()?.talentOutreach || 0),
      month,
    },
  };
});

exports.createTalentOutreach = onCall(async (request) => {
  if (!request.auth) throw new HttpsError("unauthenticated", "Sign in required.");
  const user = await getFirestore().collection("users")
    .doc(request.auth.uid).get();
  if (!user.exists ||
      !resolveEmployerEntitlements(user.data()).canUseTalentOutreach) {
    throw new HttpsError("permission-denied", "Talent Outreach add-on required.");
  }
  // No worker outreach consent model exists yet. Fail closed, without messages or charges.
  throw new HttpsError("failed-precondition", "Talent Outreach is not available yet.");
});

exports.respondToVacancyInvitation = onCall(async (request) => {
  if (!request.auth) throw new HttpsError("unauthenticated", "Sign in required.");
  return respondToInvitation(getFirestore(), request.auth.uid, request.data);
});

exports.closeVacancyInvitations = onDocumentWritten("jobs/{jobId}", async (event) => {
  await closeInvitations(getFirestore(), event.params.jobId,
    event.data?.after?.data());
});

exports.applyVacancyInvitation = onDocumentWritten(
  "applications/{applicationId}", async (event) => {
    await markApplicationInvitations(getFirestore(), event.data?.after?.data());
  });

exports.createAcceptedWorkAssignments = onDocumentWritten(
  "applications/{applicationId}", async (event) => {
    await createAcceptedAssignments(getFirestore(), event.params.applicationId,
      event.data?.before?.data(), event.data?.after?.data(),
      FieldValue);
  });

exports.syncAssignmentWorkerAvailability = onDocumentWritten(
  "assignments/{assignmentId}", async (event) => {
    const before = event.data?.before?.data();
    const after = event.data?.after?.data();
    for (const workerId of new Set([before?.workerId, after?.workerId]
      .filter(Boolean))) {
      await recomputeWorkerAvailability(getFirestore(), workerId);
    }
  });

exports.syncWorkerUnavailability = onDocumentWritten(
  "worker_unavailability/{periodId}", async (event) => {
    const before = event.data?.before?.data();
    const after = event.data?.after?.data();
    for (const workerId of new Set([before?.workerId, after?.workerId]
      .filter(Boolean))) {
      await recomputeWorkerAvailability(getFirestore(), workerId);
    }
  });

exports.refreshWorkerAvailability = onSchedule({
  schedule: "every day 00:15", timeZone: "Etc/UTC",
}, async () => {
  const db = getFirestore();
  const now = new Date();
  while (true) {
    const query = db.collection("worker_discovery")
      .where("nextAvailabilityRefreshAt", "<=", now)
      .orderBy("nextAvailabilityRefreshAt").limit(200);
    const page = await query.get();
    if (page.empty) break;
    let changed = 0;
    for (const doc of page.docs) {
      const result = await recomputeWorkerAvailability(db, doc.id, now);
      if (result?.changed) changed++;
    }
    if (page.size < 200 || changed === 0) break;
  }
});

exports.checkRegistrationIdentity = onCall(async (request) => {
  const kind = request.data && request.data.kind;
  const value = request.data && request.data.value;
  if (!["email", "phone"].includes(kind) || typeof value !== "string" ||
      value.length > 254 || value.trim().length < 3) {
    throw new HttpsError("invalid-argument", "Invalid identity lookup.");
  }
  const blocked = await identityInUse(getFirestore(), {
    kind, value, currentUid: request.auth?.uid || "",
  });
  return {blocked};
});

exports.syncSafeProfileProjections = onDocumentWritten("users/{userId}", async (event) => {
  const uid = event.params.userId;
  const db = getFirestore();
  const userRef = db.collection("users").doc(uid);
  const publicRef = db.collection("public_profiles").doc(uid);
  await db.runTransaction(async (transaction) => {
    const [user, previousPublic] = await Promise.all([
      transaction.get(userRef),
      transaction.get(publicRef),
    ]);
    const data = user.exists ? user.data() : null;
    const projections = [
      [publicRef, previousPublic, data && publicProfile(uid, data)],
    ];
    for (const [ref, previous, value] of projections) {
      if (value) {
        if (!previous.exists || !require("node:util").isDeepStrictEqual(previous.data(), value)) {
          transaction.set(ref, value);
        }
      } else if (previous.exists) {
        transaction.delete(ref);
      }
    }
  });
  await recomputeWorkerAvailability(db, uid);
});

async function syncProviderListing(id) {
  await providerWorkspace.reconcile(id);
  await Promise.all([syncProviderProjection(getFirestore(), id), serviceDirectory.sync(id)]);
  await require("./service_provider_media").seedPublishedPhotos(getFirestore(), getStorage().bucket(), id);
}

exports.syncPublicServiceProviderProfile = onDocumentWritten(
  serviceResources({document: `${serviceProviderAccounts}/{providerId}`}),
  (event) => syncProviderListing(event.params.providerId),
);

exports.syncServiceProviderIdentity = onDocumentWritten(serviceResources({document: "users/{userId}"}), (event) => {
  if (!isServiceProvider(event.data?.before.data()) &&
      !isServiceProvider(event.data?.after.data())) return;
  if (eligibleProvider(event.data?.before.data()) === eligibleProvider(event.data?.after.data()) &&
      isServiceProvider(event.data?.before.data()) === isServiceProvider(event.data?.after.data())) return;
  return syncProviderListing(event.params.userId);
});

exports.syncServiceDirectoryEntitlement = onDocumentWritten(
  serviceResources({document: "service_provider_entitlements/{providerId}",
    retry: isStagingProject(process.env.GCLOUD_PROJECT || process.env.GCP_PROJECT ||
      getApp().options.projectId || "")}),
  (event) => syncProviderListing(event.params.providerId),
);

exports.resolveTeamWorker = onCall(async (request) => {
  if (!request.auth) throw new HttpsError("unauthenticated", "Sign in required.");
  const teamId = cleanText(request.data && request.data.teamId).slice(0, 150);
  const query = cleanText(request.data && request.data.query).slice(0, 120);
  if (!teamId || query.length < 2) {
    throw new HttpsError("invalid-argument", "Enter a worker identifier.");
  }
  const db = getFirestore();
  const [team, user] = await Promise.all([
    db.collection("teams").doc(teamId).get(),
    db.collection("users").doc(request.auth.uid).get(),
  ]);
  const teamData = team.data() || {};
  if (!canUseEmploymentFeatures(user.data()) || !team.exists ||
      ![teamData.ownerId, teamData.createdBy, teamData.leaderId]
    .includes(request.auth.uid)) {
    throw new HttpsError("permission-denied", "Team owner access required.");
  }
  let normalizedPhone = query.replace(/[^0-9+]/g, "");
  if (normalizedPhone.startsWith("00")) normalizedPhone = `+${normalizedPhone.slice(2)}`;
  else if (normalizedPhone.startsWith("44")) normalizedPhone = `+${normalizedPhone}`;
  else if (normalizedPhone.startsWith("0") && normalizedPhone.length > 1) {
    normalizedPhone = `+44${normalizedPhone.slice(1)}`;
  }
  const fields = /^[+\d\s()-]{7,}$/.test(query)
    ? ["normalizedPhone", "phone", "nickname", "nickName", "username"]
    : ["nickname", "nickName", "username"];
  for (const field of fields) {
    const value = field === "normalizedPhone" ? normalizedPhone : query;
    const match = await db.collection("users").where(field, "==", value).limit(1).get();
    if (match.empty) continue;
    const user = match.docs[0];
    const data = user.data();
    if (data.role !== "worker") continue;
    const safe = publicProfile(user.id, data);
    if (safe && safe.active) return {id: user.id, data: safe};
  }
  return null;
});

async function requireWebAdmin(request) {
  if (!request.auth) throw new HttpsError("unauthenticated", "Sign in required.");
  const snapshot = await getFirestore().collection("users").doc(request.auth.uid).get();
  if (cleanText((snapshot.data() || {}).role).toLowerCase() !== "admin") {
    throw new HttpsError("permission-denied", "Administrator access required.");
  }
}

async function adminLocationCoordinates(location) {
  const value = cleanText(location).slice(0, 80);
  if (!value) return null;
  const postcode = /^[a-z]{1,2}\d[a-z\d]?\s*\d[a-z]{2}$/i.test(value);
  const url = postcode
    ? `https://api.postcodes.io/postcodes/${encodeURIComponent(value)}`
    : `https://api.postcodes.io/places?q=${encodeURIComponent(value)}&limit=10`;
  const response = await fetch(url, {signal: AbortSignal.timeout(10000)});
  if (!response.ok) throw new HttpsError("unavailable", "Location lookup failed.");
  const payload = await response.json();
  const matches = Array.isArray(payload.result) ? payload.result : [payload.result];
  const chosen = postcode ? matches[0] : matches.find((item) =>
    adminDirectoryNormalized(item && item.name_1) === adminDirectoryNormalized(value) &&
    ["City", "Town", "Capital City", "Other Settlement"].includes(item.local_type));
  const lat = Number(chosen && chosen.latitude);
  const lng = Number(chosen && chosen.longitude);
  if (!Number.isFinite(lat) || !Number.isFinite(lng) || (lat === 0 && lng === 0)) {
    throw new HttpsError("invalid-argument", "Enter a recognised UK town, city or postcode.");
  }
  return {lat, lng};
}

async function adminPostcodeCoordinates(documents) {
  const postcodes = [...new Set(documents.map((doc) =>
    cleanText((doc.data() || {}).postcode || (doc.data() || {}).postCode))
      .filter(Boolean))].slice(0, 100);
  const coordinates = new Map();
  if (!postcodes.length) return coordinates;
  const response = await fetch("https://api.postcodes.io/postcodes?filter=postcode,longitude,latitude", {
    method: "POST", headers: {"content-type": "application/json"},
    body: JSON.stringify({postcodes}), signal: AbortSignal.timeout(10000),
  });
  if (!response.ok) throw new HttpsError("unavailable", "Postcode lookup failed.");
  for (const item of (await response.json()).result || []) {
    const result = item.result || {};
    if (Number.isFinite(result.latitude) && Number.isFinite(result.longitude)) {
      coordinates.set(adminDirectoryNormalized(item.query),
        {lat: result.latitude, lng: result.longitude});
    }
  }
  return coordinates;
}

exports.listAdminDirectory = onCall({timeoutSeconds: 120, memory: "512MiB"}, async (request) => {
  await requireWebAdmin(request);
  const input = request.data || {};
  const role = cleanText(input.role).toLowerCase();
  if (!["worker", "employer"].includes(role)) {
    throw new HttpsError("invalid-argument", "Choose Workers or Employers.");
  }
  const location = cleanText(input.location).slice(0, 80);
  const radiusKm = Number(input.radiusKm);
  if (input.radiusKm != null && ![5, 10, 20, 30, 50, 100].includes(radiusKm)) {
    throw new HttpsError("invalid-argument", "Choose a supported radius.");
  }
  const origin = location && input.radiusKm != null
    ? await adminLocationCoordinates(location) : null;
  const filters = {
    role, location, origin, radiusKm,
    search: cleanText(input.search).slice(0, 100),
    status: ["active", "blocked"].includes(input.status) ? input.status : "all",
    plan: role === "employer" && ["starter", "growth", "pro"].includes(input.plan) ?
      input.plan : "all",
    professionTerms: role === "worker" && Array.isArray(input.professionTerms)
      ? input.professionTerms.slice(0, 80).map((term) => cleanText(term).slice(0, 80)) : [],
  };
  const db = getFirestore();
  let cursor = cleanText(input.cursor).slice(0, 150);
  let hasMore = false;
  const records = [];
  for (let page = 0; page < 5; page++) {
    let query = db.collection("users")
      .where("role", role === "employer" ? "in" : "==",
        role === "employer" ? ["employer", "company"] : role)
      .orderBy(FieldPath.documentId()).limit(30);
    if (cursor) query = query.startAfter(cursor);
    const snapshot = await query.get();
    if (snapshot.empty) { hasMore = false; break; }
    cursor = snapshot.docs[snapshot.docs.length - 1].id;
    const coordinates = origin ? await adminPostcodeCoordinates(snapshot.docs) : new Map();
    for (const doc of snapshot.docs) {
      const match = filterDirectoryRecord(doc.id, doc.data(), filters, coordinates);
      if (match) {
        records.push(match);
        if (records.length === 30) {
          cursor = doc.id;
          hasMore = snapshot.size === 30 ||
            doc.id !== snapshot.docs[snapshot.docs.length - 1].id;
          break;
        }
      }
    }
    if (records.length === 30) break;
    hasMore = snapshot.size === 30;
    if (!hasMore) break;
  }
  if (origin) records.sort((a, b) => a.distanceKm - b.distanceKm);
  return {records, nextCursor: hasMore ? cursor : null};
});

exports.listAdminSubscriptions = onCall(async (request) => {
  await requireWebAdmin(request);
  const cursor = cleanText(request.data?.cursor).slice(0, 150);
  if (cursor && !/^[A-Za-z0-9_-]+$/.test(cursor)) {
    throw new HttpsError("invalid-argument", "Invalid page cursor.");
  }
  const db = getFirestore();
  const now = new Date();
  const month = now.toISOString().slice(0, 7).replace("-", "");
  let query = db.collection("users").where("role", "in", ["employer", "company"])
    .orderBy(FieldPath.documentId()).limit(25);
  if (cursor) query = query.startAfter(cursor);
  const snapshot = await query.get();
  const usageRefs = snapshot.docs.map((doc) =>
    db.collection("employer_usage").doc(`${doc.id}_${month}`));
  const usage = usageRefs.length ? await db.getAll(...usageRefs) : [];
  return {
    records: snapshot.docs.map((doc, index) =>
      adminSubscriptionSummary(doc.id, doc.data(), usage[index].data(), now)),
    nextCursor: snapshot.docs.length === 25 ?
      snapshot.docs[snapshot.docs.length - 1].id : null,
  };
});

exports.createAdminBroadcast = onCall(async (request) => {
  await requireWebAdmin(request);
  const data = request.data || {};
  const audience = cleanText(data.audience);
  const subject = cleanText(data.subject).slice(0, 160);
  const message = cleanText(data.message).slice(0, 5000);
  const requestId = cleanText(data.requestId);
  if (!["all", "worker", "employer"].includes(audience) || !subject || !message ||
      !/^[a-zA-Z0-9_-]{12,80}$/.test(requestId)) {
    throw new HttpsError("invalid-argument", "Audience, subject and message are required.");
  }
  const ref = getFirestore().collection("admin_broadcasts").doc(requestId);
  try {
    await ref.create({audience, subject, message, senderId: request.auth.uid,
      status: "queued", deliveredCount: 0, lastUserId: "",
      createdAt: FieldValue.serverTimestamp()});
  } catch (error) {
    if (error.code !== 6) throw error;
    const previous = await ref.get();
    const original = previous.data() || {};
    if (original.senderId !== request.auth.uid || original.audience !== audience ||
        original.subject !== subject || original.message !== message) {
      throw new HttpsError("already-exists", "This message request already exists.");
    }
  }
  return {broadcastId: ref.id, status: "queued"};
});

async function createBroadcastDocument(ref, data) {
  try {
    await ref.create(data);
    return true;
  } catch (error) {
    if (error.code !== 6) throw error;
    return false;
  }
}

async function deliverAdminBroadcast(ref, data) {
  const db = getFirestore();
  const audience = data.audience;
  let query = db.collection("users").orderBy(FieldPath.documentId()).limit(100);
  if (audience !== "all") {
    query = db.collection("users")
      .where("role", audience === "employer" ? "in" : "==",
        audience === "employer" ? ["employer", "company"] : audience)
      .orderBy(FieldPath.documentId()).limit(100);
  }
  if (data.lastUserId) query = query.startAfter(data.lastUserId);
  const users = await query.get();
  for (const user of users.docs) {
    const profile = user.data();
    const role = cleanText(profile.role);
    if (!matchesBroadcastAudience(audience, profile)) continue;
    const id = broadcastTargetId(ref.id, user.id);
    const threadId = `broadcast_${id}`;
    const now = data.createdAt || Timestamp.now();
    const base = {subject: data.subject, message: data.message,
      audienceType: audience, broadcastId: ref.id, createdAt: now};
    const name = cleanText(profile.companyName || profile.name || profile.displayName ||
      [profile.firstName, profile.lastName].filter(Boolean).join(" ")) || user.id;
    const notification = db.collection("users").doc(user.id)
      .collection("notifications").doc(id);
    await createBroadcastDocument(db.collection("admin_messages").doc(id), {
      ...base, threadId, direction: "outgoing", senderId: "admin",
      senderName: "Admin", senderRole: "admin", receiverId: user.id,
      receiverName: name, receiverRole: role, recipientId: user.id,
      recipientRole: role, threadParticipants: ["admin", user.id],
      canReply: true, type: "admin_message", readByAdmin: true,
      readByReceiver: false, deletedByAdmin: false, deletedByReceiver: false,
      attachments: [], hasAttachments: false,
    });
    await createBroadcastDocument(db.collection("message_threads").doc(threadId), {
      subject: data.subject, participants: ["admin", user.id],
      lastMessage: data.message, lastMessageAt: now, lastSenderId: "admin",
      unreadForAdmin: 0, updatedAt: now,
    });
    await createBroadcastDocument(db.collection("users").doc(user.id)
      .collection("admin_inbox").doc(id), {
      ...base, userId: user.id, title: data.subject, type: "admin_message",
      targetType: "admin_message", targetId: threadId, audience: role,
      canReply: true, read: false, threadId, adminMessageId: id,
    });
    await createBroadcastDocument(notification, {
      ...base, notificationId: id, userId: user.id, type: "admin_message",
      category: "admin", targetType: "admin_message", targetId: threadId,
      threadId, adminMessageId: id, title: data.subject, read: false,
      badgeEligible: true, pushEligible: true,
      push: {title: data.subject, body: data.message, category: "admin",
        sound: true, badge: true, data: {notificationId: id, userId: user.id,
          type: "admin_message", category: "admin", targetType: "admin_message",
          targetId: threadId, threadId, adminMessageId: id}},
    });
  }
  const hasMore = users.size === 100;
  const deliveredCount = hasMore ? null : (await db.collection("admin_messages")
    .where("broadcastId", "==", ref.id).count().get()).data().count;
  await ref.update({lastUserId: users.empty ? data.lastUserId : users.docs.at(-1).id,
    ...(deliveredCount == null ? {} : {deliveredCount}),
    status: hasMore ? "queued" : "complete", leaseUntil: null,
    updatedAt: FieldValue.serverTimestamp()});
}

exports.processAdminBroadcasts = onSchedule({schedule: "every 1 minutes",
  timeoutSeconds: 300, memory: "512MiB"}, async () => {
  const db = getFirestore();
  const [queued, sending] = await Promise.all([
    db.collection("admin_broadcasts").where("status", "==", "queued").limit(5).get(),
    db.collection("admin_broadcasts").where("status", "==", "sending").limit(5).get(),
  ]);
  for (const snapshot of [...queued.docs, ...sending.docs]) {
    const claimed = await db.runTransaction(async (tx) => {
      const current = await tx.get(snapshot.ref);
      const data = current.data();
      if (data?.status !== "queued" &&
          !(data?.status === "sending" &&
            (data.leaseUntil?.toMillis() || 0) < Date.now())) return null;
      tx.update(snapshot.ref, {status: "sending",
        leaseUntil: Timestamp.fromMillis(Date.now() + 330000)});
      return data;
    });
    if (!claimed) continue;
    try {
      await deliverAdminBroadcast(snapshot.ref, claimed);
    } catch (error) {
      console.error("ADMIN_BROADCAST_DELIVERY_ERROR", {id: snapshot.id, message: error.message});
      await snapshot.ref.update({status: "queued", leaseUntil: null,
        lastError: String(error.message || error).slice(0, 200)});
    }
  }
});

const idealPostcodesApiKey = productionSecret("IDEAL_POSTCODES_API_KEY");
const goCardlessAccessToken = productionSecret("GOCARDLESS_ACCESS_TOKEN");
const goCardlessWebhookSecret = productionSecret("GOCARDLESS_WEBHOOK_SECRET");
// The CLI discovers exports before loading project-specific dotenv values.
// Declare the production-test exports for discovery, but require the explicit
// opt-in in the running functions as well as the Firestore tester gate.
const servicesProductionTest = functionsProject === "builder-jobs-app" &&
  (process.env.STROYKA_SERVICES_PRODUCTION_TEST === "true" ||
    process.env.FUNCTIONS_CONTROL_API === "true");
const serviceSandboxToken = servicesSandboxStaging ?
  defineSecret("STROYKA_SERVICES_GC_SANDBOX_TOKEN") : servicesProductionTest ?
    defineSecret("STROYKA_SERVICES_GC_TEST_TOKEN") : null;
const GOCARDLESS_SANDBOX_API_BASE = "https://api-sandbox.gocardless.com";
const GOCARDLESS_API_VERSION = "2015-07-06";

function servicesSandboxOrigin() {
  return servicesProductionTest ? testOrigin("https://www.stroyka.uk", functionsProject) :
    stageOrigin(process.env.STROYKA_SERVICES_SANDBOX_ORIGIN, functionsProject);
}
const servicesBilling = createServiceBilling({
  db: () => getFirestore(),
  active: isActiveUserDocument,
  error: (code, message) => new HttpsError(code, message),
  verify: verifyGoCardlessWebhookSignature,
  stamp: (time) => Timestamp.fromMillis(time),
  checkoutOrigin: servicesSandboxOrigin,
  productionTest: servicesProductionTest,
  returnUrl: () => servicesSandboxOrigin() ? servicesSandboxOrigin() + (servicesProductionTest ? "/?servicesBilling=1" : "/") : null,
  api: () => {
    if (!serviceSandboxToken || !servicesSandboxOrigin()) {
      throw new HttpsError("failed-precondition", "Services Sandbox is not configured.");
    }
    const token = serviceSandboxToken.value();
    if (!token) {
      throw new HttpsError("failed-precondition", "Services Sandbox is not configured.");
    }
    return {
      get: (path) => goCardlessGet(path, token, {privateErrors: true}),
      post: (path, body, key) => goCardlessPost(path, body, token, key, {privateErrors: true}),
    };
  },
});
exports.getServiceProviderBilling = serviceCall(servicesBilling.status);
exports.startServiceProviderTrial = serviceCall(servicesBilling.startTrial);
exports.cancelServiceProviderTrial = serviceCall(servicesBilling.cancelTrial);
exports.setServiceProviderBillingAdmin = serviceCall(servicesBilling.changeAdmin);
// Firebase validates declared parameters before applying deployment filters.
if (servicesSandboxStaging || servicesProductionTest) {
  const webhookSecret = defineSecret(servicesProductionTest ?
    "STROYKA_SERVICES_GC_TEST_WEBHOOK_SECRET" : "STROYKA_SERVICES_GC_SANDBOX_WEBHOOK_SECRET");
  const options = serviceResources({secrets: [serviceSandboxToken],
    timeoutSeconds: 110, memory: "256MiB", maxInstances: 3});
  exports.startServiceProviderSandboxBilling = onCall(options, servicesBilling.start);
  exports.refreshServiceProviderSandboxBilling = onCall(options, async (request) => {
    if (request.data?.diagnoseSandbox !== true) return servicesBilling.refresh(request);
    // The probe is a fixed read-only operation, accessible only to a staging
    // administrator. It is independent of the checkout activation flag.
    if (!request.auth?.uid || !servicesSandboxOrigin() ||
        request.rawRequest.get("origin") !== servicesSandboxOrigin()) {
      throw new HttpsError("permission-denied", "Staging administrator required.");
    }
    const identity = (await getFirestore().doc("users/" + request.auth.uid).get()).data();
    if (!isActiveUserDocument(identity) || identity.role !== "admin") {
      throw new HttpsError("permission-denied", "Staging administrator required.");
    }
    const token = serviceSandboxToken.value();
    const shape = credentialShape(token);
    let diagnostic = null;
    try {
      await goCardlessGet("/creditors?limit=1", token, {privateErrors: true,
        onDiagnostic: (value) => { diagnostic = value; }});
    } catch (_) {
      if (!diagnostic) diagnostic = {status: null, category: "transport_or_header_error"};
    }
    return {operation: "creditors_read", credential: shape, result: diagnostic};
  });
  exports.changeServiceProviderSandboxPlan = onCall(options, servicesBilling.change);
  exports.cancelServiceProviderSandboxBilling = onCall(options, servicesBilling.cancel);
  if (servicesProductionTest && process.env.K_SERVICE === "serviceprovidertestwebhook") {
    // Before activation, verify the bound credential once per cold instance.
    // No provider data or credential material leaves the runtime.
    onInit(async () => {
      try {
        const flags = await getFirestore().doc("feature_flags/stroyka_services").get();
        if (flags.get("sandboxBillingEnabled") === true) return;
        await goCardlessGet("/creditors?limit=1", serviceSandboxToken.value(), {
          privateErrors: true,
          onDiagnostic: (result) => console.info("SERVICES_TEST_ACTIVATION_PROBE", result),
        });
      } catch (_) {
        console.info("SERVICES_TEST_ACTIVATION_PROBE_INCOMPLETE");
      }
    });
  }
  exports[servicesProductionTest ? "serviceProviderTestWebhook" : "serviceProviderSandboxWebhook"] = onRequest({
    ...options, secrets: [serviceSandboxToken, webhookSecret],
  }, async (request, response) => {
    if (request.method !== "POST") return response.set("Allow", "POST").sendStatus(405);
    const origin = request.get("Origin");
    const originCategory = origin === GOCARDLESS_SANDBOX_API_BASE ? "sandbox" : !origin ? "absent" : "other";
    if (originCategory !== "sandbox") {
      console.info("SERVICES_SANDBOX_WEBHOOK", {status: 401, origin: originCategory});
      return response.sendStatus(401);
    }
    try {
      const status = await servicesBilling.webhook(request.rawBody, request.get("Webhook-Signature"),
        webhookSecret.value());
      console.info("SERVICES_SANDBOX_WEBHOOK", {status, origin: originCategory});
      return response.sendStatus(status);
    } catch (_) {
      return response.sendStatus(503);
    }
  });
}
const DEFAULT_FUNCTION_REGION = "us-central1";
const PAYMENT_GRACE_DAYS = 3;
const TRIAL_DAYS = 30;
const CONFIGURED_MANDATE_STATUSES = new Set([
  "pending_submission",
  "submitted",
  "active",
  "reinstated",
]);
const DEFAULT_NOTIFICATION_PREFERENCES = {
  enabled: true,
  jobAlerts: true,
  applicationUpdates: true,
  offers: true,
  messages: true,
  adminMessages: true,
  billing: true,
  supportReplies: true,
  policyUpdates: true,
  sound: true,
  badges: true,
};

const ACCOUNT_LINK_MAX_MEMBERS = 10;
const ACCOUNT_LINK_SESSION_MINUTES = 30;

function accountLinkTokenHash(token) {
  return crypto.createHash("sha256").update(String(token || "")).digest("hex");
}

function accountIdentity(uid, data) {
  const role = cleanText(data.role || data.userRole).toLowerCase() || "worker";
  const employer = role === "employer" || role === "company";
  const displayName = employer
    ? cleanText(
      data.companyName || data.businessName || data.displayName || data.name,
    )
    : cleanText(
      data.name || data.displayName ||
      [data.firstName, data.lastName].map(cleanText).filter(Boolean).join(" "),
    );
  const avatarUrl = employer
    ? cleanText(
      data.companyLogo || data.companyLogoUrl || data.companyAvatarUrl ||
      data.logo || data.avatarUrl || data.photo,
    )
    : cleanText(
      data.photo || data.avatarUrl || data.photoUrl || data.profilePhotoUrl,
    );
  return {
    uid,
    role,
    displayName: displayName || (employer ? "Company" :
      isServiceProvider(data) ? "STROYKA" : "Worker"),
    avatarUrl,
    username: cleanText(data.username || data.userName || data.handle),
  };
}

function assertLinkableUser(snapshot) {
  if (!snapshot.exists) {
    throw new HttpsError("not-found", "STROYKA account was not found.");
  }
  const data = snapshot.data() || {};
  if (data.accountDeleted === true || data.deleted === true) {
    throw new HttpsError("failed-precondition", "This account is unavailable.");
  }
  if (cleanText(data.role).toLowerCase() === "admin") {
    throw new HttpsError(
      "permission-denied",
      "Administrator accounts cannot be linked.",
    );
  }
  if (isServiceProvider(data) && !eligibleProvider(data)) {
    throw new HttpsError("failed-precondition", "This Services account is unavailable.");
  }
}

async function linkedAccountIdentity(db, snapshot) {
  const identity = accountIdentity(snapshot.id, snapshot.data() || {});
  if (!isServiceProvider(snapshot.data()) || !eligibleProvider(snapshot.data())) return identity;
  const profile = await db.collection(serviceProviderAccounts).doc(snapshot.id).get();
  if (profile.get("providerId") !== snapshot.id) return identity;
  let avatarBase64;
  try { avatarBase64 = await linkedProviderAvatar(db, getStorage().bucket(), snapshot.id); }
  catch (_) { /* The existing fallback remains available when a logo cannot be read. */ }
  return {...identity, displayName: cleanText(profile.get("displayName")) || identity.displayName,
    ...(avatarBase64 ? {avatarBase64} : {})};
}

async function linkAccountUids(transaction, sourceUid, targetUid, {allowPending = false} = {}) {
  const db = getFirestore();
  const sourceMemberRef = db.collection("account_link_members").doc(sourceUid);
  const targetMemberRef = db.collection("account_link_members").doc(targetUid);
  const [sourceMember, targetMember, sourceUser, targetUser] = await Promise.all([
    transaction.get(sourceMemberRef),
    transaction.get(targetMemberRef),
    transaction.get(db.collection("users").doc(sourceUid)),
    transaction.get(db.collection("users").doc(targetUid)),
  ]);
  if (!allowPending || sourceUser.exists) assertLinkableUser(sourceUser);
  if (!allowPending || targetUser.exists) assertLinkableUser(targetUser);
  const sourceGroupId = cleanText(sourceMember.data()?.groupId);
  const targetGroupId = cleanText(targetMember.data()?.groupId);
  const groupIds = [...new Set([sourceGroupId, targetGroupId].filter(Boolean))];
  const groupSnapshots = new Map();
  for (const groupId of groupIds) {
    const ref = db.collection("account_link_groups").doc(groupId);
    groupSnapshots.set(groupId, await transaction.get(ref));
  }

  const sourceGroup = sourceGroupId ? groupSnapshots.get(sourceGroupId) : null;
  const targetGroup = targetGroupId ? groupSnapshots.get(targetGroupId) : null;
  const storedSourceMembers = normalizedMemberIds(sourceGroup?.data()?.memberIds);
  const storedTargetMembers = normalizedMemberIds(targetGroup?.data()?.memberIds);
  const sourceGroupIsValid = sourceGroup?.exists &&
    storedSourceMembers.includes(sourceUid);
  const targetGroupIsValid = targetGroup?.exists &&
    storedTargetMembers.includes(targetUid);
  const sourceMembers = sourceGroupIsValid
    ? storedSourceMembers
    : [sourceUid];
  const targetMembers = targetGroupIsValid
    ? storedTargetMembers
    : [targetUid];
  const memberIds = [...new Set([
    ...sourceMembers.map(String),
    ...targetMembers.map(String),
    sourceUid,
    targetUid,
  ])];
  if (memberIds.length > ACCOUNT_LINK_MAX_MEMBERS) {
    throw new HttpsError(
      "resource-exhausted",
      `A maximum of ${ACCOUNT_LINK_MAX_MEMBERS} accounts can be linked.`,
    );
  }

  const groupId = (sourceGroupIsValid ? sourceGroupId : "") ||
    (targetGroupIsValid ? targetGroupId : "") ||
    db.collection("account_link_groups").doc().id;
  const groupRef = db.collection("account_link_groups").doc(groupId);
  transaction.set(groupRef, {
    memberIds,
    updatedAt: FieldValue.serverTimestamp(),
    ...(groupSnapshots.get(groupId)?.exists ? {} : {
      createdAt: FieldValue.serverTimestamp(),
    }),
  }, { merge: true });
  for (const memberUid of memberIds) {
    transaction.set(db.collection("account_link_members").doc(memberUid), {
      groupId,
      updatedAt: FieldValue.serverTimestamp(),
    }, { merge: true });
  }
  for (const oldGroupId of groupIds) {
    if (oldGroupId !== groupId) {
      transaction.delete(db.collection("account_link_groups").doc(oldGroupId));
    }
  }
  return groupId;
}

exports.listLinkedAccounts = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Authentication is required.");
  }
  const db = getFirestore();
  const uid = request.auth.uid;
  const member = await db.collection("account_link_members").doc(uid).get();
  let memberIds = [uid];
  if (member.exists) {
    const groupId = cleanText(member.data()?.groupId);
    const group = groupId
      ? await db.collection("account_link_groups").doc(groupId).get()
      : null;
    const storedMembers = group?.data()?.memberIds;
    if (Array.isArray(storedMembers) && storedMembers.includes(uid)) {
      memberIds = [...new Set(storedMembers.map(String))];
    }
  }
  const snapshots = await Promise.all(
    memberIds.map((memberUid) => db.collection("users").doc(memberUid).get()),
  );
  return {
    accounts: await Promise.all(snapshots
      .filter((snapshot) => snapshot.exists)
      .map((snapshot) => linkedAccountIdentity(db, snapshot))),
  };
});

exports.linkAuthenticatedAccount = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Authentication is required.");
  }
  const secondaryIdToken = cleanText(request.data?.secondaryIdToken);
  if (!secondaryIdToken) {
    throw new HttpsError("invalid-argument", "Account proof is required.");
  }
  let verified;
  try {
    verified = await getAuth().verifyIdToken(secondaryIdToken, true);
  } catch (_) {
    throw new HttpsError("permission-denied", "Account proof is invalid.");
  }
  const sourceUid = request.auth.uid;
  const targetUid = cleanText(verified.uid);
  if (!targetUid || sourceUid === targetUid) {
    throw new HttpsError("already-exists", "This is already the current account.");
  }
  const db = getFirestore();
  const [sourceUser, targetUser] = await Promise.all([
    db.collection("users").doc(sourceUid).get(),
    db.collection("users").doc(targetUid).get(),
  ]);
  assertLinkableUser(sourceUser);
  assertLinkableUser(targetUser);
  await db.runTransaction(
    (transaction) => linkAccountUids(transaction, sourceUid, targetUid),
  );
  return { linked: true, target: await linkedAccountIdentity(db, targetUser) };
});

exports.createLinkedAccountSwitchToken = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Authentication is required.");
  }
  const sourceUid = request.auth.uid;
  const targetUid = cleanText(request.data?.targetUid);
  if (!targetUid || targetUid === sourceUid) {
    throw new HttpsError("invalid-argument", "Choose another linked account.");
  }
  const db = getFirestore();
  const [sourceMember, targetMember, targetUser, sourceUser] = await Promise.all([
    db.collection("account_link_members").doc(sourceUid).get(),
    db.collection("account_link_members").doc(targetUid).get(),
    db.collection("users").doc(targetUid).get(),
    db.collection("users").doc(sourceUid).get(),
  ]);
  assertLinkableUser(sourceUser);
  assertLinkableUser(targetUser);
  const sourceGroupId = cleanText(sourceMember.data()?.groupId);
  const targetGroupId = cleanText(targetMember.data()?.groupId);
  const candidateGroupIds = [...new Set(
    [sourceGroupId, targetGroupId].filter(Boolean),
  )];
  const candidateGroups = await Promise.all(candidateGroupIds.map(async (groupId) => {
    const snapshot = await db.collection("account_link_groups").doc(groupId).get();
    return {
      groupId,
      exists: snapshot.exists,
      memberIds: snapshot.data()?.memberIds,
    };
  }));
  const authorizedGroupId = selectAuthorizedAccountLinkGroup(
    sourceUid,
    targetUid,
    candidateGroups,
  );
  console.info("MULTI_ACCOUNT_SWITCH_TOKEN_AUTH", {
    sourceUid,
    targetUid,
    sourceGroupExists: candidateGroups.some(
      (group) => group.groupId === sourceGroupId && group.exists,
    ),
    targetGroupExists: candidateGroups.some(
      (group) => group.groupId === targetGroupId && group.exists,
    ),
    candidateGroupCount: candidateGroups.filter((group) => group.exists).length,
    authorized: Boolean(authorizedGroupId && authorizedGroupId !== "ambiguous"),
  });
  if (authorizedGroupId === "ambiguous") {
    throw new HttpsError(
      "failed-precondition",
      "Linked account membership is inconsistent. Re-link the account.",
    );
  }
  if (!authorizedGroupId) {
    throw new HttpsError("permission-denied", "That account is not linked.");
  }
  if (sourceGroupId !== authorizedGroupId || targetGroupId !== authorizedGroupId) {
    const batch = db.batch();
    for (const uid of [sourceUid, targetUid]) {
      batch.set(db.collection("account_link_members").doc(uid), {
        groupId: authorizedGroupId,
        updatedAt: FieldValue.serverTimestamp(),
      }, { merge: true });
    }
    await batch.commit();
  }
  let token;
  try {
    token = await getAuth().createCustomToken(targetUid, {
      stroykaAccountSwitch: true,
      sourceUid,
    });
  } catch (error) {
    console.error("MULTI_ACCOUNT_SWITCH_TOKEN_CREATE_FAILED", {
      sourceUid,
      targetUid,
      code: cleanText(error?.code) || "unknown",
    });
    throw new HttpsError(
      "failed-precondition",
      "Account switching is temporarily unavailable. Please contact support.",
    );
  }
  return { token, targetUid };
});

exports.unlinkAccount = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Authentication is required.");
  }
  const requesterUid = request.auth.uid;
  const targetUid = cleanText(request.data?.targetUid);
  if (!targetUid) {
    throw new HttpsError("invalid-argument", "Account to unlink is required.");
  }
  const db = getFirestore();
  await db.runTransaction(async (transaction) => {
    const requesterRef = db.collection("account_link_members").doc(requesterUid);
    const targetRef = db.collection("account_link_members").doc(targetUid);
    const [requester, target] = await Promise.all([
      transaction.get(requesterRef),
      transaction.get(targetRef),
    ]);
    const groupId = cleanText(requester.data()?.groupId);
    if (!groupId || groupId !== cleanText(target.data()?.groupId)) {
      throw new HttpsError("permission-denied", "That account is not linked.");
    }
    const groupRef = db.collection("account_link_groups").doc(groupId);
    const group = await transaction.get(groupRef);
    const members = Array.isArray(group.data()?.memberIds)
      ? group.data().memberIds.map(String)
      : [];
    if (!members.includes(requesterUid) || !members.includes(targetUid)) {
      throw new HttpsError("permission-denied", "That account is not linked.");
    }
    const detachedUid = targetUid === requesterUid ? requesterUid : targetUid;
    const remaining = members.filter((memberUid) => memberUid !== detachedUid);
    transaction.delete(db.collection("account_link_members").doc(detachedUid));
    if (remaining.length < 2) {
      transaction.delete(groupRef);
      for (const memberUid of remaining) {
        transaction.delete(db.collection("account_link_members").doc(memberUid));
      }
    } else {
      transaction.update(groupRef, {
        memberIds: remaining,
        updatedAt: FieldValue.serverTimestamp(),
      });
    }
  });
  return { unlinked: true };
});

exports.createAccountLinkSession = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Authentication is required.");
  }
  const sourceUid = request.auth.uid;
  const sourceUser = await getFirestore().collection("users").doc(sourceUid).get();
  assertLinkableUser(sourceUser);
  const token = crypto.randomBytes(32).toString("base64url");
  const tokenHash = accountLinkTokenHash(token);
  const expiresAt = Timestamp.fromMillis(
    Date.now() + ACCOUNT_LINK_SESSION_MINUTES * 60 * 1000,
  );
  await getFirestore().collection("account_link_sessions").doc(tokenHash).set({
    sourceUid,
    expiresAt,
    consumed: false,
    createdAt: FieldValue.serverTimestamp(),
  });
  return { sessionToken: token, expiresAt: expiresAt.toMillis() };
});

exports.redeemAccountLinkSession = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Authentication is required.");
  }
  const sessionToken = cleanText(request.data?.sessionToken);
  if (!sessionToken) {
    throw new HttpsError("invalid-argument", "Link session is required.");
  }
  const tokenHash = accountLinkTokenHash(sessionToken);
  const db = getFirestore();
  const sessionRef = db.collection("account_link_sessions").doc(tokenHash);
  const targetUid = request.auth.uid;
  await db.runTransaction(async (transaction) => {
    const session = await transaction.get(sessionRef);
    if (!session.exists) {
      throw new HttpsError("not-found", "Link session was not found.");
    }
    const sessionData = session.data() || {};
    const sourceUid = cleanText(sessionData.sourceUid);
    const expiresAt = sessionData.expiresAt;
    if (sessionData.consumed === true) {
      throw new HttpsError("failed-precondition", "Link session was already used.");
    }
    if (!expiresAt || expiresAt.toMillis() <= Date.now()) {
      throw new HttpsError("deadline-exceeded", "Link session has expired.");
    }
    if (!sourceUid || sourceUid === targetUid) {
      throw new HttpsError("invalid-argument", "A different account is required.");
    }
    await linkAccountUids(transaction, sourceUid, targetUid, {allowPending: true});
    transaction.update(sessionRef, {
      consumed: true,
      consumedBy: targetUid,
      consumedAt: FieldValue.serverTimestamp(),
    });
  });
  return { linked: true };
});

function normalizeUkPostcode(value) {
  const clean = String(value || "")
    .replace(/[^A-Za-z0-9]/g, "")
    .toUpperCase();
  if (clean.length <= 3) return clean;
  return `${clean.slice(0, -3)} ${clean.slice(-3)}`;
}

function isValidUkPostcode(value) {
  return /^[A-Z]{1,2}[0-9][0-9A-Z]?\s?[0-9][A-Z]{2}$/i.test(
    normalizeUkPostcode(value),
  );
}

function cleanText(value) {
  return typeof value === "string" ? value.trim() : "";
}

function userRole(data) {
  return cleanText(data && (data.role || data.userRole)).toLowerCase();
}

function unavailableUser(data) {
  return !data || data.deleted === true || data.accountDeleted === true ||
    data.anonymised === true || data.active === false ||
    data.moderationHold === true || data.profileSuspended === true ||
    data.profileHold === true || data.accountOnHold === true ||
    ["suspended", "on_hold"].includes(cleanText(data.status).toLowerCase());
}

async function accountsShareLinkGroup(firestore, firstUid, secondUid) {
  const [first, second] = await Promise.all([
    firestore.collection("account_link_members").doc(firstUid).get(),
    firestore.collection("account_link_members").doc(secondUid).get(),
  ]);
  const firstGroup = cleanText(first.data()?.groupId);
  const secondGroup = cleanText(second.data()?.groupId);
  return Boolean(firstGroup && firstGroup === secondGroup);
}

function reviewCompanyName(data) {
  return cleanText(
    data.companyName || data.businessName || data.displayName || data.name,
  ) || "Company";
}

function reviewCompanyLogo(data) {
  return cleanText(
    data.companyLogo || data.companyLogoUrl || data.companyAvatarUrl ||
    data.logo || data.avatarUrl || data.photo,
  );
}

function reviewWorkerName(data) {
  return cleanText(
    data.name || data.displayName ||
    [data.firstName, data.lastName].map(cleanText).filter(Boolean).join(" "),
  ) || "Worker";
}

function publicReviewRequest(snapshot) {
  const data = snapshot.data() || {};
  return {
    id: snapshot.id,
    workerId: cleanText(data.workerId),
    employerId: cleanText(data.employerId),
    applicationId: cleanText(data.applicationId),
    jobId: cleanText(data.jobId),
    jobTitle: cleanText(data.jobTitle),
    workerName: cleanText(data.workerName),
    employerName: cleanText(data.employerName),
    employerLogoUrl: cleanText(data.employerLogoUrl),
    status: cleanText(data.status),
    rating: Number(data.rating) || 0,
    review: cleanText(data.review),
    createdAtMillis: data.createdAt?.toMillis?.() || 0,
    respondedAtMillis: data.respondedAt?.toMillis?.() || 0,
    decidedAtMillis: data.decidedAt?.toMillis?.() || 0,
  };
}

async function reviewNotification(transaction, recipientId, id, payload) {
  const ref = getFirestore()
    .collection("users")
    .doc(recipientId)
    .collection("notifications")
    .doc(id);
  transaction.set(ref, {
    notificationId: id,
    userId: recipientId,
    category: "reviews",
    read: false,
    badgeEligible: true,
    pushEligible: true,
    createdAt: FieldValue.serverTimestamp(),
    ...payload,
  });
}

async function eligibleReviewApplications(firestore, workerId) {
  const applications = new Map();
  const queries = [
    firestore.collection("applications").where("workerId", "==", workerId),
    firestore.collection("applications").where("applicantId", "==", workerId),
    firestore.collection("applications").where("userId", "==", workerId),
    firestore.collection("applications").where(
      "members",
      "array-contains",
      workerId,
    ),
  ];
  for (const field of ["membersStatus", "memberStatuses"]) {
    for (const status of [
      "pending",
      "accepted",
      "offer_accepted",
      "hired",
      "completed",
    ]) {
      queries.push(
        firestore.collection("applications").where(
          new FieldPath(field, workerId),
          "==",
          status,
        ),
      );
    }
  }
  for (const query of queries) {
    const snapshot = await query.get();
    for (const doc of snapshot.docs) applications.set(doc.id, doc);
  }
  return [...applications.values()].filter((doc) => {
    const data = doc.data() || {};
    return hasAcceptedWorkRelationship(data, workerId);
  });
}

async function resolveReviewEngagement(firestore, workerId, applicationId) {
  const application = await firestore
    .collection("applications")
    .doc(applicationId)
    .get();
  if (!application.exists) return null;
  const data = application.data() || {};
  if (!hasAcceptedWorkRelationship(data, workerId)) {
    return null;
  }
  const jobId = cleanText(data.jobId);
  const job = jobId
    ? await firestore.collection("jobs").doc(jobId).get()
    : null;
  const jobData = job?.data() || {};
  const employerId = cleanText(
    data.employerId || data.ownerId || jobData.employerId ||
    jobData.ownerId || jobData.createdBy,
  );
  if (!employerId) return null;
  return {
    application,
    applicationData: data,
    employerId,
    jobId,
    jobTitle: cleanText(
      data.jobTitle || data.title || jobData.title || jobData.trade,
    ) || "Work engagement",
  };
}

exports.listEligibleEmployerReviews = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Authentication is required.");
  }
  const firestore = getFirestore();
  const workerId = request.auth.uid;
  const worker = await firestore.collection("users").doc(workerId).get();
  const workerData = worker.data() || {};
  if (userRole(workerData) !== "worker" || unavailableUser(workerData)) {
    throw new HttpsError(
      "permission-denied",
      "Only an active Worker can request a review.",
    );
  }
  const applications = await eligibleReviewApplications(firestore, workerId);
  const engagements = [];
  for (const application of applications) {
    const resolved = await resolveReviewEngagement(
      firestore,
      workerId,
      application.id,
    );
    if (!resolved) continue;
    const employer = await firestore
      .collection("users")
      .doc(resolved.employerId)
      .get();
    const employerData = employer.data() || {};
    if (!employer.exists || unavailableUser(employerData) ||
        !["employer", "company"].includes(userRole(employerData)) ||
        await accountsShareLinkGroup(
          firestore,
          workerId,
          resolved.employerId,
        )) {
      continue;
    }
    const requestId = crypto.createHash("sha256")
      .update(`${workerId}:${application.id}:${resolved.employerId}`)
      .digest("hex");
    const existing = await firestore
      .collection("worker_review_requests")
      .doc(requestId)
      .get();
    engagements.push({
      applicationId: application.id,
      employerId: resolved.employerId,
      employerName: reviewCompanyName(employerData),
      employerLogoUrl: reviewCompanyLogo(employerData),
      jobId: resolved.jobId,
      jobTitle: resolved.jobTitle,
      requestStatus: existing.exists
        ? cleanText(existing.data()?.status)
        : "",
    });
  }
  return { engagements };
});

exports.listMyEmployerReviewRequests = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Authentication is required.");
  }
  const firestore = getFirestore();
  const uid = request.auth.uid;
  const user = await firestore.collection("users").doc(uid).get();
  const role = userRole(user.data() || {});
  const field = role === "worker" ? "workerId" : "employerId";
  if (role !== "worker" && role !== "employer" && role !== "company") {
    throw new HttpsError("permission-denied", "Reviews are not available.");
  }
  const snapshot = await firestore
    .collection("worker_review_requests")
    .where(field, "==", uid)
    .get();
  const reviews = snapshot.docs.map(publicReviewRequest);
  reviews.sort((a, b) => b.createdAtMillis - a.createdAtMillis);
  return { reviews };
});

exports.getEmployerReviewRequest = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Authentication is required.");
  }
  const requestId = cleanText(request.data?.requestId);
  if (!requestId) {
    throw new HttpsError("invalid-argument", "Review request is required.");
  }
  const db = getFirestore();
  const [snapshot, user] = await Promise.all([
    db.collection("worker_review_requests").doc(requestId).get(),
    db.collection("users").doc(request.auth.uid).get(),
  ]);
  if (!canUseEmploymentFeatures(user.data())) {
    throw new HttpsError("permission-denied", "Employment reviews are not available.");
  }
  if (!snapshot.exists) {
    throw new HttpsError("not-found", "Review request was not found.");
  }
  const data = snapshot.data() || {};
  if (![data.workerId, data.employerId].includes(request.auth.uid)) {
    throw new HttpsError("permission-denied", "Review request is private.");
  }
  return { review: publicReviewRequest(snapshot) };
});

exports.requestEmployerReview = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Authentication is required.");
  }
  const firestore = getFirestore();
  const workerId = request.auth.uid;
  const applicationId = cleanText(request.data?.applicationId);
  if (!applicationId) {
    throw new HttpsError("invalid-argument", "Work engagement is required.");
  }
  const [worker, engagement] = await Promise.all([
    firestore.collection("users").doc(workerId).get(),
    resolveReviewEngagement(firestore, workerId, applicationId),
  ]);
  const workerData = worker.data() || {};
  if (!worker.exists || userRole(workerData) !== "worker" ||
      unavailableUser(workerData)) {
    throw new HttpsError(
      "permission-denied",
      "Only an active Worker can request a review.",
    );
  }
  if (!engagement) {
    throw new HttpsError(
      "permission-denied",
      "A confirmed work relationship is required.",
    );
  }
  const employer = await firestore
    .collection("users")
    .doc(engagement.employerId)
    .get();
  const employerData = employer.data() || {};
  if (!employer.exists || unavailableUser(employerData) ||
      !["employer", "company"].includes(userRole(employerData))) {
    throw new HttpsError("failed-precondition", "Company is unavailable.");
  }
  if (await accountsShareLinkGroup(
    firestore,
    workerId,
    engagement.employerId,
  )) {
    throw new HttpsError(
      "permission-denied",
      "Linked accounts cannot review each other.",
    );
  }
  const requestId = crypto.createHash("sha256")
    .update(`${workerId}:${applicationId}:${engagement.employerId}`)
    .digest("hex");
  const reviewRef = firestore.collection("worker_review_requests").doc(requestId);
  await firestore.runTransaction(async (transaction) => {
    const [existing, workerLink, employerLink] = await Promise.all([
      transaction.get(reviewRef),
      transaction.get(
        firestore.collection("account_link_members").doc(workerId),
      ),
      transaction.get(
        firestore.collection("account_link_members").doc(engagement.employerId),
      ),
    ]);
    if (existing.exists) {
      throw new HttpsError(
        "already-exists",
        "A review request already exists for this work engagement.",
      );
    }
    const workerGroup = cleanText(workerLink.data()?.groupId);
    const employerGroup = cleanText(employerLink.data()?.groupId);
    if (workerGroup && workerGroup === employerGroup) {
      throw new HttpsError(
        "permission-denied",
        "Linked accounts cannot review each other.",
      );
    }
    transaction.create(reviewRef, {
      workerId,
      employerId: engagement.employerId,
      applicationId,
      jobId: engagement.jobId,
      jobTitle: engagement.jobTitle,
      workerName: reviewWorkerName(workerData),
      employerName: reviewCompanyName(employerData),
      employerLogoUrl: reviewCompanyLogo(employerData),
      status: "requested",
      createdAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    });
    await reviewNotification(
      transaction,
      engagement.employerId,
      `worker-review-request-${requestId}`,
      {
        type: "worker_review_requested",
        title: `${reviewWorkerName(workerData)} requested a review`,
        body: engagement.jobTitle,
        targetType: "worker_review",
        targetId: requestId,
        reviewRequestId: requestId,
        workerId,
        relatedJobId: engagement.jobId,
        relatedApplicationId: applicationId,
      },
    );
  });
  return { requestId };
});

exports.respondEmployerReview = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Authentication is required.");
  }
  const firestore = getFirestore();
  const employerId = request.auth.uid;
  const requestId = cleanText(request.data?.requestId);
  const reviewText = cleanText(request.data?.review);
  const rating = Number(request.data?.rating);
  if (!requestId || !reviewText || !Number.isInteger(rating) ||
      rating < 1 || rating > 5) {
    throw new HttpsError(
      "invalid-argument",
      "A 1–5 star rating and written review are required.",
    );
  }
  const reviewRef = firestore.collection("worker_review_requests").doc(requestId);
  await firestore.runTransaction(async (transaction) => {
    const preliminary = await transaction.get(reviewRef);
    if (!preliminary.exists) {
      throw new HttpsError("not-found", "Review request was not found.");
    }
    const preliminaryData = preliminary.data() || {};
    const [employer, workerLink, employerLink] = await Promise.all([
      transaction.get(firestore.collection("users").doc(employerId)),
      transaction.get(
        firestore.collection("account_link_members").doc(preliminaryData.workerId),
      ),
      transaction.get(
        firestore.collection("account_link_members").doc(employerId),
      ),
    ]);
    const data = preliminaryData;
    const employerData = employer.data() || {};
    if (data.employerId !== employerId ||
        !["employer", "company"].includes(userRole(employerData)) ||
        unavailableUser(employerData)) {
      throw new HttpsError(
        "permission-denied",
        "Only the requested company can respond.",
      );
    }
    if (data.status !== "requested") {
      throw new HttpsError(
        "failed-precondition",
        "This review request has already been answered.",
      );
    }
    const workerGroup = cleanText(workerLink.data()?.groupId);
    const employerGroup = cleanText(employerLink.data()?.groupId);
    if (workerGroup && workerGroup === employerGroup) {
      throw new HttpsError(
        "permission-denied",
        "Linked accounts cannot review each other.",
      );
    }
    transaction.update(reviewRef, {
      status: "responded",
      rating,
      review: reviewText,
      respondedAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    });
    await reviewNotification(
      transaction,
      data.workerId,
      `worker-review-response-${requestId}`,
      {
        type: "worker_review_responded",
        title: `${data.employerName || "Company"} responded to your review request`,
        body: "Review the response and choose whether to publish it.",
        targetType: "worker_review",
        targetId: requestId,
        reviewRequestId: requestId,
        employerId,
        relatedJobId: data.jobId || "",
        relatedApplicationId: data.applicationId || "",
      },
    );
  });
  return { status: "responded" };
});

exports.decideEmployerReview = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "Authentication is required.");
  }
  const firestore = getFirestore();
  const workerId = request.auth.uid;
  const requestId = cleanText(request.data?.requestId);
  const decision = cleanText(request.data?.decision).toLowerCase();
  if (!requestId || !["publish", "decline"].includes(decision)) {
    throw new HttpsError("invalid-argument", "Choose Publish or Decline.");
  }
  const reviewRef = firestore.collection("worker_review_requests").doc(requestId);
  await firestore.runTransaction(async (transaction) => {
    const review = await transaction.get(reviewRef);
    if (!review.exists) {
      throw new HttpsError("not-found", "Review request was not found.");
    }
    const data = review.data() || {};
    if (data.workerId !== workerId) {
      throw new HttpsError(
        "permission-denied",
        "Only the Worker can publish or decline this review.",
      );
    }
    if (data.status !== "responded") {
      throw new HttpsError(
        "failed-precondition",
        "This response has already been decided.",
      );
    }
    const [workerLink, employerLink, publishedReviews] = await Promise.all([
      transaction.get(
        firestore.collection("account_link_members").doc(workerId),
      ),
      transaction.get(
        firestore.collection("account_link_members").doc(data.employerId),
      ),
      decision === "publish"
        ? transaction.get(
          firestore.collection("users").doc(workerId).collection("reviews"),
        )
        : Promise.resolve(null),
    ]);
    const workerGroup = cleanText(workerLink.data()?.groupId);
    const employerGroup = cleanText(employerLink.data()?.groupId);
    if (workerGroup && workerGroup === employerGroup) {
      throw new HttpsError(
        "permission-denied",
        "Linked accounts cannot review each other.",
      );
    }
    const status = decision === "publish" ? "published" : "declined";
    transaction.update(reviewRef, {
      status,
      decidedAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    });
    if (decision === "publish") {
      transaction.create(
        firestore.collection("users")
          .doc(workerId)
          .collection("reviews")
          .doc(requestId),
        {
          requestId,
          employerId: data.employerId,
          employerName: data.employerName,
          employerLogoUrl: data.employerLogoUrl || "",
          workerId,
          applicationId: data.applicationId,
          jobId: data.jobId || "",
          jobTitle: data.jobTitle || "",
          rating: data.rating,
          review: data.review,
          status: "published",
          createdAt: FieldValue.serverTimestamp(),
        },
      );
      const existingRatings = publishedReviews.docs
        .map((doc) => Number(doc.data().rating) || 0)
        .filter((value) => value >= 1 && value <= 5);
      const nextRatings = [...existingRatings, Number(data.rating)];
      const ratingTotal = nextRatings.reduce((sum, value) => sum + value, 0);
      transaction.set(
        firestore.collection("users").doc(workerId),
        {
          rating: ratingTotal / nextRatings.length,
          reviewsCount: nextRatings.length,
        },
        { merge: true },
      );
    }
    await reviewNotification(
      transaction,
      data.employerId,
      `worker-review-decision-${requestId}`,
      {
        type: `worker_review_${status}`,
        title: decision === "publish"
          ? `${data.workerName || "Worker"} published your review`
          : `${data.workerName || "Worker"} declined your review`,
        body: data.jobTitle || "Review request updated",
        targetType: "worker_review",
        targetId: requestId,
        reviewRequestId: requestId,
        workerId,
      },
    );
  });
  return { status: decision === "publish" ? "published" : "declined" };
});

function storagePathFromImageUrl(rawUrl) {
  const value = cleanText(rawUrl);
  if (!value) return "";

  if (value.startsWith("gs://")) {
    const withoutScheme = value.slice("gs://".length);
    const firstSlash = withoutScheme.indexOf("/");
    return firstSlash >= 0 ? withoutScheme.slice(firstSlash + 1) : "";
  }

  let parsed;
  try {
    parsed = new URL(value);
  } catch (_) {
    return "";
  }

  if (parsed.hostname.includes("firebasestorage.googleapis.com")) {
    const marker = "/o/";
    const markerIndex = parsed.pathname.indexOf(marker);
    if (markerIndex < 0) return "";
    return decodeURIComponent(parsed.pathname.slice(markerIndex + marker.length));
  }

  if (parsed.hostname.includes("storage.googleapis.com")) {
    const parts = parsed.pathname.split("/").filter(Boolean);
    if (parts.length < 2) return "";
    return decodeURIComponent(parts.slice(1).join("/"));
  }

  return "";
}

function extensionForStoragePath(path) {
  const fileName = String(path || "").split("/").pop() || "";
  const dot = fileName.lastIndexOf(".");
  if (dot < 0 || dot === fileName.length - 1) return "";
  return fileName.slice(dot + 1).toLowerCase();
}

function isHeicLike(path, contentType) {
  const extension = extensionForStoragePath(path);
  const type = cleanText(contentType).toLowerCase().split(";")[0].trim();
  return extension === "heic" ||
    extension === "heif" ||
    type === "image/heic" ||
    type === "image/heif";
}

function isWebConvertibleImagePath(path) {
  const prefixes = [
    "profile_photos/",
    "profile_headers/",
    "company_photos/",
    "job_photos/",
    "portfolio/",
    "team_avatars/",
    "team_portfolio/",
    "chat_media/",
    "chat_audio/",
    "chat_video/",
    "chat_voice/",
    "chat_attachments/",
  ];
  return prefixes.some((prefix) => path.startsWith(prefix));
}

function firebaseDownloadUrl(bucketName, path, token) {
  return `https://firebasestorage.googleapis.com/v0/b/${bucketName}/o/` +
    `${encodeURIComponent(path)}?alt=media&token=${encodeURIComponent(token)}`;
}

function planForId(planId) {
  const id = cleanText(planId).toLowerCase();
  return STROYKA_COMMERCIAL_PLANS[id] || null;
}

function publicPlanList() {
  return Object.values(STROYKA_COMMERCIAL_PLANS).map((plan) => ({ ...plan }));
}

function safeNumber(value) {
  return typeof value === "number" && Number.isFinite(value) ? value : null;
}

function mapIdealAddress(address) {
  return {
    line1: cleanText(address.line_1),
    line2: cleanText(address.line_2),
    line3: cleanText(address.line_3),
    town: cleanText(address.post_town),
    county: cleanText(address.county),
    postcode: normalizeUkPostcode(address.postcode),
    country: cleanText(address.country) || "United Kingdom",
    latitude: safeNumber(address.latitude),
    longitude: safeNumber(address.longitude),
    uprn: cleanText(address.uprn),
  };
}

exports.lookupIdealPostcodeAddresses = onCall(
  {
    secrets: [idealPostcodesApiKey],
    timeoutSeconds: 12,
    memory: "256MiB",
  },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError(
        "unauthenticated",
        "Please sign in to search for an address.",
      );
    }

    const postcode = normalizeUkPostcode(request.data && request.data.postcode);
    if (!postcode || !isValidUkPostcode(postcode)) {
      throw new HttpsError(
        "invalid-argument",
        "Enter a valid UK postcode.",
      );
    }

    const apiKey = idealPostcodesApiKey.value();
    if (!apiKey) {
      throw new HttpsError(
        "failed-precondition",
        "Address lookup is not configured.",
      );
    }

    const controller = new AbortController();
    const timeout = setTimeout(() => controller.abort(), 8000);

    try {
      const url = new URL(
        `https://api.ideal-postcodes.co.uk/v1/postcodes/${encodeURIComponent(postcode)}`,
      );
      url.searchParams.set("api_key", apiKey);

      const response = await fetch(url, {
        method: "GET",
        signal: controller.signal,
        headers: {
          Accept: "application/json",
        },
      });

      if (response.status === 404) {
        throw new HttpsError("not-found", "No addresses found.");
      }

      if (response.status === 402 || response.status === 429) {
        throw new HttpsError(
          "resource-exhausted",
          "Address lookup is temporarily unavailable.",
        );
      }

      if (!response.ok) {
        throw new HttpsError(
          "unavailable",
          "Address lookup is temporarily unavailable.",
        );
      }

      const body = await response.json();
      const result = Array.isArray(body.result) ? body.result : [];
      const addresses = result.map(mapIdealAddress).filter((address) => {
        return address.line1 || address.town || address.postcode;
      });

      if (addresses.length === 0) {
        throw new HttpsError("not-found", "No addresses found.");
      }

      return {
        postcode,
        addresses,
      };
    } catch (error) {
      if (error instanceof HttpsError) throw error;
      if (error && error.name === "AbortError") {
        throw new HttpsError(
          "deadline-exceeded",
          "Address lookup timed out.",
        );
      }
      throw new HttpsError(
        "unavailable",
        "Address lookup is temporarily unavailable.",
      );
    } finally {
      clearTimeout(timeout);
    }
  },
);

exports.getWebCompatibleImage = onCall(
  {
    timeoutSeconds: 30,
    memory: "512MiB",
  },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError(
        "unauthenticated",
        "Please sign in to load this image.",
      );
    }

    const sourceUrl = cleanText(request.data && request.data.url);
    const sourcePath = storagePathFromImageUrl(sourceUrl);
    if (!sourcePath) {
      throw new HttpsError("invalid-argument", "Invalid image URL.");
    }
    if (!isWebConvertibleImagePath(sourcePath)) {
      throw new HttpsError(
        "permission-denied",
        "This image cannot be converted for web display.",
      );
    }
    const user = await getFirestore().collection("users").doc(request.auth.uid).get();
    if (!canUseEmploymentFeatures(user.data())) {
      throw new HttpsError("permission-denied", "Employment media is not available.");
    }

    const chatId = chatIdForMedia(sourcePath);
    if (chatId !== null) {
      const chat = chatId ? (await getFirestore().doc("chats/" + chatId).get()).data() : null;
      if (!includesChatParticipant(chat, request.auth.uid)) {
        throw new HttpsError("permission-denied", "Chat media is not available.");
      }
    }

    const bucket = getStorage().bucket();
    const sourceFile = bucket.file(sourcePath);
    const [exists] = await sourceFile.exists();
    if (!exists) {
      throw new HttpsError("not-found", "Image was not found.");
    }

    const [sourceMetadata] = await sourceFile.getMetadata();
    if (!isHeicLike(sourcePath, sourceMetadata.contentType)) {
      return {
        url: sourceUrl,
        sourcePath,
        converted: false,
      };
    }

    const hash = crypto.createHash("sha256")
      .update(`${sourcePath}:${sourceMetadata.generation || ""}`)
      .digest("hex");
    const derivativePath = `web_image_derivatives/${hash}.jpg`;
    const derivativeFile = bucket.file(derivativePath);
    const [derivativeExists] = await derivativeFile.exists();

    if (derivativeExists) {
      const [metadata] = await derivativeFile.getMetadata();
      const tokens = cleanText(
        metadata.metadata && metadata.metadata.firebaseStorageDownloadTokens,
      );
      const token = tokens.split(",").map((item) => item.trim()).find(Boolean);
      if (token) {
        return {
          url: firebaseDownloadUrl(bucket.name, derivativePath, token),
          sourcePath,
          derivativePath,
          converted: true,
          cached: true,
        };
      }
    }

    if (Number(sourceMetadata.size) > 25 * 1024 * 1024) {
      throw new HttpsError("resource-exhausted", "Image is too large to convert.");
    }
    let jpegBuffer;
    try {
      const [sourceBuffer] = await sourceFile.download();
      jpegBuffer = await convertHeicToJpeg(sourceBuffer);
    } catch (error) {
      console.error("WEB IMAGE DERIVATIVE CONVERSION FAILED", {
        sourceHash: hash,
        error: error instanceof Error ? error.message : String(error),
      });
      throw new HttpsError(
        "failed-precondition",
        "This image could not be converted for web display.",
      );
    }
    const token = crypto.randomUUID();

    try {
      await derivativeFile.save(jpegBuffer, {
        resumable: false,
        preconditionOpts: {ifGenerationMatch: 0},
        metadata: {
          contentType: "image/jpeg",
          cacheControl: chatId === null ?
            "public, max-age=31536000, immutable" : "private, no-store",
          metadata: {
            firebaseStorageDownloadTokens: token,
            sourcePath,
            generatedFor: "flutter-web",
          },
        },
      });
    } catch (error) {
      if (Number(error.code) !== 412) throw error;
      const [metadata] = await derivativeFile.getMetadata();
      const existingToken = cleanText(
        metadata.metadata && metadata.metadata.firebaseStorageDownloadTokens,
      ).split(",").map((item) => item.trim()).find(Boolean);
      if (!existingToken) throw error;
      return {
        url: firebaseDownloadUrl(bucket.name, derivativePath, existingToken),
        sourcePath,
        derivativePath,
        converted: true,
        cached: true,
      };
    }

    return {
      url: firebaseDownloadUrl(bucket.name, derivativePath, token),
      sourcePath,
      derivativePath,
      converted: true,
      cached: false,
    };
  },
);

function functionBaseUrl(functionName) {
  const projectId =
    process.env.GCLOUD_PROJECT ||
    process.env.GCP_PROJECT ||
    "builder-jobs-app";
  const region = process.env.FUNCTION_REGION || DEFAULT_FUNCTION_REGION;
  return `https://${region}-${projectId}.cloudfunctions.net/${functionName}`;
}

function htmlResponse(title, message) {
  const safeTitle = String(title || "STROYKA").replace(/[<>&"]/g, "");
  const safeMessage = String(message || "").replace(/[<>&"]/g, "");
  return `<!doctype html>
<html lang="en">
  <head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>${safeTitle}</title>
    <style>
      body {
        margin: 0;
        min-height: 100vh;
        display: grid;
        place-items: center;
        font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", sans-serif;
        background: #111827;
        color: #f9fafb;
      }
      main {
        max-width: 520px;
        padding: 32px;
        text-align: center;
      }
      h1 {
        margin: 0 0 12px;
        font-size: 28px;
      }
      p {
        margin: 0;
        color: #d1d5db;
        line-height: 1.5;
      }
    </style>
  </head>
  <body>
    <main>
      <h1>${safeTitle}</h1>
      <p>${safeMessage}</p>
    </main>
  </body>
</html>`;
}

function gocardlessHeaders(accessToken, idempotencyKey) {
  const headers = {
    Authorization: `Bearer ${accessToken}`,
    "Content-Type": "application/json",
    Accept: "application/json",
    "GoCardless-Version": GOCARDLESS_API_VERSION,
  };
  if (idempotencyKey) headers["Idempotency-Key"] = idempotencyKey;
  return headers;
}

async function goCardlessPost(path, payload, accessToken, idempotencyKey, options = {}) {
  const response = await fetch(`${GOCARDLESS_SANDBOX_API_BASE}${path}`, {
    method: "POST",
    headers: gocardlessHeaders(accessToken, idempotencyKey),
    body: JSON.stringify(payload),
    ...(options.privateErrors ? {signal: AbortSignal.timeout(9000), redirect: "error"} : {}),
  });

  const text = await response.text();
  let body = {};
  if (text) {
    try {
      body = JSON.parse(text);
    } catch (error) {
      body = { raw: text };
    }
  }

  if (!response.ok) {
    if (options.privateErrors) {
      const conflict = body.error?.errors?.find((item) => item.reason === "idempotent_creation_conflict")
        ?.links?.conflicting_resource_id;
      if (response.status === 409 && typeof conflict === "string" && /^[A-Z0-9]{3,45}$/.test(conflict)) {
        const collection = ["/billing_requests", "/billing_request_flows", "/subscriptions"]
          .find((item) => item === path);
        if (collection) return goCardlessGet(collection + "/" + conflict, accessToken, options);
      }
      console.warn("SERVICES_SANDBOX_API_ERROR", {method: "POST", ...servicesApiError(response.status, body)});
      throw new HttpsError("unavailable", "Services Sandbox operation was not confirmed.");
    }
    console.error(
      "GOCARDLESS SANDBOX API ERROR",
      JSON.stringify({
        path,
        status: response.status,
        errorCode: body.error && body.error.code,
        errorType: body.error && body.error.type,
      }),
    );
    throw new HttpsError(
      "unavailable",
      "Direct Debit setup is temporarily unavailable.",
    );
  }

  return body;
}

async function goCardlessPut(path, payload, accessToken) {
  const response = await fetch(`${GOCARDLESS_SANDBOX_API_BASE}${path}`, {
    method: "PUT",
    headers: gocardlessHeaders(accessToken),
    body: JSON.stringify(payload),
  });
  const body = await response.json();
  if (!response.ok) {
    const reason = body.error && body.error.errors && body.error.errors[0] &&
      body.error.errors[0].reason;
    console.error("GOCARDLESS SUBSCRIPTION UPDATE ERROR", JSON.stringify({
      status: response.status,
      reason,
    }));
    throw new HttpsError("failed-precondition",
      reason === "mandate_payments_require_approval"
        ? "GoCardless requires customer approval to change this Direct Debit amount. Please contact support."
        : "Could not update the existing Direct Debit subscription.");
  }
  return body;
}

async function goCardlessGet(path, accessToken, options = {}) {
  const response = await fetch(`${GOCARDLESS_SANDBOX_API_BASE}${path}`, {
    method: "GET",
    headers: gocardlessHeaders(accessToken),
    ...(options.privateErrors ? {signal: AbortSignal.timeout(9000), redirect: "error"} : {}),
  });

  const text = await response.text();
  let body = {};
  if (text) {
    try {
      body = JSON.parse(text);
    } catch (error) {
      body = { raw: text };
    }
  }

  if (!response.ok) {
    if (options.privateErrors) {
      const diagnostic = servicesApiError(response.status, body);
      console.warn("SERVICES_SANDBOX_API_ERROR", {method: "GET", ...diagnostic});
      options.onDiagnostic?.(diagnostic);
      throw new HttpsError("unavailable", "Could not refresh Services Sandbox billing.");
    }
    console.error(
      "GOCARDLESS SANDBOX API ERROR",
      JSON.stringify({
        path,
        status: response.status,
        errorCode: body.error && body.error.code,
        errorType: body.error && body.error.type,
      }),
    );
    throw new HttpsError(
      "unavailable",
      "Could not refresh Direct Debit status.",
    );
  }

  if (options.privateErrors) options.onDiagnostic?.({status: response.status, code: null, type: null, reasons: []});
  return body;
}

const adminAnalyticsCache = new Map();

exports.getAdminAnalytics = onCall({
  secrets: [goCardlessAccessToken],
  timeoutSeconds: 300,
  memory: "512MiB",
}, async (request) => {
  if (!request.auth) throw new HttpsError("unauthenticated", "Sign in required.");
  const adminSnap = await getFirestore().collection("users").doc(request.auth.uid).get();
  if (cleanText((adminSnap.data() || {}).role).toLowerCase() !== "admin") {
    throw new HttpsError("permission-denied", "Administrator access required.");
  }
  const tab = cleanText(request.data && request.data.tab);
  const period = cleanText(request.data && request.data.period);
  if (!["revenue", "vacancies", "hires", "users"].includes(tab) ||
      !["month", "year"].includes(period)) {
    throw new HttpsError("invalid-argument", "Choose an analytics tab and period.");
  }
  const now = new Date();
  const key = `${tab}:${period}:${now.toISOString().slice(0, 13)}`;
  const cached = adminAnalyticsCache.get(key);
  if (cached && Date.now() - cached.time < 300000) return cached.data;

  const londonToday = new Intl.DateTimeFormat("en-CA", {
    timeZone: "Europe/London", year: "numeric", month: "2-digit", day: "2-digit",
  }).format(now);
  const year = Number(londonToday.slice(0, 4));
  const month = Number(londonToday.slice(5, 7)) - 1;
  const start = new Date(Date.UTC(year, period === "year" ? 0 : month, 1));
  const end = new Date(Date.UTC(year, period === "year" ? 12 : month + 1, 1));
  start.setUTCDate(start.getUTCDate() - 1);
  end.setUTCDate(end.getUTCDate() + 1);
  const db = getFirestore();
  let complete = true;
  let payments = [];
  let retentionComplete = true;
  let users = [];
  let jobs = [];
  let applications = [];
  let closures = [];

  if (tab === "revenue") {
    const accessToken = goCardlessAccessToken.value();
    if (!accessToken) {
      throw new HttpsError("failed-precondition", "GoCardless is not configured.");
    }
    let after = "";
    for (let page = 0; page < 50; page++) {
      const suffix = after ? `&after=${encodeURIComponent(after)}` : "";
      const response = await goCardlessGet(`/payments?limit=100${suffix}`, accessToken);
      payments.push(...(response.payments || []));
      after = cleanText(response.meta && response.meta.cursors &&
        response.meta.cursors.after);
      if (!after) break;
      if (page === 49) complete = false;
    }
    if (complete) {
      const customersByMandate = new Map();
      after = "";
      try {
        for (let page = 0; page < 50; page++) {
          const suffix = after ? `&after=${encodeURIComponent(after)}` : "";
          const response = await goCardlessGet(`/mandates?limit=100${suffix}`, accessToken);
          for (const mandate of response.mandates || []) {
            const customer = mandate.links && mandate.links.customer;
            if (customer) customersByMandate.set(mandate.id, customer);
          }
          after = cleanText(response.meta && response.meta.cursors &&
            response.meta.cursors.after);
          if (!after) break;
          if (page === 49) retentionComplete = false;
        }
      } catch (error) {
        console.warn("ADMIN ANALYTICS mandate history unavailable", error.code || "unavailable");
        retentionComplete = false;
      }
      payments = payments.map((payment) => ({
        ...payment,
        analyticsCustomerId: customersByMandate.get(payment.links && payment.links.mandate),
      }));
      if (payments.some((payment) => SUCCESSFUL_PAYMENT_STATUSES.has(payment.status) &&
          payment.currency === "GBP" && !payment.analyticsCustomerId)) {
        retentionComplete = false;
      }
    }
  } else if (tab === "users") {
    const snapshot = await db.collection("users").limit(5001).get();
    complete = snapshot.size <= 5000;
    users = snapshot.docs.map((doc) => doc.data());
  } else if (tab === "vacancies") {
    const [snapshot, closeSnapshot] = await Promise.all([
      db.collection("jobs").limit(5001).get(),
      db.collection("admin_job_lifecycle_events")
        .where("closedAt", ">=", Timestamp.fromDate(start))
        .where("closedAt", "<", Timestamp.fromDate(end))
        .limit(5001).get(),
    ]);
    complete = snapshot.size <= 5000 && closeSnapshot.size <= 5000;
    jobs = snapshot.docs.map((doc) => doc.data());
    closures = closeSnapshot.docs.map((doc) => doc.data());
  } else {
    const snapshot = await db.collection("applications")
      .where("slotDecrementAppliedAt", ">=", Timestamp.fromDate(start))
      .where("slotDecrementAppliedAt", "<", Timestamp.fromDate(end))
      .limit(5001).get();
    complete = snapshot.size <= 5000;
    applications = snapshot.docs.map((doc) => doc.data());
  }
  const data = adminAnalyticsReport({tab, period, now, payments, users,
    jobs, applications, closures, complete, retentionComplete});
  adminAnalyticsCache.set(key, {time: Date.now(), data});
  return data;
});

exports.trackAdminVacancyClosure = onDocumentUpdated("jobs/{jobId}", async (event) => {
  const before = event.data && event.data.before.data() || {};
  const after = event.data && event.data.after.data() || {};
  const live = new Set(["active", "published", "open"]);
  const closed = new Set(["closed", "inactive", "deactivated"]);
  if (before.moderationStatus !== "approved" ||
      !live.has(cleanText(before.status).toLowerCase()) ||
      !closed.has(cleanText(after.status).toLowerCase())) return;
  try {
    await getFirestore().collection("admin_job_lifecycle_events").doc(event.id).create({
      jobId: event.params.jobId,
      previousStatus: before.status,
      status: after.status,
      closedAt: FieldValue.serverTimestamp(),
    });
  } catch (error) {
    if (error.code !== 6 && error.code !== "already-exists") throw error;
  }
});

function isSlotOccupyingJob(job) {
  return isOpenForHiring(job);
}

async function countOccupiedVacancySlots(employerId) {
  const snapshot = await getFirestore()
    .collection("jobs")
    .where("ownerId", "==", employerId)
    .where("moderationStatus", "==", "approved")
    .get();
  return snapshot.docs.filter((doc) => isSlotOccupyingJob(doc.data() || {}))
    .length;
}

function activeTrialEntitlement(billing) {
  const trialActive = billing.trialActive === true ||
    cleanText(billing.trialStatus).toLowerCase() === "active" ||
    cleanText(billing.subscriptionStatus).toLowerCase() === "trial";
  const trialEndsAt = billing.trialEndsAt || billing.trialEndDate;
  return trialActive &&
    trialEndsAt &&
    typeof trialEndsAt.toDate === "function" &&
    trialEndsAt.toDate().getTime() > Date.now();
}

function activePaidEntitlement(billing) {
  return cleanText(billing.billingStatus).toLowerCase() === "active" ||
    cleanText(billing.subscriptionStatus).toLowerCase() === "active";
}

function billingBlocksNewVacancy(billing) {
  return [
    "past_due",
    "payment_method_required",
    "suspended",
    "cancelled",
    "failed",
  ].includes(
    cleanText(billing.billingStatus || billing.subscriptionStatus)
      .toLowerCase(),
  );
}

function billingPlan(billing) {
  return planForBilling(billing);
}

function timestampToDate(value) {
  if (!value) return null;
  if (typeof value.toDate === "function") return value.toDate();
  if (value instanceof Date) return value;
  const date = new Date(value);
  return Number.isNaN(date.getTime()) ? null : date;
}

function dateOnly(value) {
  return value.toISOString().slice(0, 10);
}

function trialWindowForBilling(billing) {
  const existingStart = timestampToDate(
    billing.trialStartedAt || billing.trialStartDate,
  );
  const existingEnd = timestampToDate(
    billing.trialEndsAt || billing.trialEndDate,
  );
  const startedAt = existingStart || new Date();
  const endsAt = existingEnd || new Date(
    startedAt.getTime() + TRIAL_DAYS * 24 * 60 * 60 * 1000,
  );
  return {
    startedAt,
    endsAt,
    startedTimestamp: Timestamp.fromDate(startedAt),
    endsTimestamp: Timestamp.fromDate(endsAt),
    isActive: endsAt.getTime() > Date.now(),
    alreadyStarted: !!existingStart,
  };
}

function directDebitConfigured(billing) {
  const mandateStatus = cleanText(billing.mandateStatus).toLowerCase();
  const explicit = billing.directDebitConfigured === true ||
    cleanText(billing.directDebitStatus).toLowerCase() === "active";
  return (explicit ||
      !!cleanText(billing.goCardlessMandateId || billing.directDebitMandateId)) &&
    CONFIGURED_MANDATE_STATUSES.has(mandateStatus) &&
    billing.directDebitEnabled === true;
}

function addMonths(date, months) {
  const next = new Date(date);
  next.setMonth(next.getMonth() + months);
  return next;
}

function billingPeriodEnd(billing) {
  return timestampToDate(
    billing.currentPeriodEnd ||
      billing.nextChargeDate ||
      billing.nextBillingDate ||
      billing.firstPaymentDate,
  ) || addMonths(new Date(), 1);
}

async function safeBillingStatus(data, employerId) {
  const billing = data.billing && typeof data.billing === "object"
    ? data.billing
    : {};
  const plan = billingPlan(billing);
  const occupiedVacancySlots = employerId
    ? await countOccupiedVacancySlots(employerId)
    : 0;
  const vacancySlotLimit = plan ? plan.vacancySlotLimit : 0;
  const trialWindow = trialWindowForBilling(billing);
  const ddConfigured = directDebitConfigured(billing);
  return {
    provider: billing.provider || "",
    environment: billing.environment || "",
    plans: publicPlanList(),
    planId: plan ? plan.id : cleanText(billing.planId),
    planName: plan ? plan.name : cleanText(billing.planName),
    monthlyPrice: plan ? plan.amountPence / 100 : null,
    planAmountPence: plan ? plan.amountPence : null,
    currency: plan ? plan.currency : cleanText(billing.currency),
    billingInterval: plan ? plan.interval : cleanText(billing.billingInterval),
    vacancySlotLimit,
    occupiedVacancySlots,
    availableVacancySlots: Math.max(vacancySlotLimit - occupiedVacancySlots, 0),
    billingStatus: billing.billingStatus || billing.subscriptionStatus || "",
    subscriptionStatus: billing.subscriptionStatus || "",
    paymentStatus: billing.paymentStatus || "",
    directDebitConfigured: ddConfigured,
    directDebitStatus: billing.directDebitStatus || billing.mandateStatus || "",
    trialActive: trialWindow.isActive &&
      cleanText(billing.subscriptionStatus).toLowerCase() === "trial",
    trialStartedAt: billing.trialStartedAt || billing.trialStartDate || null,
    trialEndsAt: billing.trialEndsAt || billing.trialEndDate || null,
    firstPaymentDate: billing.firstPaymentDate ||
      billing.nextChargeDate ||
      billing.nextBillingDate ||
      null,
    goCardlessBillingRequestId: billing.goCardlessBillingRequestId || "",
    goCardlessBillingRequestFlowId: billing.goCardlessBillingRequestFlowId || "",
    goCardlessMandateId: billing.goCardlessMandateId || "",
    goCardlessSubscriptionId: billing.goCardlessSubscriptionId || "",
    goCardlessSubscriptionStatus: billing.goCardlessSubscriptionStatus || "",
    mandateStatus: billing.mandateStatus || "",
    currentPeriodStart: billing.currentPeriodStart || null,
    currentPeriodEnd: billing.currentPeriodEnd || null,
    nextChargeDate: billing.nextChargeDate || billing.nextBillingDate || null,
    lastPaymentStatus: billing.lastPaymentStatus || "",
    lastPaymentDate: billing.lastPaymentDate || null,
    lastPaymentAt: billing.lastPaymentAt || null,
    paymentActionRequired: billing.paymentActionRequired === true,
    paymentGraceStartedAt: billing.paymentGraceStartedAt || null,
    paymentGraceEndsAt: billing.paymentGraceEndsAt || null,
    currentPlanId: plan ? plan.id : cleanText(billing.currentPlan),
    pendingPlanId: cleanText(billing.pendingPlanId || billing.pendingPlan),
    pendingPlanEffectiveAt: billing.pendingPlanEffectiveAt || null,
    updatedAt: billing.updatedAt || null,
  };
}

function verifyGoCardlessWebhookSignature(rawBody, signature, secret) {
  if (!rawBody || !signature || !secret) return false;
  const computed = crypto
    .createHmac("sha256", secret)
    .update(rawBody)
    .digest("hex");
  const received = Buffer.from(String(signature), "utf8");
  const expected = Buffer.from(computed, "utf8");
  return received.length === expected.length &&
    crypto.timingSafeEqual(received, expected);
}

async function employerRefByBillingField(field, value) {
  const clean = cleanText(value);
  if (!clean) return null;
  const snapshot = await getFirestore()
    .collection("users")
    .where(`billing.${field}`, "==", clean)
    .limit(1)
    .get();
  if (snapshot.empty) return null;
  return snapshot.docs[0].ref;
}

async function updateEmployerBilling(employerRef, updates) {
  const now = FieldValue.serverTimestamp();
  await employerRef.set(
    {
      billing: {
        ...updates,
        provider: "gocardless",
        environment: "sandbox",
        updatedAt: now,
      },
      directDebit: {
        ...updates,
        provider: "gocardless",
        environment: "sandbox",
        updatedAt: now,
      },
    },
    { merge: true },
  );
  await employerRef
    .collection("billing")
    .doc("gocardlessSandboxDirectDebit")
    .set(
      {
        ...updates,
        provider: "gocardless",
        environment: "sandbox",
        updatedAt: now,
      },
      { merge: true },
    );
}

async function createBillingNotificationOnce(employerId, notificationId, payload) {
  if (!employerId || !notificationId) return;
  const ref = getFirestore()
    .collection("users")
    .doc(employerId)
    .collection("notifications")
    .doc(notificationId);
  const snap = await ref.get();
  if (snap.exists) return;
  await ref.set({
    notificationId,
    userId: employerId,
    type: "billing",
    category: "billing",
    read: false,
    badgeEligible: true,
    pushEligible: true,
    createdAt: FieldValue.serverTimestamp(),
    ...payload,
  });
}

async function startPaymentGrace(employerRef, reason, eventId) {
  const snap = await employerRef.get();
  const data = snap.data() || {};
  const billing = data.billing || {};
  const status = String(reason || "").includes("cancel")
    ? "payment_method_required"
    : "past_due";
  if (billing.paymentGraceStartedAt && billing.paymentGraceEndsAt) {
    await updateEmployerBilling(employerRef, {
      billingStatus: status,
      subscriptionStatus: status,
      paymentStatus: "failed",
      paymentActionRequired: true,
      paymentFailureReason: reason,
    });
    return;
  }

  const startedAt = new Date();
  const endsAt = new Date(
    startedAt.getTime() + PAYMENT_GRACE_DAYS * 24 * 60 * 60 * 1000,
  );
  await updateEmployerBilling(employerRef, {
    billingStatus: status,
    subscriptionStatus: status,
    paymentStatus: "failed",
    paymentActionRequired: true,
    paymentFailureReason: reason,
    paymentGraceStartedAt: Timestamp.fromDate(startedAt),
    paymentGraceEndsAt: Timestamp.fromDate(endsAt),
  });
  await createBillingNotificationOnce(
    employerRef.id,
    `billing_grace_started_${eventId || startedAt.getTime()}`,
    {
      title: "Direct Debit payment needs attention",
      message:
        "Your Direct Debit payment could not be completed. Please update your Direct Debit within 3 days to keep your vacancies active.",
      body:
        "Your Direct Debit payment could not be completed. Please update your Direct Debit within 3 days to keep your vacancies active.",
      targetType: "billing",
      targetId: employerRef.id,
    },
  );
}

async function clearPaymentGrace(employerRef) {
  const snap = await employerRef.get();
  const billing = (snap.data() || {}).billing || {};
  const trialWindow = trialWindowForBilling(billing);
  const subscriptionStatus = trialWindow.isActive ? "trial" : "active";
  await updateEmployerBilling(employerRef, {
    billingStatus: "active",
    subscriptionStatus,
    paymentStatus: "paid",
    trialActive: trialWindow.isActive,
    trialStatus: trialWindow.isActive ? "active" : "expired",
    paymentActionRequired: false,
    paymentFailureReason: "",
    paymentGraceStartedAt: FieldValue.delete(),
    paymentGraceEndsAt: FieldValue.delete(),
  });
  await restoreBillingSuspendedVacancies(employerRef);
}

async function restoreBillingSuspendedVacancies(employerRef) {
  const employerSnap = await employerRef.get();
  const employer = employerSnap.data() || {};
  const plan = billingPlan(employer.billing || {});
  if (!plan) return { restored: 0, skipped: 0 };

  const occupied = await countOccupiedVacancySlots(employerRef.id);
  let available = Math.max(plan.vacancySlotLimit - occupied, 0);
  if (available <= 0) return { restored: 0, skipped: 0 };

  const snapshot = await getFirestore()
    .collection("jobs")
    .where("ownerId", "==", employerRef.id)
    .where("billingSuspended", "==", true)
    .get();
  const batch = getFirestore().batch();
  let restored = 0;
  let skipped = 0;
  for (const doc of snapshot.docs) {
    const job = doc.data() || {};
    if (available <= 0) {
      skipped += 1;
      continue;
    }
    if (job.deleted === true || job.companyDeleted === true || job.employerDeleted === true) {
      skipped += 1;
      continue;
    }
    batch.set(doc.ref, {
      active: true,
      status: cleanText(job.preBillingSuspensionStatus) || "active",
      billingSuspended: false,
      billingRestoredAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    }, { merge: true });
    restored += 1;
    available -= 1;
  }
  if (restored > 0) await batch.commit();
  return { restored, skipped };
}

function isActiveBillingEntitlement(billing) {
  return activeTrialEntitlement(billing) || activePaidEntitlement(billing);
}

function safeJobPayload(data) {
  const payload = data && typeof data === "object" && !Array.isArray(data)
    ? { ...data }
    : {};
  delete payload.id;
  delete payload.createdAt;
  delete payload.updatedAt;
  delete payload.moderatedAt;
  delete payload.billingSuspended;
  delete payload.billingSuspendedAt;
  delete payload.preBillingSuspensionStatus;
  delete payload.slotCountedAt;
  delete payload.approvedAt;
  const providedStartDate = payload.startDate;
  const startDateMillis = Number(payload.startDateMillis);
  delete payload.startDateMillis;
  delete payload.startDate;
  if (Number.isFinite(startDateMillis) && startDateMillis > 0) {
    payload.startDate = Timestamp.fromMillis(startDateMillis);
  } else if (providedStartDate instanceof Timestamp) {
    payload.startDate = providedStartDate;
  }
  return payload;
}

function materialJobEditFields(data) {
  const payload = safeJobPayload(data);
  const blocked = new Set([
    "ownerId",
    "employerId",
    "createdBy",
    "moderationStatus",
    "status",
    "visibility",
    "filledPositions",
    "remainingPositions",
    "slotDecrementApplicationIds",
  ]);
  return Object.fromEntries(
    Object.entries(payload).filter(([key]) => !blocked.has(key)),
  );
}

async function assertOwnedSite(db, siteId, employerId, transaction) {
  if (siteId === undefined || siteId === null || siteId === "") return;
  if (typeof siteId !== "string" || siteId.length > 128 ||
      siteId.includes("/")) {
    throw new HttpsError("invalid-argument", "Invalid site selection.");
  }
  const ref = db.collection("sites").doc(siteId);
  const site = transaction ? await transaction.get(ref) : await ref.get();
  if (!site.exists || site.data()?.employerContextId !== employerId) {
    throw new HttpsError("permission-denied", "Site does not belong to this employer.");
  }
}

async function assertEmployerCanUseVacancySlot(employerId, transaction) {
  const firestore = getFirestore();
  const userRef = firestore.collection("users").doc(employerId);
  const userSnap = transaction
    ? await transaction.get(userRef)
    : await userRef.get();
  const user = userSnap.data() || {};
  if (!userSnap.exists || cleanText(user.role).toLowerCase() !== "employer") {
    throw new HttpsError("permission-denied", "Only employers can publish vacancies.");
  }
  if (!isActiveUserDocument(user)) {
    throw new HttpsError("permission-denied", "Your profile is temporarily suspended.");
  }

  const billing = user.billing || {};
  const plan = billingPlan(billing);
  if (!plan) {
    throw new HttpsError("failed-precondition", "Choose a STROYKA billing plan before publishing vacancies.");
  }
  if (billingBlocksNewVacancy(billing) ||
      !resolveEmployerEntitlements(user).canPostVacancies) {
    throw new HttpsError("failed-precondition", "Billing must be active before publishing a new vacancy.");
  }

  const occupiedVacancySlots = await countOccupiedVacancySlots(employerId);
  if (occupiedVacancySlots >= plan.vacancySlotLimit) {
    throw new HttpsError("resource-exhausted", "You have reached your active vacancy slot limit.");
  }

  return { user, billing, plan, occupiedVacancySlots };
}

async function activateDirectDebitEntitlement(
  employerRef,
  mandateId,
  subscriptionId,
  plan,
  subscription = {},
  mandateStatus = "active",
) {
  const snap = await employerRef.get();
  const billing = (snap.data() || {}).billing || {};
  const trialWindow = trialWindowForBilling(billing);
  const subscriptionStatus = trialWindow.isActive ? "trial" : "active";
  const firstPaymentDate =
    subscription.start_date ||
    (subscription.upcoming_payments &&
      subscription.upcoming_payments[0] &&
      subscription.upcoming_payments[0].charge_date) ||
    dateOnly(trialWindow.endsAt);

  await updateEmployerBilling(employerRef, {
    billingStatus: "active",
    subscriptionStatus,
    paymentStatus: "pending",
    directDebitEnabled: true,
    directDebitConfigured: true,
    mandateStatus,
    directDebitStatus: "active",
    directDebitMandateId: mandateId,
    goCardlessMandateId: mandateId,
    goCardlessSubscriptionId: subscriptionId,
    subscriptionStartedAt: FieldValue.serverTimestamp(),
    currentPeriodStart: FieldValue.serverTimestamp(),
    nextChargeDate: firstPaymentDate,
    firstPaymentDate,
    planId: plan.id,
    planName: plan.name,
    activePlanId: plan.id,
    activePlanName: plan.name,
    currentPlan: plan.id,
    currentPlanId: plan.id,
    pendingPlan: "",
    pendingPlanId: "",
    pendingPlanEffectiveAt: FieldValue.delete(),
    planAmountPence: plan.amountPence,
    monthlyPrice: plan.amountPence / 100,
    currency: plan.currency,
    billingInterval: plan.interval,
    vacancySlotLimit: plan.vacancySlotLimit,
    trialStartedAt: trialWindow.startedTimestamp,
    trialStartDate: trialWindow.startedTimestamp,
    trialEndsAt: trialWindow.endsTimestamp,
    trialEndDate: trialWindow.endsTimestamp,
    trialActive: trialWindow.isActive,
    trialStatus: trialWindow.isActive ? "active" : "expired",
    paymentActionRequired: false,
    paymentFailureReason: "",
    paymentGraceStartedAt: FieldValue.delete(),
    paymentGraceEndsAt: FieldValue.delete(),
	  });
  console.log("GOCARDLESS ENTITLEMENT ACTIVATED", JSON.stringify({
    employerId: employerRef.id,
    mandateId,
    mandateStatus,
    subscriptionId,
    subscriptionStatus,
    planId: plan.id,
    trialActive: trialWindow.isActive,
    firstPaymentDate,
  }));
  await restoreBillingSuspendedVacancies(employerRef);
}

async function ensureGoCardlessSubscription(
  employerRef,
  mandateId,
  accessToken,
  mandateStatus = "active",
) {
  const employerSnap = await employerRef.get();
  const employer = employerSnap.data() || {};
  const billing = employer.billing || {};
  const existingSubscriptionId = cleanText(billing.goCardlessSubscriptionId);
  const plan = billingPlan(billing);
  if (!plan) {
    throw new HttpsError(
      "failed-precondition",
      "A valid STROYKA billing plan is required before subscription creation.",
    );
  }
  if (existingSubscriptionId) {
    await reconcileGoCardlessSubscription(employerRef, accessToken);
    return existingSubscriptionId;
  }
  if (await reconcileGoCardlessSubscription(employerRef, accessToken)) {
    const recovered = (await employerRef.get()).data().billing.goCardlessSubscriptionId;
    return recovered;
  }
  const trialWindow = trialWindowForBilling(billing);

  const response = await goCardlessPost(
    "/subscriptions",
    {
      subscriptions: {
        amount: plan.amountPence,
        currency: plan.currency,
        name: `${plan.name} STROYKA company subscription`,
        interval_unit: "monthly",
        interval: 1,
        start_date: dateOnly(trialWindow.endsAt),
        metadata: {
          employer_id: employerRef.id,
          plan_id: plan.id,
          environment: "sandbox",
        },
        links: {
          mandate: mandateId,
        },
      },
    },
    accessToken,
    `stroyka-subscription-${employerRef.id}-${mandateId}`,
  );
  const subscription = response.subscriptions || response.subscription || {};
  const subscriptionId = cleanText(subscription.id);
  if (!subscriptionId) {
    throw new HttpsError(
      "unavailable",
      "GoCardless did not return a subscription.",
    );
	  }

	  await activateDirectDebitEntitlement(
	    employerRef,
	    mandateId,
	    subscriptionId,
	    plan,
	    subscription,
	    mandateStatus,
	  );

  return subscriptionId;
}

async function reconcileGoCardlessSubscription(
  employerRef, accessToken, observedPayment = null, confirmedAt = null,
) {
  const snapshot = await employerRef.get();
  const billing = (snapshot.data() || {}).billing || {};
  let subscriptionId = cleanText(billing.goCardlessSubscriptionId);
  const mandateId = cleanText(billing.goCardlessMandateId || billing.directDebitMandateId);
  if (!subscriptionId && mandateId) {
    const list = await goCardlessGet(
      `/subscriptions?mandate=${encodeURIComponent(mandateId)}`, accessToken,
    );
    const active = (list.subscriptions || []).filter((item) =>
      ["active", "pending_customer_approval"].includes(item.status));
    if (active.length > 1) {
      throw new HttpsError("failed-precondition", "Multiple active Direct Debit subscriptions need manual review.");
    }
    subscriptionId = cleanText(active[0] && active[0].id);
  }
  if (!subscriptionId) return false;

  const subscriptionResponse = await goCardlessGet(
    `/subscriptions/${encodeURIComponent(subscriptionId)}`, accessToken,
  );
  const subscription = subscriptionResponse.subscriptions || {};
  const ownerId = cleanText(subscription.metadata && subscription.metadata.employer_id);
  if (ownerId && ownerId !== employerRef.id) {
    throw new HttpsError("failed-precondition", "Subscription belongs to another account.");
  }
  const linkedMandateId = cleanText(subscription.links && subscription.links.mandate);
  if (mandateId && linkedMandateId && mandateId !== linkedMandateId) {
    throw new HttpsError("failed-precondition", "Subscription mandate does not match this account.");
  }
  const actualMandateId = linkedMandateId || mandateId;
  if (!actualMandateId) return false;
  const mandateResponse = await goCardlessGet(
    `/mandates/${encodeURIComponent(actualMandateId)}`, accessToken,
  );
  const mandate = mandateResponse.mandates || {};
  const mandateStatus = cleanText(mandate.status).toLowerCase();
  const subscriptionStatus = cleanText(subscription.status).toLowerCase();
  const validMandate = CONFIGURED_MANDATE_STATUSES.has(mandateStatus);
  const activeSubscription = subscriptionStatus === "active";
  const paymentResponse = await goCardlessGet(
    `/payments?subscription=${encodeURIComponent(subscriptionId)}&limit=100`, accessToken,
  );
  const payments = paymentResponse.payments || [];
  if (observedPayment && observedPayment.links &&
      observedPayment.links.subscription === subscriptionId) {
    const index = payments.findIndex((payment) => payment.id === observedPayment.id);
    if (index >= 0) payments[index] = observedPayment;
    else payments.push(observedPayment);
  }
  const successful = latestConfirmedPayment(payments);
  const latest = payments.slice().sort((a, b) =>
    String(b.charge_date || b.created_at || "")
      .localeCompare(String(a.charge_date || a.created_at || "")))[0];
  const lastSuccessfulCharge = successful && successful.charge_date || "";
  const pendingCharges = payments
    .filter((payment) =>
      (PENDING_PAYMENT_STATUSES.has(payment.status) || payment.status === "created") &&
      payment.charge_date && payment.charge_date > lastSuccessfulCharge)
    .map((payment) => payment.charge_date).sort();
  const nextChargeDate = activeSubscription
    ? nextScheduledCharge(subscription, lastSuccessfulCharge) || pendingCharges[0] || null
    : null;
  const updates = {
    goCardlessSubscriptionId: subscriptionId,
    goCardlessMandateId: actualMandateId,
    directDebitMandateId: actualMandateId,
    mandateStatus,
    directDebitStatus: mandateStatus,
    directDebitConfigured: validMandate && activeSubscription,
    directDebitEnabled: validMandate && activeSubscription,
    goCardlessSubscriptionStatus: subscriptionStatus,
    lastProviderSyncAt: FieldValue.serverTimestamp(),
  };
  updates.nextChargeDate = nextChargeDate;
  if (successful) {
    updates.lastPaymentId = successful.id;
    updates.lastPaymentStatus = successful.status;
    updates.lastPaymentDate = successful.charge_date || null;
    const confirmationTime = timestampToDate(confirmedAt);
    if (confirmationTime && observedPayment && successful.id === observedPayment.id) {
      updates.lastPaymentAt = Timestamp.fromDate(confirmationTime);
    }
  }
  const pendingPlan = planForId(cleanText(billing.pendingPlanId));
  const pendingAt = timestampToDate(billing.pendingPlanEffectiveAt);
  if (pendingPlan && pendingAt && successful && successful.charge_date >= dateOnly(pendingAt)) {
    Object.assign(updates, {
      planId: pendingPlan.id,
      planName: pendingPlan.name,
      activePlanId: pendingPlan.id,
      activePlanName: pendingPlan.name,
      currentPlan: pendingPlan.id,
      currentPlanId: pendingPlan.id,
      planAmountPence: pendingPlan.amountPence,
      monthlyPrice: pendingPlan.amountPence / 100,
      vacancySlotLimit: pendingPlan.vacancySlotLimit,
      pendingPlan: "",
      pendingPlanId: "",
      pendingPlanEffectiveAt: FieldValue.delete(),
    });
  }
  if (latest) updates.paymentStatus = latest.status;
  if (validMandate && activeSubscription && !billing.paymentActionRequired) {
    const trial = trialWindowForBilling(billing);
    updates.billingStatus = "active";
    updates.subscriptionStatus = trial.isActive && !successful ? "trial" : "active";
  } else if (!activeSubscription && ["cancelled", "finished"].includes(subscriptionStatus)) {
    updates.subscriptionStatus = subscriptionStatus;
  }
  await updateEmployerBilling(employerRef, updates);
  return true;
}

async function reconcileBillingRequest(employerRef, billingRequestId, accessToken) {
  const response = await goCardlessGet(
    `/billing_requests/${encodeURIComponent(billingRequestId)}`,
    accessToken,
  );
  const billingRequest = response.billing_requests || response.billing_request || {};
  const links = billingRequest.links || {};
  const mandateId = cleanText(
    links.mandate ||
      (billingRequest.mandate_request &&
        billingRequest.mandate_request.links &&
        billingRequest.mandate_request.links.mandate),
  );
  const customerId = cleanText(
    links.customer ||
      (billingRequest.resources && billingRequest.resources.customer),
  );
  const status = cleanText(billingRequest.status);

  const updates = {
    billingStatus: status === "fulfilled" ? "mandate_pending" : "setup_pending",
    goCardlessBillingRequestId: billingRequestId,
    goCardlessBillingRequestStatus: status,
  };
  if (customerId) updates.goCardlessCustomerId = customerId;
  if (mandateId) {
    updates.goCardlessMandateId = mandateId;
    updates.directDebitMandateId = mandateId;
    updates.mandateStatus = "pending_submission";
    updates.directDebitStatus = "pending_submission";
  }

  if (status === "fulfilled" && mandateId) {
    const mandateResponse = await goCardlessGet(
      `/mandates/${encodeURIComponent(mandateId)}`,
      accessToken,
    );
    const mandate = mandateResponse.mandates || mandateResponse.mandate || {};
    const mandateStatus = cleanText(mandate.status);
    if (mandateStatus) {
      updates.mandateStatus = mandateStatus;
      updates.directDebitStatus = mandateStatus;
    }
    console.log("GOCARDLESS BILLING REQUEST RECONCILED", JSON.stringify({
      employerId: employerRef.id,
      billingRequestId,
      billingRequestStatus: status,
      mandateId,
      mandateStatus,
      configuredStatus: CONFIGURED_MANDATE_STATUSES.has(mandateStatus),
    }));
    await updateEmployerBilling(employerRef, updates);
    if (CONFIGURED_MANDATE_STATUSES.has(mandateStatus)) {
      await ensureGoCardlessSubscription(
        employerRef,
        mandateId,
        accessToken,
        mandateStatus,
      );
    }
    return;
  }
  await updateEmployerBilling(employerRef, updates);
}

async function processGoCardlessEvent(event, accessToken) {
  const resourceType = cleanText(event.resource_type);
  const action = cleanText(event.action);
  const links = event.links || {};

  if (resourceType === "billing_requests") {
    const billingRequestId = cleanText(links.billing_request);
    const employerRef = await employerRefByBillingField(
      "goCardlessBillingRequestId",
      billingRequestId,
    );
    console.log("GOCARDLESS EVENT CORRELATION", JSON.stringify({
      eventId: cleanText(event.id),
      resourceType,
      action,
      billingRequestId,
      employerMatched: !!employerRef,
    }));
    if (!employerRef) return "billing_request_unmatched";
    if (action === "fulfilled") {
      await reconcileBillingRequest(employerRef, billingRequestId, accessToken);
      return "billing_request_fulfilled";
    }
    if (["cancelled", "failed"].includes(action)) {
      const current = (await employerRef.get()).data() || {};
      if (cleanText((current.billing || {}).goCardlessSubscriptionId)) {
        await reconcileGoCardlessSubscription(employerRef, accessToken);
        return "billing_request_superseded";
      }
      await updateEmployerBilling(employerRef, {
        billingStatus: "failed",
        subscriptionStatus: "setup_required",
        paymentStatus: "failed",
      });
      return "billing_request_failed";
    }
  }

  if (resourceType === "mandates") {
    const mandateId = cleanText(links.mandate);
    const employerRef = await employerRefByBillingField(
      "goCardlessMandateId",
      mandateId,
    );
    console.log("GOCARDLESS EVENT CORRELATION", JSON.stringify({
      eventId: cleanText(event.id),
      resourceType,
      action,
      mandateId,
      employerMatched: !!employerRef,
    }));
    if (!employerRef) return "mandate_unmatched";
    if (["created", "submitted"].includes(action)) {
      await updateEmployerBilling(employerRef, {
        billingStatus: "mandate_pending",
        subscriptionStatus: "setup_required",
        mandateStatus: action,
        directDebitStatus: action,
        goCardlessMandateId: mandateId,
        directDebitMandateId: mandateId,
      });
      if (CONFIGURED_MANDATE_STATUSES.has(action)) {
        await ensureGoCardlessSubscription(
          employerRef,
          mandateId,
          accessToken,
          action,
        );
        return "mandate_subscription_ensured";
      }
      return "mandate_pending";
    }
	    if (["active", "reinstated"].includes(action)) {
	      await ensureGoCardlessSubscription(
	        employerRef,
	        mandateId,
	        accessToken,
	        action,
	      );
	      await clearPaymentGrace(employerRef);
	      return "mandate_active_subscription_ensured";
	    }
	    if (["cancelled", "failed", "expired", "blocked"].includes(action)) {
	      await startPaymentGrace(employerRef, `mandate_${action}`, event.id);
	      return "mandate_inactive";
	    }
  }

  if (resourceType === "subscriptions") {
    const subscriptionId = cleanText(links.subscription);
    const employerRef = await employerRefByBillingField(
      "goCardlessSubscriptionId",
      subscriptionId,
    );
    console.log("GOCARDLESS EVENT CORRELATION", JSON.stringify({
      eventId: cleanText(event.id),
      resourceType,
      action,
      subscriptionId,
      employerMatched: !!employerRef,
    }));
    if (!employerRef) return "subscription_unmatched";
	    if (["created", "customer_approval_granted"].includes(action)) {
	      await updateEmployerBilling(employerRef, {
	        billingStatus: "active",
	        subscriptionStatus: "active",
	        goCardlessSubscriptionId: subscriptionId,
	      });
	      await clearPaymentGrace(employerRef);
	      return "subscription_active";
	    }
	    if (["cancelled", "finished"].includes(action)) {
	      await startPaymentGrace(employerRef, `subscription_${action}`, event.id);
	      return "subscription_cancelled";
	    }
  }

  if (resourceType === "payments") {
    const paymentId = cleanText(links.payment);
    let subscriptionId = cleanText(links.subscription);
    if (!subscriptionId && paymentId) {
      const paymentResponse = await goCardlessGet(
        `/payments/${encodeURIComponent(paymentId)}`, accessToken,
      );
      subscriptionId = cleanText(
        paymentResponse.payments && paymentResponse.payments.links &&
        paymentResponse.payments.links.subscription,
      );
    }
    const employerRef = await employerRefByBillingField(
      "goCardlessSubscriptionId",
      subscriptionId,
    );
    if (!employerRef) return "payment_unmatched";
	    if (["failed", "cancelled", "charged_back"].includes(action)) {
	      const paymentResponse = await goCardlessGet(
        `/payments/${encodeURIComponent(paymentId)}`, accessToken,
      );
	      const payment = paymentResponse.payments || {};
	      const currentBilling = ((await employerRef.get()).data() || {}).billing || {};
	      if (SUCCESSFUL_PAYMENT_STATUSES.has(payment.status) ||
          (currentBilling.lastPaymentDate && payment.charge_date &&
            currentBilling.lastPaymentDate > payment.charge_date)) {
	        return "payment_failure_superseded";
	      }
	      await startPaymentGrace(employerRef, `payment_${action}`, event.id);
	      return "payment_failed";
	    }
	    if (SUCCESSFUL_PAYMENT_STATUSES.has(action)) {
      const paymentResponse = await goCardlessGet(
        `/payments/${encodeURIComponent(paymentId)}`, accessToken,
      );
      if (!SUCCESSFUL_PAYMENT_STATUSES.has(
        paymentResponse.payments && paymentResponse.payments.status,
      )) {
        throw new HttpsError("unavailable", "Payment confirmation is not yet available from GoCardless.");
      }
      await clearPaymentGrace(employerRef);
	      await reconcileGoCardlessSubscription(
        employerRef, accessToken, paymentResponse.payments, event.created_at,
      );
	      return "payment_confirmed";
	    }
	    if (PENDING_PAYMENT_STATUSES.has(action) || action === "created") {
	      await reconcileGoCardlessSubscription(employerRef, accessToken);
	      return "payment_pending";
	    }
	    return "payment_ignored";
	  }

  return "ignored";
}

function isEmployerBillingManager(user, uid) {
  const role = String(user.role || "").trim().toLowerCase();
  return role === "employer" &&
    isActiveUserDocument(user) &&
    (
      !user.ownerId ||
      String(user.ownerId) === uid
    );
}

function goCardlessPrefilledCustomer(user) {
  const customer = {
    email: cleanText(user.billingEmail || user.email),
    country_code: "GB",
    postal_code: cleanText(
      user.billingPostcode ||
        (user.billing && user.billing.billingPostcode) ||
        user.postcode,
    ),
  };
  const companyName = cleanText(user.companyName || user.name);
  if (companyName) customer.company_name = companyName;

  return Object.fromEntries(
    Object.entries(customer).filter(([, value]) => {
      return value !== undefined && value !== null && String(value).trim();
    }),
  );
}

exports.createGoCardlessDirectDebitSetup = onCall(
  {
    secrets: [goCardlessAccessToken],
    timeoutSeconds: 20,
    memory: "256MiB",
  },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError(
        "unauthenticated",
        "Please sign in to set up Direct Debit.",
      );
    }

    const uid = request.auth.uid;
    const userRef = getFirestore().collection("users").doc(uid);
    const userSnap = await userRef.get();
    const user = userSnap.data() || {};

    if (!userSnap.exists || !isEmployerBillingManager(user, uid)) {
      throw new HttpsError(
        "permission-denied",
        "Only the company account owner can set up Direct Debit.",
      );
    }

    const accessToken = goCardlessAccessToken.value();
    if (!accessToken) {
      throw new HttpsError(
        "failed-precondition",
        "GoCardless Sandbox is not configured.",
      );
    }
    const planId = cleanText(request.data && request.data.planId).toLowerCase();
    const plan = planForId(planId);
    if (!plan) {
      throw new HttpsError(
        "invalid-argument",
        "Choose a valid STROYKA subscription plan.",
      );
    }

    if (request.data && request.data.replaceMandate !== true) {
      const billing = user.billing || {};
      const existingRequestId = cleanText(billing.goCardlessBillingRequestId);
      if (existingRequestId) {
        const existingRequest = await goCardlessGet(
          `/billing_requests/${encodeURIComponent(existingRequestId)}`, accessToken,
        );
        const requestStatus = cleanText(
          existingRequest.billing_requests && existingRequest.billing_requests.status,
        );
        if (!["cancelled", "failed"].includes(requestStatus)) {
          await reconcileBillingRequest(userRef, existingRequestId, accessToken);
          throw new HttpsError("failed-precondition",
            "Direct Debit setup is already in progress or complete. Refresh its status first.");
        }
      }
      if (billing.goCardlessMandateId || billing.goCardlessSubscriptionId) {
        await reconcileGoCardlessSubscription(userRef, accessToken);
        const latest = (await userRef.get()).data().billing || {};
        if (latest.goCardlessMandateId || latest.goCardlessSubscriptionId) {
          throw new HttpsError("failed-precondition",
            "Direct Debit already exists. Refresh its status or choose Replace Direct Debit.");
        }
      }
    }

    const billingRequestResponse = await goCardlessPost(
      "/billing_requests",
      {
        billing_requests: {
          mandate_request: {
            scheme: "bacs",
            currency: "GBP",
          },
          metadata: {
            employer_id: uid,
            plan_id: plan.id,
            environment: "sandbox",
          },
        },
      },
      accessToken,
      `stroyka-dd-request-${uid}-${Date.now()}`,
    );

    const billingRequest =
      billingRequestResponse.billing_requests ||
      billingRequestResponse.billing_request ||
      {};
    const billingRequestId = cleanText(billingRequest.id);

    if (!billingRequestId) {
      throw new HttpsError(
        "unavailable",
        "GoCardless did not return a billing request.",
      );
    }

    const returnUri = functionBaseUrl("goCardlessReturn");
    const exitUri = functionBaseUrl("goCardlessExit");
    const billingFlowResponse = await goCardlessPost(
      "/billing_request_flows",
      {
        billing_request_flows: {
          redirect_uri: returnUri,
          exit_uri: exitUri,
          show_success_redirect_button: true,
          prefilled_customer: goCardlessPrefilledCustomer(user),
          links: {
            billing_request: billingRequestId,
          },
        },
      },
      accessToken,
      `stroyka-dd-flow-${uid}-${billingRequestId}`,
    );

    const billingFlow =
      billingFlowResponse.billing_request_flows ||
      billingFlowResponse.billing_request_flow ||
      {};
    const billingRequestFlowId = cleanText(billingFlow.id);
    const authorisationUrl = cleanText(billingFlow.authorisation_url);

    if (!billingRequestFlowId || !authorisationUrl) {
      throw new HttpsError(
        "unavailable",
        "GoCardless did not return an authorisation URL.",
      );
    }

	    const now = FieldValue.serverTimestamp();
	    const setupPayload = {
      provider: "gocardless",
      environment: "sandbox",
      planId: plan.id,
      planName: plan.name,
      activePlanId: plan.id,
	      activePlanName: plan.name,
	      currentPlan: plan.id,
	      currentPlanId: plan.id,
	      planAmountPence: plan.amountPence,
      monthlyPrice: plan.amountPence / 100,
      currency: plan.currency,
      billingInterval: plan.interval,
      vacancySlotLimit: plan.vacancySlotLimit,
      billingStatus: "setup_pending",
      subscriptionStatus: "setup_required",
      paymentStatus: "pending",
      paymentMethod: "direct_debit",
	      currentPaymentMethod: "direct_debit",
	      goCardlessBillingRequestId: billingRequestId,
	      goCardlessBillingRequestFlowId: billingRequestFlowId,
	      directDebitEnabled: false,
	      directDebitConfigured: false,
	      directDebitStatus: "setup_pending",
	      mandateStatus: "setup_pending",
	      updatedAt: now,
		    };

	    await userRef.set(
	      {
        billing: setupPayload,
        directDebit: setupPayload,
      },
      { merge: true },
    );
    await userRef
      .collection("billing")
      .doc("gocardlessSandboxDirectDebit")
      .set(
        {
          ...setupPayload,
          createdAt: now,
        },
        { merge: true },
      );

    return {
      authorisationUrl,
      billingRequestId,
      billingRequestFlowId,
      planId: plan.id,
	    };
	  },
		);

exports.changeGoCardlessPlan = onCall(
  {
    secrets: [goCardlessAccessToken],
    timeoutSeconds: 30,
    memory: "256MiB",
  },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError(
        "unauthenticated",
        "Please sign in to change your billing plan.",
      );
    }

    const uid = request.auth.uid;
    const userRef = getFirestore().collection("users").doc(uid);
    const userSnap = await userRef.get();
    const user = userSnap.data() || {};
    if (!userSnap.exists || !isEmployerBillingManager(user, uid)) {
      throw new HttpsError(
        "permission-denied",
        "Only the company account owner can change billing plan.",
      );
    }

    const newPlan = planForId(cleanText(request.data && request.data.planId));
    if (!newPlan) {
      throw new HttpsError(
        "invalid-argument",
        "Choose a valid STROYKA subscription plan.",
      );
    }

    const accessToken = goCardlessAccessToken.value();
    if (!accessToken) {
      throw new HttpsError("failed-precondition", "GoCardless Sandbox is not configured.");
    }
    await reconcileGoCardlessSubscription(userRef, accessToken);
    const currentUser = (await userRef.get()).data() || {};
    const billing = currentUser.billing || {};
    if (!directDebitConfigured(billing)) {
      throw new HttpsError(
        "failed-precondition",
        "Set up Direct Debit before changing plan.",
      );
    }

    const currentPlan = billingPlan(billing);
    const subscriptionId = cleanText(billing.goCardlessSubscriptionId);
    if (!subscriptionId || billing.goCardlessSubscriptionStatus !== "active") {
      throw new HttpsError("failed-precondition", "An active Direct Debit subscription is required to change plan.");
    }
    const providerResponse = await goCardlessGet(
      `/subscriptions/${encodeURIComponent(subscriptionId)}`, accessToken,
    );
    const providerSubscription = providerResponse.subscriptions || {};
    if (currentPlan && currentPlan.id === newPlan.id &&
        Number(providerSubscription.amount) === newPlan.amountPence) {
      return await safeBillingStatus(currentUser, uid);
    }
    const updatedSubscription = Number(providerSubscription.amount) === newPlan.amountPence
      ? providerSubscription
      : (await goCardlessPut(
        `/subscriptions/${encodeURIComponent(subscriptionId)}`,
        {subscriptions: {
          amount: newPlan.amountPence,
          name: `${newPlan.name} STROYKA company subscription`,
          metadata: {employer_id: uid, plan_id: newPlan.id, environment: "sandbox"},
        }},
        accessToken,
      )).subscriptions || {};
    if (Number(updatedSubscription.amount) !== newPlan.amountPence ||
        updatedSubscription.id !== subscriptionId) {
      throw new HttpsError("unavailable", "GoCardless did not confirm the plan change.");
    }

    const trialWindow = trialWindowForBilling(billing);
    const trialActive = trialWindow.isActive &&
      cleanText(billing.subscriptionStatus).toLowerCase() === "trial";
    const currentAmount = currentPlan ? currentPlan.amountPence : 0;
    const now = FieldValue.serverTimestamp();
    const nextChargeDate = nextScheduledCharge(updatedSubscription);

    if (trialActive || newPlan.amountPence >= currentAmount) {
      await updateEmployerBilling(userRef, {
        billingStatus: "active",
        subscriptionStatus: trialActive ? "trial" : "active",
        paymentStatus: billing.paymentStatus || "pending",
        planId: newPlan.id,
        planName: newPlan.name,
        activePlanId: newPlan.id,
        activePlanName: newPlan.name,
        currentPlan: newPlan.id,
        currentPlanId: newPlan.id,
        pendingPlan: "",
        pendingPlanId: "",
        pendingPlanEffectiveAt: FieldValue.delete(),
        planAmountPence: newPlan.amountPence,
        monthlyPrice: newPlan.amountPence / 100,
        currency: newPlan.currency,
        billingInterval: newPlan.interval,
        vacancySlotLimit: newPlan.vacancySlotLimit,
        planChangedAt: now,
        ...(nextChargeDate ? {nextChargeDate} : {}),
        planChangeDirection: !currentPlan || newPlan.amountPence >= currentAmount
          ? "upgrade"
          : "trial_downgrade",
        trialStartedAt: trialWindow.startedTimestamp,
        trialStartDate: trialWindow.startedTimestamp,
        trialEndsAt: trialWindow.endsTimestamp,
        trialEndDate: trialWindow.endsTimestamp,
        trialActive,
        trialStatus: trialActive ? "active" : "expired",
      });
      await restoreBillingSuspendedVacancies(userRef);
    } else {
      const effectiveAt = billingPeriodEnd(billing);
      await updateEmployerBilling(userRef, {
        pendingPlan: newPlan.id,
        pendingPlanId: newPlan.id,
        pendingPlanName: newPlan.name,
        pendingPlanAmountPence: newPlan.amountPence,
        pendingPlanVacancySlotLimit: newPlan.vacancySlotLimit,
        pendingPlanEffectiveAt: Timestamp.fromDate(effectiveAt),
        planChangeDirection: "downgrade",
        planChangeRequestedAt: now,
        ...(nextChargeDate ? {nextChargeDate} : {}),
      });
    }

    const refreshed = await userRef.get();
    return await safeBillingStatus(refreshed.data() || {}, uid);
  },
);

	exports.createVacancyWithEntitlement = onCall(
  {
    timeoutSeconds: 20,
    memory: "256MiB",
  },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Please sign in to post a vacancy.");
    }
    const uid = request.auth.uid;
    const firestore = getFirestore();
    const jobData = safeJobPayload(request.data && request.data.jobData);
    if (!(jobData.startDate instanceof Timestamp)) {
      throw new HttpsError(
        "invalid-argument",
        "Expected start date is required.",
      );
    }
    const now = new Date();
    const todayUtc = Date.UTC(
      now.getUTCFullYear(),
      now.getUTCMonth(),
      now.getUTCDate(),
    );
    if (jobData.startDate.toMillis() < todayUtc) {
      throw new HttpsError(
        "invalid-argument",
        "Expected start date cannot be in the past.",
      );
    }
    const lockRef = firestore.collection("billing_entitlement_locks").doc(uid);
    const jobRef = firestore.collection("jobs").doc();

    await firestore.runTransaction(async (transaction) => {
      await transaction.get(lockRef);
      await assertEmployerCanUseVacancySlot(uid, transaction);
      await assertOwnedSite(firestore, jobData.siteId, uid, transaction);
      transaction.set(lockRef, {
        employerId: uid,
        updatedAt: FieldValue.serverTimestamp(),
      }, { merge: true });
      transaction.set(jobRef, {
        ...jobData,
        ownerId: uid,
        employerId: uid,
        status: "active",
        visibility: "public",
        moderationStatus: "pending_review",
        moderationReason: "",
        viewedByAdmin: false,
        billingSlotCheckedAt: FieldValue.serverTimestamp(),
        createdAt: FieldValue.serverTimestamp(),
        updatedAt: FieldValue.serverTimestamp(),
      });
    });

    return { jobId: jobRef.id };
  },
);

exports.submitVacancyEditReview = onCall(
  {
    timeoutSeconds: 20,
    memory: "256MiB",
  },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Please sign in to edit a vacancy.");
    }
    const uid = request.auth.uid;
    const jobId = cleanText(request.data && request.data.jobId);
    const proposedChanges = materialJobEditFields(
      request.data && request.data.proposedChanges,
    );
    if (!jobId) {
      throw new HttpsError("invalid-argument", "Vacancy id is required.");
    }
    if (Object.keys(proposedChanges).length === 0) {
      throw new HttpsError("invalid-argument", "No vacancy changes were provided.");
    }

    const firestore = getFirestore();
    const jobRef = firestore.collection("jobs").doc(jobId);
    const reviewRef = firestore.collection("vacancy_edit_reviews").doc();
    await firestore.runTransaction(async (transaction) => {
      const [jobSnap, user] = await transaction.getAll(jobRef,
        firestore.collection("users").doc(uid));
      if (!canUseEmploymentFeatures(user.data())) {
        throw new HttpsError("permission-denied", "Employment vacancies are not available.");
      }
      if (!jobSnap.exists) {
        throw new HttpsError("not-found", "Vacancy is no longer available.");
      }
      const job = jobSnap.data() || {};
      const isOwner = job.ownerId === uid ||
        job.employerId === uid ||
        job.createdBy === uid ||
        job.userId === uid;
      if (!isOwner) {
        throw new HttpsError("permission-denied", "You cannot edit this vacancy.");
      }

      await assertOwnedSite(firestore, proposedChanges.siteId, uid, transaction);

      transaction.set(reviewRef, {
        originalVacancyId: jobId,
        companyId: job.ownerId || job.employerId || uid,
        employerId: job.employerId || job.ownerId || uid,
        submittedBy: uid,
        currentSnapshot: job,
        proposedChanges,
        changedFields: Object.keys(proposedChanges),
        reviewStatus: "pending",
        adminDecision: "",
        submittedAt: FieldValue.serverTimestamp(),
        updatedAt: FieldValue.serverTimestamp(),
      });
      transaction.set(jobRef, {
        pendingEditReview: true,
        latestEditReviewId: reviewRef.id,
        editReviewStatus: "pending",
        updatedAt: FieldValue.serverTimestamp(),
      }, { merge: true });
    });

    return { reviewId: reviewRef.id };
  },
);

exports.reviewVacancyEdit = onCall(
  {
    timeoutSeconds: 20,
    memory: "256MiB",
  },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Please sign in as admin.");
    }
    const uid = request.auth.uid;
    const firestore = getFirestore();
    const adminSnap = await firestore.collection("users").doc(uid).get();
    if (cleanText((adminSnap.data() || {}).role).toLowerCase() !== "admin") {
      throw new HttpsError("permission-denied", "Only admins can review vacancy edits.");
    }

    const reviewId = cleanText(request.data && request.data.reviewId);
    const decision = cleanText(request.data && request.data.decision).toLowerCase();
    const note = cleanText(request.data && request.data.note);
    if (!reviewId || !["approve", "reject", "treat_as_new"].includes(decision)) {
      throw new HttpsError("invalid-argument", "Choose a valid review decision.");
    }

    const reviewRef = firestore.collection("vacancy_edit_reviews").doc(reviewId);
    await firestore.runTransaction(async (transaction) => {
      const reviewSnap = await transaction.get(reviewRef);
      if (!reviewSnap.exists) {
        throw new HttpsError("not-found", "Vacancy edit review was not found.");
      }
      const review = reviewSnap.data() || {};
      if (review.reviewStatus !== "pending") {
        throw new HttpsError("failed-precondition", "This vacancy edit has already been reviewed.");
      }
      const jobId = cleanText(review.originalVacancyId);
      const jobRef = firestore.collection("jobs").doc(jobId);
      const jobSnap = await transaction.get(jobRef);
      if (!jobSnap.exists) {
        throw new HttpsError("not-found", "Original vacancy was not found.");
      }

      const jobUpdate = {
        pendingEditReview: false,
        editReviewStatus: decision,
        latestEditReviewId: reviewId,
        updatedAt: FieldValue.serverTimestamp(),
      };
      if (decision === "approve") {
        Object.assign(jobUpdate, materialJobEditFields(review.proposedChanges));
        jobUpdate.editApprovedAt = FieldValue.serverTimestamp();
        jobUpdate.editApprovedBy = uid;
      }

      transaction.set(jobRef, jobUpdate, { merge: true });
      transaction.set(reviewRef, {
        reviewStatus: "reviewed",
        adminDecision: decision,
        adminNote: note,
        reviewedBy: uid,
        reviewedAt: FieldValue.serverTimestamp(),
        updatedAt: FieldValue.serverTimestamp(),
      }, { merge: true });
    });

    return { reviewId, decision };
  },
);

exports.getCompanyBillingStatus = onCall(
  {
    secrets: [goCardlessAccessToken],
    timeoutSeconds: 15,
    memory: "256MiB",
  },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError(
        "unauthenticated",
        "Please sign in to view billing status.",
      );
    }

    const uid = request.auth.uid;
    const userRef = getFirestore().collection("users").doc(uid);
    const userSnap = await userRef.get();
    const user = userSnap.data() || {};
    if (!userSnap.exists || !isEmployerBillingManager(user, uid)) {
      throw new HttpsError(
        "permission-denied",
        "Only the company account owner can view billing status.",
      );
    }

    const billing = user.billing || {};
    const explicitRefresh = request.data && request.data.refresh === true;
    const lastSync = timestampToDate(billing.lastProviderSyncAt);
    const syncDue = !lastSync || Date.now() - lastSync.getTime() > 60000;
    const chargeDate = timestampToDate(billing.nextChargeDate);
    const staleCharge = !chargeDate || chargeDate.getTime() < Date.now() - 86400000;
    const accessToken = goCardlessAccessToken.value();
    if (accessToken && (explicitRefresh || syncDue &&
        (!directDebitConfigured(billing) || staleCharge))) {
      if (billing.goCardlessSubscriptionId || billing.goCardlessMandateId) {
        const reconciled = await reconcileGoCardlessSubscription(userRef, accessToken);
        if (reconciled) {
          const refreshed = await userRef.get();
          return await safeBillingStatus(refreshed.data() || {}, uid);
        }
      }
    }
    const billingRequestId = cleanText(billing.goCardlessBillingRequestId);
    const billingLifecycleState = cleanText(
      billing.billingStatus || billing.subscriptionStatus,
    ).toLowerCase();
    const pending = [
      "setup_pending",
      "mandate_pending",
      "setup_required",
    ].includes(billingLifecycleState) || !directDebitConfigured(billing);

    if (pending && billingRequestId && (explicitRefresh || syncDue)) {
      if (accessToken) {
        await reconcileBillingRequest(userRef, billingRequestId, accessToken);
      }
    }

	    const refreshed = await userRef.get();
	    return await safeBillingStatus(refreshed.data() || {}, uid);
  },
);

exports.cancelGoCardlessSubscription = onCall(
  {
    secrets: [goCardlessAccessToken],
    timeoutSeconds: 15,
    memory: "256MiB",
  },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError(
        "unauthenticated",
        "Please sign in to cancel Direct Debit.",
      );
    }

    const uid = request.auth.uid;
    const userRef = getFirestore().collection("users").doc(uid);
    const userSnap = await userRef.get();
    const user = userSnap.data() || {};
    if (!userSnap.exists || !isEmployerBillingManager(user, uid)) {
      throw new HttpsError(
        "permission-denied",
        "Only the company account owner can cancel Direct Debit.",
      );
    }

    const billing = user.billing || {};
    const subscriptionId = cleanText(billing.goCardlessSubscriptionId);
    if (subscriptionId) {
      const accessToken = goCardlessAccessToken.value();
      if (!accessToken) {
        throw new HttpsError(
          "failed-precondition",
          "GoCardless Sandbox is not configured.",
        );
      }
      await goCardlessPost(
        `/subscriptions/${encodeURIComponent(subscriptionId)}/actions/cancel`,
        {},
        accessToken,
        `stroyka-cancel-subscription-${uid}-${subscriptionId}`,
      );
    }

	    await updateEmployerBilling(userRef, {
	      directDebitEnabled: false,
	      directDebitConfigured: false,
	      mandateStatus: "cancelled",
	      directDebitStatus: "cancelled",
	      cancelledAt: FieldValue.serverTimestamp(),
	    });
	    await startPaymentGrace(
	      userRef,
	      "direct_debit_cancelled",
	      `manual_cancel_${Date.now()}`,
	    );

	    const refreshed = await userRef.get();
	    return await safeBillingStatus(refreshed.data() || {}, uid);
	  },
	);

exports.enforceBillingGraceExpiry = onSchedule(
  {
    schedule: "every 60 minutes",
    timeoutSeconds: 120,
    memory: "512MiB",
  },
  async () => {
    const firestore = getFirestore();
    const now = Timestamp.now();
    const statusSnapshots = await Promise.all(
      ["past_due", "payment_method_required"].map((status) => firestore
        .collection("users")
        .where("billing.billingStatus", "==", status)
        .get()),
    );
    const employerDocs = new Map();
    for (const snapshot of statusSnapshots) {
      for (const doc of snapshot.docs) {
        employerDocs.set(doc.id, doc);
      }
    }

    let suspendedEmployers = 0;
    let suspendedVacancies = 0;
    for (const employerDoc of employerDocs.values()) {
      const employer = employerDoc.data() || {};
      const billing = employer.billing || {};
      const graceEndsAt = billing.paymentGraceEndsAt;
      if (!graceEndsAt || typeof graceEndsAt.toMillis !== "function") continue;
      if (graceEndsAt.toMillis() > now.toMillis()) continue;

      await updateEmployerBilling(employerDoc.ref, {
        billingStatus: "suspended",
        subscriptionStatus: "suspended",
        paymentStatus: "failed",
        paymentActionRequired: true,
        billingSuspendedAt: FieldValue.serverTimestamp(),
      });

      const jobs = await firestore
        .collection("jobs")
        .where("ownerId", "==", employerDoc.id)
        .where("moderationStatus", "==", "approved")
        .get();
      const batch = firestore.batch();
      for (const jobDoc of jobs.docs) {
        const job = jobDoc.data() || {};
        if (!isSlotOccupyingJob(job)) continue;
        batch.set(jobDoc.ref, {
          active: false,
          status: "suspended",
          billingSuspended: true,
          suspensionReason: "billing_suspended",
          preBillingSuspensionStatus: job.status || "active",
          billingSuspendedAt: FieldValue.serverTimestamp(),
          updatedAt: FieldValue.serverTimestamp(),
        }, { merge: true });
        suspendedVacancies += 1;
      }
      await batch.commit();
      suspendedEmployers += 1;
      await createBillingNotificationOnce(
        employerDoc.id,
        `billing_grace_expired_${graceEndsAt.toMillis()}`,
        {
          title: "Vacancies suspended",
          message:
            "Your Direct Debit issue was not resolved within 3 days. Live vacancies have been suspended until billing is restored.",
          body:
            "Your Direct Debit issue was not resolved within 3 days. Live vacancies have been suspended until billing is restored.",
          targetType: "billing",
          targetId: employerDoc.id,
        },
      );
    }

    console.log("BILLING GRACE EXPIRY COMPLETE", JSON.stringify({
      suspendedEmployers,
      suspendedVacancies,
    }));
  },
);

exports.goCardlessReturn = onRequest((request, response) => {
  response
    .status(200)
    .set("Content-Type", "text/html; charset=utf-8")
    .send(
      htmlResponse(
        "Direct Debit setup submitted",
        "Your GoCardless Sandbox Direct Debit setup has been submitted. You may now return to STROYKA. We will confirm the final mandate status after GoCardless sends webhook events.",
      ),
    );
});

exports.goCardlessExit = onRequest((request, response) => {
  response
    .status(200)
    .set("Content-Type", "text/html; charset=utf-8")
    .send(
      htmlResponse(
        "Direct Debit setup not completed",
        "The GoCardless Sandbox Direct Debit setup was not completed. You may return to STROYKA and try again when ready.",
      ),
    );
});

exports.goCardlessWebhook = onRequest(
  {
    secrets: [goCardlessWebhookSecret, goCardlessAccessToken],
    timeoutSeconds: 30,
    memory: "256MiB",
  },
  async (request, response) => {
  if (request.method !== "POST") {
    response.set("Allow", "POST").status(405).send("Method Not Allowed");
    return;
  }

  const rawBody = request.rawBody || Buffer.from("");
  const signature = request.get("Webhook-Signature") || "";
  const webhookSecret = goCardlessWebhookSecret.value();
  const validSignature = verifyGoCardlessWebhookSignature(
    rawBody,
    signature,
    webhookSecret,
  );
  if (!validSignature) {
    console.warn(
      "GOCARDLESS WEBHOOK INVALID SIGNATURE",
      JSON.stringify({ rawBodyBytes: rawBody.length }),
    );
    response.status(498).send("Invalid webhook signature");
    return;
  }

  let body = {};
  try {
    body = JSON.parse(rawBody.toString("utf8"));
  } catch (error) {
    response.status(400).send("Invalid JSON");
    return;
  }
  const events = Array.isArray(body.events) ? body.events : [];

  console.log(
    "GOCARDLESS WEBHOOK RECEIVED",
    JSON.stringify({
      rawBodyBytes: rawBody.length,
      eventCount: events.length,
      hasSignatureHeader: true,
    }),
  );

  const accessToken = goCardlessAccessToken.value();
  const processed = [];
  const skipped = [];
  for (const event of events) {
    const eventId = cleanText(event.id);
    if (!eventId) continue;
    const eventRef = getFirestore()
      .collection("gocardless_processed_events")
      .doc(eventId);
    const claimed = await getFirestore().runTransaction(async (transaction) => {
      const existing = await transaction.get(eventRef);
      const state = existing.data() || {};
      const started = timestampToDate(state.processingStartedAt);
      if (state.status === "processed") return "processed";
      if (state.status === "processing" && started &&
          Date.now() - started.getTime() < 120000) return "processing";
      transaction.set(eventRef, {
        provider: "gocardless",
        environment: "sandbox",
        resourceType: cleanText(event.resource_type),
        action: cleanText(event.action),
        receivedAt: FieldValue.serverTimestamp(),
        processingStartedAt: FieldValue.serverTimestamp(),
        status: "processing",
      }, {merge: true});
      return "claimed";
    });
    if (claimed === "processing") {
      response.status(503).send("Webhook event is still processing");
      return;
    }
    if (claimed === "processed") {
      skipped.push(eventId);
      continue;
    }

    try {
      const result = await processGoCardlessEvent(event, accessToken);
      await eventRef.set({
        status: "processed",
        result,
        processedAt: FieldValue.serverTimestamp(),
      }, {merge: true});
      processed.push(eventId);
    } catch (error) {
      await eventRef.set({
        status: "failed",
        failedAt: FieldValue.serverTimestamp(),
      }, {merge: true});
      console.error("GOCARDLESS WEBHOOK EVENT FAILED", JSON.stringify({
        eventId, resourceType: cleanText(event.resource_type),
        action: cleanText(event.action),
      }));
      response.status(500).send("Webhook event processing failed");
      return;
    }
  }

  response.status(200).json({
    received: true,
    processed,
    skipped,
  });
  },
);

function activeMemberStatus(status) {
  const normalized = String(status || "").trim().toLowerCase();
  return ![
    "removed",
    "deleted",
    "inactive",
    "left",
    "rejected",
  ].includes(normalized);
}

function isHeldDocument(data) {
  const status = String(data.status || "").trim().toLowerCase();
  return data.moderationHold === true ||
    data.held === true ||
    data.suspended === true ||
    data.profileHeld === true ||
    data.profileSuspended === true ||
    status === "suspended" ||
    status === "on_hold";
}

function isActiveUserDocument(data) {
  return data &&
    !isHeldDocument(data) &&
    data.deleted !== true &&
    data.accountDeleted !== true &&
    data.anonymised !== true &&
    data.active !== false;
}

function isActiveTeamDocument(data) {
  return data &&
    !isHeldDocument(data) &&
    data.deleted !== true &&
    data.accountDeleted !== true &&
    data.active !== false;
}

function addMemberId(ids, value) {
  const id = String(value || "").trim();
  if (id) ids.add(id);
}

function addMemberIdsFromList(ids, value) {
  if (!Array.isArray(value)) return;
  for (const item of value) {
    if (typeof item === "string") {
      addMemberId(ids, item);
    } else if (item && typeof item === "object") {
      addMemberId(
        ids,
        item.userId || item.uid || item.workerId || item.id,
      );
    }
  }
}

function addMemberIdsFromStatusMap(ids, value) {
  if (!value || typeof value !== "object" || Array.isArray(value)) return;
  for (const [memberId, status] of Object.entries(value)) {
    if (activeMemberStatus(status)) addMemberId(ids, memberId);
  }
}

function teamApplicationMemberIds(team) {
  const ids = new Set();
  addMemberIdsFromList(ids, team.members);
  addMemberIdsFromList(ids, team.memberIds);
  addMemberId(ids, team.ownerId);
  addMemberId(ids, team.createdBy);
  addMemberId(ids, team.leaderId);
  addMemberIdsFromStatusMap(ids, team.memberStatuses);
  addMemberIdsFromStatusMap(ids, team.membersStatus);
  return [...ids];
}

function activeApplicationStatus(status) {
  const normalized = String(status || "").trim().toLowerCase();
  return ![
    "withdrawn",
    "cancelled",
    "canceled",
    "deleted",
    "removed",
    "inactive",
  ].includes(normalized);
}

function isPublicApplicationJob(job) {
  const moderationStatus = String(job.moderationStatus || "").trim();
  const status = String(job.status || "").trim().toLowerCase();
  const statusAllowed = !Object.prototype.hasOwnProperty.call(job, "status") ||
    ["active", "published", "open"].includes(status);
  return moderationStatus === "approved" &&
    statusAllowed &&
    !isHeldDocument(job) &&
    job.deleted !== true &&
    job.companyDeleted !== true &&
    job.employerDeleted !== true;
}

function firstStringValue(data, keys) {
  for (const key of keys) {
    const value = data[key];
    if (value !== undefined && value !== null) {
      const text = String(value).trim();
      if (text) return text;
    }
  }
  return "";
}

function readIntValue(value) {
  if (typeof value === "number" && Number.isFinite(value)) {
    return Math.trunc(value);
  }
  const parsed = Number.parseInt(String(value || ""), 10);
  return Number.isFinite(parsed) ? parsed : 0;
}

function jobPositionCounts(job) {
  const positions = readIntValue(
    job.positions ||
      job.totalPositions ||
      job.totalSlots ||
      job.workersNeeded ||
      job.requiredWorkers,
  );
  const filledPositions = readIntValue(
    job.filledPositions || job.acceptedCount || job.hiredCount,
  );
  const remainingKeys = [
    "remainingPositions",
    "openSlots",
    "availablePositions",
    "availableSlots",
    "remainingSlots",
    "positionsAvailable",
  ];
  const hasStoredRemaining = remainingKeys.some((key) => {
    return Object.prototype.hasOwnProperty.call(job, key) &&
      job[key] !== null &&
      job[key] !== undefined;
  });
  const remainingRaw = readIntValue(
    job.remainingPositions ||
      job.openSlots ||
      job.availablePositions ||
      job.availableSlots ||
      job.remainingSlots ||
      job.positionsAvailable,
  );
  const remaining = hasStoredRemaining
    ? remainingRaw
    : Math.max(positions - filledPositions, 0);

  return { positions, filledPositions, remaining };
}

function applicationPhysicalAddressFields(job) {
  return {
    addressLine1: job.addressLine1 || job.siteAddressLine1 || "",
    addressLine2: job.addressLine2 || job.siteAddressLine2 || "",
    addressLine3: job.addressLine3 || job.siteAddressLine3 || "",
    townCity: job.townCity || job.siteTownCity || job.city || "",
    county: job.county || job.siteCounty || "",
    postcode: job.postcode || job.sitePostcode || "",
    country: job.country || job.siteCountry || "",
    fullAddress: job.fullAddress || job.address || job.siteAddress || "",
  };
}

function applicationJobSnapshotFields(job) {
  return {
    companyName: job.companyName || job.employerName || "",
    companyLogoUrl: job.companyLogoUrl || job.employerAvatarUrl || "",
    employerAvatarUrl: job.employerAvatarUrl || job.companyLogoUrl || "",
    payType: job.payType || job.compensationType || "",
    payAmount: job.payAmount || job.salary || job.rate || "",
    payUnit: job.payUnit || job.rateUnit || "",
    duration: job.duration || "",
    jobType: job.jobType || job.type || "",
    jobStatusAtApplication: job.status || "",
  };
}

exports.submitTeamApplication = onCall(
  {
    timeoutSeconds: 15,
    memory: "256MiB",
  },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError(
        "unauthenticated",
        "Please sign in to apply as a team.",
      );
    }

    const uid = request.auth.uid;
    const jobId = cleanText(request.data && request.data.jobId);
    const teamId = cleanText(request.data && request.data.teamId);

    console.log(
      "TEAM APPLY FUNCTION START",
      JSON.stringify({ uid, jobId, teamId }),
    );

    if (!jobId || !teamId) {
      throw new HttpsError(
        "invalid-argument",
        "Team application data is missing.",
      );
    }

    const db = getFirestore();
    const applicationId = `team_${jobId}_${teamId}`;
    const userRef = db.collection("users").doc(uid);
    const teamRef = db.collection("teams").doc(teamId);
    const jobRef = db.collection("jobs").doc(jobId);
    const applicationRef = db.collection("applications").doc(applicationId);

    const result = await db.runTransaction(async (transaction) => {
      console.log(
        "TEAM APPLY TX READ START",
        JSON.stringify({
          userPath: userRef.path,
          teamPath: teamRef.path,
          jobPath: jobRef.path,
          applicationPath: applicationRef.path,
        }),
      );

      const userSnap = await transaction.get(userRef);
      const teamSnap = await transaction.get(teamRef);
      const jobSnap = await transaction.get(jobRef);
      const applicationSnap = await transaction.get(applicationRef);

      console.log(
        "TEAM APPLY TX READ SUCCESS",
        JSON.stringify({
          userExists: userSnap.exists,
          teamExists: teamSnap.exists,
          jobExists: jobSnap.exists,
          applicationExists: applicationSnap.exists,
        }),
      );

      if (!userSnap.exists || !isActiveUserDocument(userSnap.data() || {})) {
        throw new HttpsError(
          "permission-denied",
          "Only active workers can submit applications.",
        );
      }

      const user = userSnap.data() || {};
      if (String(user.role || "").trim().toLowerCase() !== "worker") {
        throw new HttpsError(
          "permission-denied",
          "Only workers can submit applications.",
        );
      }

      if (!teamSnap.exists) {
        throw new HttpsError("not-found", "Team is no longer available.");
      }

      const team = teamSnap.data() || {};
      if (!isActiveTeamDocument(team)) {
        throw new HttpsError(
          "failed-precondition",
          "Team is no longer active.",
        );
      }

      let members = teamApplicationMemberIds(team);
      if (!members.includes(uid)) {
        throw new HttpsError(
          "permission-denied",
          "Only team members can apply with this team.",
        );
      }
      members = [...new Set(members)].sort();

      if (!jobSnap.exists) {
        throw new HttpsError("not-found", "Job is no longer available.");
      }

      const job = jobSnap.data() || {};
      if (!isPublicApplicationJob(job)) {
        throw new HttpsError(
          "failed-precondition",
          "This job is not accepting applications.",
        );
      }

      const counts = jobPositionCounts(job);
      if (counts.positions <= 0) {
        throw new HttpsError(
          "failed-precondition",
          "This job has invalid position data.",
        );
      }
      if (members.length > counts.remaining) {
        throw new HttpsError(
          "failed-precondition",
          "Not enough positions available.",
        );
      }

      if (applicationSnap.exists) {
        const existing = applicationSnap.data() || {};
        if (activeApplicationStatus(existing.status)) {
          throw new HttpsError(
            "already-exists",
            "This team already applied for this job.",
          );
        }
      }

      const ownerId = firstStringValue(job, [
        "ownerId",
        "employerId",
        "createdBy",
        "userId",
      ]);
      if (!ownerId) {
        throw new HttpsError(
          "failed-precondition",
          "This job is missing employer information.",
        );
      }

      const now = FieldValue.serverTimestamp();
      const payload = {
        jobId,
        jobTitle: firstStringValue(job, ["title", "trade"]) || "Job",
        jobTrade: job.trade || "",
        jobSite: job.site || "",
        ...applicationPhysicalAddressFields(job),
        ...applicationJobSnapshotFields(job),
        type: "team",
        teamId,
        teamName: firstStringValue(team, ["name", "teamName"]) || "Team",
        teamAvatarUrl: team.avatarUrl || team.photo || "",
        workerId: uid,
        applicantId: uid,
        members,
        workersCount: members.length,
        membersStatus: Object.fromEntries(members.map((id) => [id, "pending"])),
        employerId: ownerId,
        ownerId,
        status: "pending",
        viewedByEmployer: false,
        createdAt: now,
        updatedAt: now,
        applicationActivityAt: now,
        unreadFor: [ownerId],
      };

      console.log(
        "TEAM APPLY TX WRITE START",
        JSON.stringify({
          path: applicationRef.path,
          workersCount: members.length,
          ownerId,
        }),
      );

      transaction.set(applicationRef, payload, { merge: true });

      return {
        applicationId,
        workersCount: members.length,
      };
    });

    console.log(
      "TEAM APPLY FUNCTION SUCCESS",
      JSON.stringify({ uid, jobId, teamId, applicationId }),
    );

    return result;
  },
);

function notificationPreferences(user) {
  const settings = user.settings || {};
  const stored = settings.notifications || user.notificationPreferences || {};
  return {
    ...DEFAULT_NOTIFICATION_PREFERENCES,
    ...stored,
  };
}

function preferenceKeyForCategory(category) {
  switch (category) {
    case "job":
      return "jobAlerts";
    case "application":
      return "applicationUpdates";
    case "offer":
      return "offers";
    case "chat":
      return "messages";
    case "admin":
      return "adminMessages";
    case "billing":
      return "billing";
    case "support":
      return "supportReplies";
    case "policy":
      return "policyUpdates";
    default:
      return "enabled";
  }
}

function categoryFor(data) {
  const type = String(data.type || "");
  if (data.category) return String(data.category);
  if (type.includes("offer")) return "offer";
  if (type === "message" || data.chatId) return "chat";
  if (type === "job_alert" || type === "job_status") return "job";
  if (type === "billing" || data.relatedPaymentRequestId) return "billing";
  if (type === "support" || data.relatedSupportRequestId) return "support";
  if (type === "admin_message") return "admin";
  if (type === "policy_update" || type === "legal_update") return "policy";
  if (
    type === "application" ||
    type === "application_status" ||
    type === "application_reopened"
  ) {
    return "application";
  }
  return "alert";
}

function tokenList(user) {
  const tokens = new Set();
  if (typeof user.fcmToken === "string" && user.fcmToken.trim()) {
    tokens.add(user.fcmToken.trim());
  }
  if (Array.isArray(user.fcmTokens)) {
    user.fcmTokens.forEach((token) => {
      if (typeof token === "string" && token.trim()) tokens.add(token.trim());
    });
  }
  return [...tokens];
}

async function userTokenList(userId, user) {
  const tokens = new Set(tokenList(user));
  const snapshot = await getFirestore()
    .collection("users")
    .doc(userId)
    .collection("deviceTokens")
    .where("active", "==", true)
    .get();

  snapshot.forEach((doc) => {
    const data = doc.data() || {};
    const token = typeof data.token === "string" ? data.token.trim() : "";
    if (token) tokens.add(token);
  });

  return [...tokens];
}

function cleanData(data) {
  const payload = {};
  for (const [key, value] of Object.entries(data)) {
    if (value === null || value === undefined) continue;
    if (typeof value === "string") {
      payload[key] = value;
    } else if (
      typeof value === "number" ||
      typeof value === "boolean"
    ) {
      payload[key] = String(value);
    }
  }
  return payload;
}

async function unreadBadgeCount(userId, prefs) {
  if (prefs.badges === false) return 0;

  const notifications = await getFirestore()
    .collection("users")
    .doc(userId)
    .collection("notifications")
    .where("read", "==", false)
    .count()
    .get();

  const chats = await getFirestore()
    .collection("chats")
    .where("unreadFor", "array-contains", userId)
    .count()
    .get();

  const unreadNotifications = notifications.data().count || 0;
  const unreadChats = chats.data().count || 0;
  const serviceChats = await getFirestore().collection(`service_conversation_inbox/${userId}/threads`)
    .where("unread", ">", 0).count().get();
  const totalUnreadChats = unreadChats + (serviceChats.data().count || 0);
  const badge = unreadNotifications + totalUnreadChats;

  await getFirestore().collection("users").doc(userId).set(
    {
      notificationState: {
        unreadCount: unreadNotifications,
        unreadChatCount: totalUnreadChats,
        badgeCount: badge,
        updatedAt: FieldValue.serverTimestamp(),
      },
    },
    { merge: true },
  );

  return badge;
}

exports.sendUserNotificationPush = onDocumentCreated(
  "users/{userId}/notifications/{notificationId}",
  async (event) => {
    const notification = event.data.data();
    const { userId, notificationId } = event.params;

    if (!notification || notification.pushEligible === false) return;

    const userDoc = await getFirestore().collection("users").doc(userId).get();
    if (!userDoc.exists) return;

    const user = userDoc.data() || {};
    if (notification.targetType === "service_conversation" && unavailableUser(user)) return;
    const prefs = notificationPreferences(user);
    const category = categoryFor(notification);
    const categoryKey = preferenceKeyForCategory(category);

    if (prefs.enabled === false || prefs[categoryKey] === false) return;

    const reviewEvent = notification.targetType === "service_review";
    if (reviewEvent && (notification.userId !== userId ||
        (notification.type === "service_review_received" && notification.serviceProviderId !== userId))) return;
    const serviceMessage = notification.targetType === "service_conversation" || reviewEvent;
    const tokens = serviceMessage ? await serviceConversations.boundDevices(getFirestore(), userId) :
      await userTokenList(userId, user);
    if (tokens.length === 0) return;

    const push = notification.push || {};
    const title = String(push.title || notification.title || "STROYKA");
    const body = String(
      push.body ||
        notification.body ||
        notification.message ||
        "You have a new notification",
    );
    const badge = await unreadBadgeCount(userId, prefs);
    const data = {
      ...cleanData(push.data || {}),
      ...cleanData(notification),
      userId,
      notificationId,
      category,
    };

    if (serviceMessage) {
      const claimed = await getFirestore().runTransaction(async (tx) => {
        const current = await tx.get(event.data.ref);
        if (!current.exists || current.get("read") === true || current.get("push.serviceClaimedAt")) return false;
        tx.update(event.data.ref, {"push.serviceClaimedAt": FieldValue.serverTimestamp()});
        return true;
      });
      if (!claimed) return;
    }

    const response = await getMessaging().sendEachForMulticast({
      tokens,
      notification: {
        title,
        body,
      },
      data,
      android: {
        priority: "high",
        notification: {
          channelId: "default_channel",
          sound: prefs.sound === false ? undefined : "default",
          notificationCount: badge,
        },
      },
      apns: {
        payload: {
          aps: {
            sound: prefs.sound === false ? undefined : "default",
            badge,
          },
        },
      },
    });

    const invalidTokens = [];
    response.responses.forEach((result, index) => {
      const code = result.error && result.error.code;
      if (
        code === "messaging/invalid-registration-token" ||
        code === "messaging/registration-token-not-registered"
      ) {
        invalidTokens.push(tokens[index]);
      }
    });

    if (serviceMessage) {
      await Promise.all(invalidTokens.map((token) => serviceConversations.removeDevice(getFirestore(), userId, token)));
    } else if (invalidTokens.length > 0) {
      const userRef = getFirestore().collection("users").doc(userId);
      const writes = [
        userRef.set(
          {
            fcmTokens: FieldValue.arrayRemove(...invalidTokens),
            push: {
              updatedAt: FieldValue.serverTimestamp(),
            },
          },
          { merge: true },
        ),
      ];
      invalidTokens.forEach((token) => {
        writes.push(userRef.collection("deviceTokens").doc(token).set(
          {
            active: false,
            invalidatedAt: FieldValue.serverTimestamp(),
          },
          { merge: true },
        ));
      });
      await Promise.all(writes);
    }

    await event.data.ref.set(
      {
        push: {
          sent: response.successCount > 0,
          sentAt: FieldValue.serverTimestamp(),
          successCount: response.successCount,
          failureCount: response.failureCount,
        },
      },
      { merge: true },
    );
  },
);

exports.sendChatNotification = onDocumentCreated(
  "chats/{chatId}/messages/{messageId}",
  async (event) => {
    const message = event.data.data();
    const chatId = event.params.chatId;

    const chatDoc = await getFirestore().collection("chats").doc(chatId).get();
    if (!chatDoc.exists) return;

    const chat = chatDoc.data();
    const senderId = String(message.senderId || "");
    if (!senderId) return;

    const recipients = new Set();
    for (const id of Array.isArray(chat.members) ? chat.members : []) {
      if (id) recipients.add(String(id));
    }
    for (const id of Array.isArray(chat.participants) ? chat.participants : []) {
      if (id) recipients.add(String(id));
    }
    if (chat.workerId) recipients.add(String(chat.workerId));
    if (chat.employerId) recipients.add(String(chat.employerId));
    recipients.delete(senderId);
    if (recipients.size === 0) return;

    const attachments = Array.isArray(message.attachments) ? message.attachments : [];
    const body = String(message.text || "").trim() ||
      (attachments.length > 0 ? "Sent an attachment" : "New chat message");

    const writes = [];
    for (const receiverId of recipients) {
      const notificationRef = getFirestore()
        .collection("users")
        .doc(receiverId)
        .collection("notifications")
        .doc();

      writes.push(notificationRef.set({
        notificationId: notificationRef.id,
        userId: receiverId,
        type: "message",
        category: "chat",
        title: "New message",
        message: body,
        body,
        targetType: "chat",
        targetId: chatId,
        chatId,
        read: false,
        badgeEligible: true,
        pushEligible: true,
        createdAt: FieldValue.serverTimestamp(),
        push: {
          title: "New message",
          body,
          category: "chat",
          sound: true,
          badge: true,
          data: {
            notificationId: notificationRef.id,
            userId: receiverId,
            type: "message",
            category: "chat",
            targetType: "chat",
            targetId: chatId,
            chatId,
          },
        },
      }));
    }

    await Promise.all(writes);
  },
);
