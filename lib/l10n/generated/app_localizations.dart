import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_pl.dart';
import 'app_localizations_ru.dart';
import 'app_localizations_uk.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('pl'),
    Locale('ru'),
    Locale('uk'),
  ];

  /// No description provided for @servicesNoActiveSubscription.
  ///
  /// In en, this message translates to:
  /// **'No active subscription'**
  String get servicesNoActiveSubscription;

  /// No description provided for @servicesDirectoryListing.
  ///
  /// In en, this message translates to:
  /// **'Directory listing'**
  String get servicesDirectoryListing;

  /// No description provided for @servicesCustomerReviews.
  ///
  /// In en, this message translates to:
  /// **'Customer reviews'**
  String get servicesCustomerReviews;

  /// No description provided for @servicesBillingMonth.
  ///
  /// In en, this message translates to:
  /// **'month'**
  String get servicesBillingMonth;

  /// No description provided for @servicesStoreCheckoutUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Checkout is unavailable here. Existing subscriptions can still be managed.'**
  String get servicesStoreCheckoutUnavailable;

  /// No description provided for @servicesConfirmSubscription.
  ///
  /// In en, this message translates to:
  /// **'Confirm your subscription'**
  String get servicesConfirmSubscription;

  /// No description provided for @servicesStartFreeTrial.
  ///
  /// In en, this message translates to:
  /// **'Start free trial'**
  String get servicesStartFreeTrial;

  /// No description provided for @servicesSubscribe.
  ///
  /// In en, this message translates to:
  /// **'Subscribe'**
  String get servicesSubscribe;

  /// No description provided for @servicesContinueGoCardless.
  ///
  /// In en, this message translates to:
  /// **'Continue to GoCardless'**
  String get servicesContinueGoCardless;

  /// No description provided for @servicesDueToday.
  ///
  /// In en, this message translates to:
  /// **'Amount due today'**
  String get servicesDueToday;

  /// No description provided for @servicesTrialDuration.
  ///
  /// In en, this message translates to:
  /// **'Free trial: one calendar month'**
  String get servicesTrialDuration;

  /// No description provided for @servicesEstimatedFirstPayment.
  ///
  /// In en, this message translates to:
  /// **'Estimated first payment'**
  String get servicesEstimatedFirstPayment;

  /// No description provided for @servicesPaymentDatePending.
  ///
  /// In en, this message translates to:
  /// **'Confirmed after Direct Debit setup'**
  String get servicesPaymentDatePending;

  /// No description provided for @servicesDirectDebit.
  ///
  /// In en, this message translates to:
  /// **'Payment method: Direct Debit'**
  String get servicesDirectDebit;

  /// No description provided for @servicesMonthlyRenewal.
  ///
  /// In en, this message translates to:
  /// **'Automatic monthly renewal'**
  String get servicesMonthlyRenewal;

  /// No description provided for @servicesCheckoutRedirect.
  ///
  /// In en, this message translates to:
  /// **'You will be redirected to GoCardless to securely enter your bank details and set up your Direct Debit.'**
  String get servicesCheckoutRedirect;

  /// No description provided for @servicesCheckoutUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Checkout is currently unavailable for this account.'**
  String get servicesCheckoutUnavailable;

  /// No description provided for @servicesSubscriptionStarted.
  ///
  /// In en, this message translates to:
  /// **'Subscription start date'**
  String get servicesSubscriptionStarted;

  /// No description provided for @servicesNextPaymentAmount.
  ///
  /// In en, this message translates to:
  /// **'Next payment amount'**
  String get servicesNextPaymentAmount;

  /// No description provided for @servicesAutoRenew.
  ///
  /// In en, this message translates to:
  /// **'Auto-renewal'**
  String get servicesAutoRenew;

  /// No description provided for @servicesSaveChanges.
  ///
  /// In en, this message translates to:
  /// **'Save changes'**
  String get servicesSaveChanges;

  /// No description provided for @servicesContactAddress.
  ///
  /// In en, this message translates to:
  /// **'Business/contact address'**
  String get servicesContactAddress;

  /// No description provided for @servicesProvided.
  ///
  /// In en, this message translates to:
  /// **'Services provided'**
  String get servicesProvided;

  /// No description provided for @servicesProfessionalHeading.
  ///
  /// In en, this message translates to:
  /// **'Professional information'**
  String get servicesProfessionalHeading;

  /// No description provided for @servicesPublishAddress.
  ///
  /// In en, this message translates to:
  /// **'Publish full business address'**
  String get servicesPublishAddress;

  /// No description provided for @servicesProfileStatus.
  ///
  /// In en, this message translates to:
  /// **'Profile status'**
  String get servicesProfileStatus;

  /// No description provided for @servicesActivationHint.
  ///
  /// In en, this message translates to:
  /// **'Complete your profile and choose an active plan to appear automatically in the directory.'**
  String get servicesActivationHint;

  /// No description provided for @servicesSearchOnly.
  ///
  /// In en, this message translates to:
  /// **'Search services'**
  String get servicesSearchOnly;

  /// No description provided for @servicesMatchAny.
  ///
  /// In en, this message translates to:
  /// **'Match any selected service'**
  String get servicesMatchAny;

  /// No description provided for @servicesTrialActive.
  ///
  /// In en, this message translates to:
  /// **'Trial active'**
  String get servicesTrialActive;

  /// No description provided for @servicesTrialEnds.
  ///
  /// In en, this message translates to:
  /// **'Trial ends'**
  String get servicesTrialEnds;

  /// No description provided for @servicesStartTrial.
  ///
  /// In en, this message translates to:
  /// **'Start one-month free trial'**
  String get servicesStartTrial;

  /// No description provided for @servicesTrialConsent.
  ///
  /// In en, this message translates to:
  /// **'One free calendar month; no payment is taken during the trial. Paid renewal requires a separately authorized subscription.'**
  String get servicesTrialConsent;

  /// No description provided for @servicesSandboxTrialConsent.
  ///
  /// In en, this message translates to:
  /// **'One free calendar month starts after Direct Debit setup. The selected monthly payment is scheduled after the trial unless you cancel.'**
  String get servicesSandboxTrialConsent;

  /// No description provided for @servicesNativeBillingInfo.
  ///
  /// In en, this message translates to:
  /// **'This store build saves your plan preference and synchronizes subscription status. Checkout is not available in this build.'**
  String get servicesNativeBillingInfo;

  /// No description provided for @servicesPlanSaved.
  ///
  /// In en, this message translates to:
  /// **'Plan preference saved. No subscription has been activated.'**
  String get servicesPlanSaved;

  /// No description provided for @servicesOwnerPrivate.
  ///
  /// In en, this message translates to:
  /// **'Private — visible only to you'**
  String get servicesOwnerPrivate;

  /// No description provided for @servicesPublicationIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Profile incomplete'**
  String get servicesPublicationIncomplete;

  /// No description provided for @servicesPublicationInactive.
  ///
  /// In en, this message translates to:
  /// **'Profile inactive'**
  String get servicesPublicationInactive;

  /// No description provided for @servicesPublicationPaymentPending.
  ///
  /// In en, this message translates to:
  /// **'Subscription/payment pending'**
  String get servicesPublicationPaymentPending;

  /// No description provided for @servicesPublicationHidden.
  ///
  /// In en, this message translates to:
  /// **'Hidden by you'**
  String get servicesPublicationHidden;

  /// No description provided for @servicesPublicationChanges.
  ///
  /// In en, this message translates to:
  /// **'Changes requested'**
  String get servicesPublicationChanges;

  /// No description provided for @servicesPublicationActive.
  ///
  /// In en, this message translates to:
  /// **'Profile active — Published'**
  String get servicesPublicationActive;

  /// No description provided for @servicesPublicationExpired.
  ///
  /// In en, this message translates to:
  /// **'Subscription expired'**
  String get servicesPublicationExpired;

  /// No description provided for @servicesPublicationSuspended.
  ///
  /// In en, this message translates to:
  /// **'Profile suspended'**
  String get servicesPublicationSuspended;

  /// No description provided for @servicesPublicationNeedsPlan.
  ///
  /// In en, this message translates to:
  /// **'An active plan is required to appear in the directory.'**
  String get servicesPublicationNeedsPlan;

  /// No description provided for @servicesGoBilling.
  ///
  /// In en, this message translates to:
  /// **'Go to Billing'**
  String get servicesGoBilling;

  /// No description provided for @servicesBillingRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh subscription status'**
  String get servicesBillingRefresh;

  /// No description provided for @servicesRequestChanges.
  ///
  /// In en, this message translates to:
  /// **'Request changes'**
  String get servicesRequestChanges;

  /// No description provided for @servicesPerformance.
  ///
  /// In en, this message translates to:
  /// **'Performance'**
  String get servicesPerformance;

  /// No description provided for @serviceChatLabel.
  ///
  /// In en, this message translates to:
  /// **'Service conversation'**
  String get serviceChatLabel;

  /// No description provided for @serviceChatRequests.
  ///
  /// In en, this message translates to:
  /// **'Requests'**
  String get serviceChatRequests;

  /// No description provided for @serviceChatClients.
  ///
  /// In en, this message translates to:
  /// **'Clients'**
  String get serviceChatClients;

  /// No description provided for @serviceChatSearch.
  ///
  /// In en, this message translates to:
  /// **'Search by name or service'**
  String get serviceChatSearch;

  /// No description provided for @serviceChatArchive.
  ///
  /// In en, this message translates to:
  /// **'Archive'**
  String get serviceChatArchive;

  /// No description provided for @serviceChatBackToInbox.
  ///
  /// In en, this message translates to:
  /// **'Back to inbox'**
  String get serviceChatBackToInbox;

  /// No description provided for @serviceChatRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore from archive'**
  String get serviceChatRestore;

  /// No description provided for @serviceChatMoveRequest.
  ///
  /// In en, this message translates to:
  /// **'Move to Requests'**
  String get serviceChatMoveRequest;

  /// No description provided for @serviceChatMoveClient.
  ///
  /// In en, this message translates to:
  /// **'Accept'**
  String get serviceChatMoveClient;

  /// No description provided for @serviceChatUnread.
  ///
  /// In en, this message translates to:
  /// **'Mark as unread'**
  String get serviceChatUnread;

  /// No description provided for @serviceChatRead.
  ///
  /// In en, this message translates to:
  /// **'Read'**
  String get serviceChatRead;

  /// No description provided for @serviceChatBlock.
  ///
  /// In en, this message translates to:
  /// **'Block conversation'**
  String get serviceChatBlock;

  /// No description provided for @serviceChatBlocked.
  ///
  /// In en, this message translates to:
  /// **'Messaging is blocked. Your conversation history is still available.'**
  String get serviceChatBlocked;

  /// No description provided for @serviceChatBlockConfirm.
  ///
  /// In en, this message translates to:
  /// **'Block new messages in this conversation? Existing messages will remain available.'**
  String get serviceChatBlockConfirm;

  /// No description provided for @serviceChatReport.
  ///
  /// In en, this message translates to:
  /// **'Report conversation'**
  String get serviceChatReport;

  /// No description provided for @serviceChatReportReason.
  ///
  /// In en, this message translates to:
  /// **'Reason (optional)'**
  String get serviceChatReportReason;

  /// No description provided for @serviceChatOlder.
  ///
  /// In en, this message translates to:
  /// **'Load older messages'**
  String get serviceChatOlder;

  /// No description provided for @serviceChatError.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t complete that action. Please try again.'**
  String get serviceChatError;

  /// No description provided for @serviceChatFileLimit.
  ///
  /// In en, this message translates to:
  /// **'Choose up to 4 files, 8 MB total.'**
  String get serviceChatFileLimit;

  /// No description provided for @serviceChatEnquiriesStat.
  ///
  /// In en, this message translates to:
  /// **'New enquiries'**
  String get serviceChatEnquiriesStat;

  /// No description provided for @serviceChatConversationsStat.
  ///
  /// In en, this message translates to:
  /// **'Customer-initiated conversations'**
  String get serviceChatConversationsStat;

  /// No description provided for @serviceChatClientsStat.
  ///
  /// In en, this message translates to:
  /// **'Client conversations'**
  String get serviceChatClientsStat;

  /// No description provided for @servicesDiscardEdits.
  ///
  /// In en, this message translates to:
  /// **'Discard unsaved profile changes?'**
  String get servicesDiscardEdits;

  /// No description provided for @servicesVatNumber.
  ///
  /// In en, this message translates to:
  /// **'VAT registration number'**
  String get servicesVatNumber;

  /// No description provided for @servicesMembership.
  ///
  /// In en, this message translates to:
  /// **'Professional membership'**
  String get servicesMembership;

  /// No description provided for @servicesRegistrationAuthority.
  ///
  /// In en, this message translates to:
  /// **'Registration authority'**
  String get servicesRegistrationAuthority;

  /// No description provided for @servicesLicenceNumber.
  ///
  /// In en, this message translates to:
  /// **'Licence number'**
  String get servicesLicenceNumber;

  /// No description provided for @servicesInsurance.
  ///
  /// In en, this message translates to:
  /// **'Professional insurance'**
  String get servicesInsurance;

  /// No description provided for @servicesPublishProfessional.
  ///
  /// In en, this message translates to:
  /// **'Submit the additional professional summary for public display'**
  String get servicesPublishProfessional;

  /// No description provided for @servicesAddDocument.
  ///
  /// In en, this message translates to:
  /// **'Add professional document'**
  String get servicesAddDocument;

  /// No description provided for @servicesPrivateDocuments.
  ///
  /// In en, this message translates to:
  /// **'Keep original documents private. Only approved public summaries are displayed.'**
  String get servicesPrivateDocuments;

  /// No description provided for @servicesDocumentName.
  ///
  /// In en, this message translates to:
  /// **'Document name'**
  String get servicesDocumentName;

  /// No description provided for @servicesDocumentIssuer.
  ///
  /// In en, this message translates to:
  /// **'Issuing organisation (optional)'**
  String get servicesDocumentIssuer;

  /// No description provided for @servicesDocumentNumber.
  ///
  /// In en, this message translates to:
  /// **'Registration or certificate number (private, optional)'**
  String get servicesDocumentNumber;

  /// No description provided for @servicesDocumentIssued.
  ///
  /// In en, this message translates to:
  /// **'Issue date (optional)'**
  String get servicesDocumentIssued;

  /// No description provided for @servicesDocumentExpires.
  ///
  /// In en, this message translates to:
  /// **'Expiry date (optional)'**
  String get servicesDocumentExpires;

  /// No description provided for @servicesDocumentFile.
  ///
  /// In en, this message translates to:
  /// **'Choose PDF or image (up to 3 MB)'**
  String get servicesDocumentFile;

  /// No description provided for @servicesDocumentPublishSummary.
  ///
  /// In en, this message translates to:
  /// **'Request publication of summary'**
  String get servicesDocumentPublishSummary;

  /// No description provided for @servicesDocumentPrivate.
  ///
  /// In en, this message translates to:
  /// **'Private'**
  String get servicesDocumentPrivate;

  /// No description provided for @servicesDocumentPending.
  ///
  /// In en, this message translates to:
  /// **'Pending moderation'**
  String get servicesDocumentPending;

  /// No description provided for @servicesDocumentPublished.
  ///
  /// In en, this message translates to:
  /// **'Published summary'**
  String get servicesDocumentPublished;

  /// No description provided for @servicesDocumentRejected.
  ///
  /// In en, this message translates to:
  /// **'Rejected'**
  String get servicesDocumentRejected;

  /// No description provided for @servicesDocumentPreview.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get servicesDocumentPreview;

  /// No description provided for @servicesDocumentApprove.
  ///
  /// In en, this message translates to:
  /// **'Approve summary'**
  String get servicesDocumentApprove;

  /// No description provided for @servicesDocumentReject.
  ///
  /// In en, this message translates to:
  /// **'Reject summary'**
  String get servicesDocumentReject;

  /// No description provided for @servicesDocumentError.
  ///
  /// In en, this message translates to:
  /// **'Could not process document. Check the format and size (3 MB), then retry.'**
  String get servicesDocumentError;

  /// No description provided for @servicesDocumentsHeading.
  ///
  /// In en, this message translates to:
  /// **'Professional documents'**
  String get servicesDocumentsHeading;

  /// No description provided for @servicesDocumentSelfReported.
  ///
  /// In en, this message translates to:
  /// **'Self-reported, not independently verified'**
  String get servicesDocumentSelfReported;

  /// No description provided for @servicesCategoryHeading.
  ///
  /// In en, this message translates to:
  /// **'Service categories'**
  String get servicesCategoryHeading;

  /// No description provided for @servicesMatchingProviders.
  ///
  /// In en, this message translates to:
  /// **'Matching providers'**
  String get servicesMatchingProviders;

  /// No description provided for @servicesAdvancedSearch.
  ///
  /// In en, this message translates to:
  /// **'Advanced search'**
  String get servicesAdvancedSearch;

  /// No description provided for @servicesUseAdvancedSearch.
  ///
  /// In en, this message translates to:
  /// **'Use advanced search'**
  String get servicesUseAdvancedSearch;

  /// No description provided for @servicesMobileNoProviders.
  ///
  /// In en, this message translates to:
  /// **'No matching providers found.'**
  String get servicesMobileNoProviders;

  /// No description provided for @servicesSortDistance.
  ///
  /// In en, this message translates to:
  /// **'Distance'**
  String get servicesSortDistance;

  /// No description provided for @servicesSortRating.
  ///
  /// In en, this message translates to:
  /// **'Rating'**
  String get servicesSortRating;

  /// No description provided for @serviceAdminManagement.
  ///
  /// In en, this message translates to:
  /// **'Services Management'**
  String get serviceAdminManagement;

  /// No description provided for @serviceAdminOverview.
  ///
  /// In en, this message translates to:
  /// **'Services Overview'**
  String get serviceAdminOverview;

  /// No description provided for @serviceAdminProviders.
  ///
  /// In en, this message translates to:
  /// **'Service Providers'**
  String get serviceAdminProviders;

  /// No description provided for @serviceAdminCategories.
  ///
  /// In en, this message translates to:
  /// **'Categories'**
  String get serviceAdminCategories;

  /// No description provided for @serviceAdminCatalogue.
  ///
  /// In en, this message translates to:
  /// **'Service Catalogue'**
  String get serviceAdminCatalogue;

  /// No description provided for @serviceAdminRequests.
  ///
  /// In en, this message translates to:
  /// **'Service Requests'**
  String get serviceAdminRequests;

  /// No description provided for @serviceAdminReviews.
  ///
  /// In en, this message translates to:
  /// **'Reviews & Moderation'**
  String get serviceAdminReviews;

  /// No description provided for @serviceAdminPlans.
  ///
  /// In en, this message translates to:
  /// **'Subscription Plans'**
  String get serviceAdminPlans;

  /// No description provided for @serviceAdminPlanFeatures.
  ///
  /// In en, this message translates to:
  /// **'Benefits for new subscriptions'**
  String get serviceAdminPlanFeatures;

  /// No description provided for @serviceAdminSubscriptions.
  ///
  /// In en, this message translates to:
  /// **'Subscriptions'**
  String get serviceAdminSubscriptions;

  /// No description provided for @serviceAdminFeatured.
  ///
  /// In en, this message translates to:
  /// **'Featured Listings'**
  String get serviceAdminFeatured;

  /// No description provided for @serviceAdminReports.
  ///
  /// In en, this message translates to:
  /// **'Reports & Complaints'**
  String get serviceAdminReports;

  /// No description provided for @serviceAdminProviderCount.
  ///
  /// In en, this message translates to:
  /// **'Registered providers'**
  String get serviceAdminProviderCount;

  /// No description provided for @serviceAdminPublishedCount.
  ///
  /// In en, this message translates to:
  /// **'Published profiles'**
  String get serviceAdminPublishedCount;

  /// No description provided for @serviceAdminSubscriptionCount.
  ///
  /// In en, this message translates to:
  /// **'Active Sandbox subscriptions'**
  String get serviceAdminSubscriptionCount;

  /// No description provided for @serviceAdminSuspendedCount.
  ///
  /// In en, this message translates to:
  /// **'Suspended listings'**
  String get serviceAdminSuspendedCount;

  /// No description provided for @serviceAdminRequestCount.
  ///
  /// In en, this message translates to:
  /// **'Open service requests'**
  String get serviceAdminRequestCount;

  /// No description provided for @serviceAdminReviewCount.
  ///
  /// In en, this message translates to:
  /// **'Reviews awaiting moderation'**
  String get serviceAdminReviewCount;

  /// No description provided for @serviceAdminCatalogueCount.
  ///
  /// In en, this message translates to:
  /// **'Active catalogue entries'**
  String get serviceAdminCatalogueCount;

  /// No description provided for @serviceAdminReportCount.
  ///
  /// In en, this message translates to:
  /// **'Open provider complaints'**
  String get serviceAdminReportCount;

  /// No description provided for @serviceAdminAll.
  ///
  /// In en, this message translates to:
  /// **'All statuses'**
  String get serviceAdminAll;

  /// No description provided for @serviceAdminPending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get serviceAdminPending;

  /// No description provided for @serviceAdminApproved.
  ///
  /// In en, this message translates to:
  /// **'Approved'**
  String get serviceAdminApproved;

  /// No description provided for @serviceAdminMerged.
  ///
  /// In en, this message translates to:
  /// **'Merged'**
  String get serviceAdminMerged;

  /// No description provided for @serviceAdminClarification.
  ///
  /// In en, this message translates to:
  /// **'Clarification requested'**
  String get serviceAdminClarification;

  /// No description provided for @serviceAdminReply.
  ///
  /// In en, this message translates to:
  /// **'Clarification reply'**
  String get serviceAdminReply;

  /// No description provided for @serviceAdminDraft.
  ///
  /// In en, this message translates to:
  /// **'Draft'**
  String get serviceAdminDraft;

  /// No description provided for @serviceAdminActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get serviceAdminActive;

  /// No description provided for @serviceAdminInactive.
  ///
  /// In en, this message translates to:
  /// **'Inactive'**
  String get serviceAdminInactive;

  /// No description provided for @serviceAdminResolved.
  ///
  /// In en, this message translates to:
  /// **'Resolved'**
  String get serviceAdminResolved;

  /// No description provided for @serviceAdminDismissed.
  ///
  /// In en, this message translates to:
  /// **'Dismissed'**
  String get serviceAdminDismissed;

  /// No description provided for @serviceAdminEmpty.
  ///
  /// In en, this message translates to:
  /// **'No records match this view.'**
  String get serviceAdminEmpty;

  /// No description provided for @serviceAdminSearchProvider.
  ///
  /// In en, this message translates to:
  /// **'Provider name or UID'**
  String get serviceAdminSearchProvider;

  /// No description provided for @serviceAdminSuspendListing.
  ///
  /// In en, this message translates to:
  /// **'Suspend listing'**
  String get serviceAdminSuspendListing;

  /// No description provided for @serviceAdminRestoreListing.
  ///
  /// In en, this message translates to:
  /// **'Restore listing'**
  String get serviceAdminRestoreListing;

  /// No description provided for @serviceAdminPauseSponsored.
  ///
  /// In en, this message translates to:
  /// **'Pause Sponsored placement'**
  String get serviceAdminPauseSponsored;

  /// No description provided for @serviceAdminRestoreSponsored.
  ///
  /// In en, this message translates to:
  /// **'Restore Sponsored placement'**
  String get serviceAdminRestoreSponsored;

  /// No description provided for @serviceAdminAuthorize.
  ///
  /// In en, this message translates to:
  /// **'Authorize regulated service'**
  String get serviceAdminAuthorize;

  /// No description provided for @serviceAdminRevoke.
  ///
  /// In en, this message translates to:
  /// **'Revoke service authorization'**
  String get serviceAdminRevoke;

  /// No description provided for @serviceAdminResolve.
  ///
  /// In en, this message translates to:
  /// **'Resolve complaint'**
  String get serviceAdminResolve;

  /// No description provided for @serviceAdminManageGrant.
  ///
  /// In en, this message translates to:
  /// **'Manage access grant'**
  String get serviceAdminManageGrant;

  /// No description provided for @serviceAdminRecordId.
  ///
  /// In en, this message translates to:
  /// **'Stable ID'**
  String get serviceAdminRecordId;

  /// No description provided for @serviceAdminParent.
  ///
  /// In en, this message translates to:
  /// **'Parent category ID'**
  String get serviceAdminParent;

  /// No description provided for @serviceAdminRoot.
  ///
  /// In en, this message translates to:
  /// **'Root category ID'**
  String get serviceAdminRoot;

  /// No description provided for @serviceAdminType.
  ///
  /// In en, this message translates to:
  /// **'Entry type'**
  String get serviceAdminType;

  /// No description provided for @serviceAdminOrder.
  ///
  /// In en, this message translates to:
  /// **'Display order'**
  String get serviceAdminOrder;

  /// No description provided for @serviceAdminIcon.
  ///
  /// In en, this message translates to:
  /// **'Category icon'**
  String get serviceAdminIcon;

  /// No description provided for @serviceAdminAliases.
  ///
  /// In en, this message translates to:
  /// **'Aliases (one per line)'**
  String get serviceAdminAliases;

  /// No description provided for @serviceAdminCodeSystem.
  ///
  /// In en, this message translates to:
  /// **'Qualification code system'**
  String get serviceAdminCodeSystem;

  /// No description provided for @serviceAdminLevel.
  ///
  /// In en, this message translates to:
  /// **'Qualification level'**
  String get serviceAdminLevel;

  /// No description provided for @serviceAdminAwarder.
  ///
  /// In en, this message translates to:
  /// **'Awarding organisation'**
  String get serviceAdminAwarder;

  /// No description provided for @serviceAdminChecked.
  ///
  /// In en, this message translates to:
  /// **'Source checked (YYYY-MM-DD)'**
  String get serviceAdminChecked;

  /// No description provided for @serviceAdminPolicy.
  ///
  /// In en, this message translates to:
  /// **'Professional activity policy'**
  String get serviceAdminPolicy;

  /// No description provided for @serviceAdminActivityDependent.
  ///
  /// In en, this message translates to:
  /// **'Depends on the activity'**
  String get serviceAdminActivityDependent;

  /// No description provided for @serviceAdminAdministrative.
  ///
  /// In en, this message translates to:
  /// **'Administrative assistance only'**
  String get serviceAdminAdministrative;

  /// No description provided for @serviceAdminRequired.
  ///
  /// In en, this message translates to:
  /// **'Authorization required'**
  String get serviceAdminRequired;

  /// No description provided for @serviceAdminReplacement.
  ///
  /// In en, this message translates to:
  /// **'Replacement service ID'**
  String get serviceAdminReplacement;

  /// No description provided for @serviceAdminNewCategory.
  ///
  /// In en, this message translates to:
  /// **'New category'**
  String get serviceAdminNewCategory;

  /// No description provided for @serviceAdminNewSubcategory.
  ///
  /// In en, this message translates to:
  /// **'New subcategory'**
  String get serviceAdminNewSubcategory;

  /// No description provided for @serviceAdminNewService.
  ///
  /// In en, this message translates to:
  /// **'New service'**
  String get serviceAdminNewService;

  /// No description provided for @serviceAdminMerge.
  ///
  /// In en, this message translates to:
  /// **'Merge into an existing entry'**
  String get serviceAdminMerge;

  /// No description provided for @serviceAdminReviewReports.
  ///
  /// In en, this message translates to:
  /// **'Review abuse reports'**
  String get serviceAdminReviewReports;

  /// No description provided for @serviceAdminComplaints.
  ///
  /// In en, this message translates to:
  /// **'Provider complaints'**
  String get serviceAdminComplaints;

  /// No description provided for @serviceAdminPhotos.
  ///
  /// In en, this message translates to:
  /// **'Review photos'**
  String get serviceAdminPhotos;

  /// No description provided for @serviceAdminPublishMedia.
  ///
  /// In en, this message translates to:
  /// **'Publish selected photos'**
  String get serviceAdminPublishMedia;

  /// No description provided for @serviceAdminEligible.
  ///
  /// In en, this message translates to:
  /// **'Listing entitlement active'**
  String get serviceAdminEligible;

  /// No description provided for @serviceAdminNotEligible.
  ///
  /// In en, this message translates to:
  /// **'No active listing entitlement'**
  String get serviceAdminNotEligible;

  /// No description provided for @serviceAdminReported.
  ///
  /// In en, this message translates to:
  /// **'Reported'**
  String get serviceAdminReported;

  /// No description provided for @serviceAdminCategory.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get serviceAdminCategory;

  /// No description provided for @serviceAdminSubcategory.
  ///
  /// In en, this message translates to:
  /// **'Subcategory'**
  String get serviceAdminSubcategory;

  /// No description provided for @serviceAdminCourse.
  ///
  /// In en, this message translates to:
  /// **'Course'**
  String get serviceAdminCourse;

  /// No description provided for @serviceAdminQualification.
  ///
  /// In en, this message translates to:
  /// **'Qualification'**
  String get serviceAdminQualification;

  /// No description provided for @serviceAdminAssessment.
  ///
  /// In en, this message translates to:
  /// **'Assessment'**
  String get serviceAdminAssessment;

  /// No description provided for @serviceAdminTest.
  ///
  /// In en, this message translates to:
  /// **'Test'**
  String get serviceAdminTest;

  /// No description provided for @serviceAdminCardApplication.
  ///
  /// In en, this message translates to:
  /// **'Card application assistance'**
  String get serviceAdminCardApplication;

  /// No description provided for @serviceAdminCardRenewal.
  ///
  /// In en, this message translates to:
  /// **'Card renewal assistance'**
  String get serviceAdminCardRenewal;

  /// No description provided for @serviceAdminFolder.
  ///
  /// In en, this message translates to:
  /// **'Folder'**
  String get serviceAdminFolder;

  /// No description provided for @serviceAdminAccounting.
  ///
  /// In en, this message translates to:
  /// **'Accounting'**
  String get serviceAdminAccounting;

  /// No description provided for @serviceAdminLegal.
  ///
  /// In en, this message translates to:
  /// **'Legal'**
  String get serviceAdminLegal;

  /// No description provided for @serviceAdminTraining.
  ///
  /// In en, this message translates to:
  /// **'Training'**
  String get serviceAdminTraining;

  /// No description provided for @serviceAdminConstruction.
  ///
  /// In en, this message translates to:
  /// **'Construction'**
  String get serviceAdminConstruction;

  /// No description provided for @serviceAdminBusiness.
  ///
  /// In en, this message translates to:
  /// **'Business'**
  String get serviceAdminBusiness;

  /// No description provided for @serviceAdminSafety.
  ///
  /// In en, this message translates to:
  /// **'Safety'**
  String get serviceAdminSafety;

  /// No description provided for @serviceBillingCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get serviceBillingCancelled;

  /// No description provided for @serviceBillingSandbox.
  ///
  /// In en, this message translates to:
  /// **'GoCardless Sandbox · internal testing · no real charges'**
  String get serviceBillingSandbox;

  /// No description provided for @servicesAwaitingMandate.
  ///
  /// In en, this message translates to:
  /// **'Waiting for Direct Debit confirmation. No need to enter your details again.'**
  String get servicesAwaitingMandate;

  /// No description provided for @servicesAwaitingPayment.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the first payment to be confirmed.'**
  String get servicesAwaitingPayment;

  /// No description provided for @serviceBillingIntro.
  ///
  /// In en, this message translates to:
  /// **'No payment is required to finish your profile.'**
  String get serviceBillingIntro;

  /// No description provided for @serviceBillingBasic.
  ///
  /// In en, this message translates to:
  /// **'Basic'**
  String get serviceBillingBasic;

  /// No description provided for @serviceBillingProfessional.
  ///
  /// In en, this message translates to:
  /// **'Professional'**
  String get serviceBillingProfessional;

  /// No description provided for @serviceBillingFeatured.
  ///
  /// In en, this message translates to:
  /// **'Featured'**
  String get serviceBillingFeatured;

  /// No description provided for @serviceBillingMonthly.
  ///
  /// In en, this message translates to:
  /// **'per month'**
  String get serviceBillingMonthly;

  /// No description provided for @serviceBillingNone.
  ///
  /// In en, this message translates to:
  /// **'No subscription'**
  String get serviceBillingNone;

  /// No description provided for @serviceBillingCurrent.
  ///
  /// In en, this message translates to:
  /// **'Current plan'**
  String get serviceBillingCurrent;

  /// No description provided for @serviceBillingNext.
  ///
  /// In en, this message translates to:
  /// **'Next plan'**
  String get serviceBillingNext;

  /// No description provided for @serviceBillingRenewal.
  ///
  /// In en, this message translates to:
  /// **'Next scheduled collection'**
  String get serviceBillingRenewal;

  /// No description provided for @serviceBillingUntil.
  ///
  /// In en, this message translates to:
  /// **'Access until'**
  String get serviceBillingUntil;

  /// No description provided for @serviceBillingEffective.
  ///
  /// In en, this message translates to:
  /// **'Effective date'**
  String get serviceBillingEffective;

  /// No description provided for @serviceBillingListing.
  ///
  /// In en, this message translates to:
  /// **'Directory listing and reviews'**
  String get serviceBillingListing;

  /// No description provided for @serviceBillingGallery.
  ///
  /// In en, this message translates to:
  /// **'Expanded profile and gallery'**
  String get serviceBillingGallery;

  /// No description provided for @serviceBillingSponsored.
  ///
  /// In en, this message translates to:
  /// **'Relevant Sponsored placement'**
  String get serviceBillingSponsored;

  /// No description provided for @serviceBillingStart.
  ///
  /// In en, this message translates to:
  /// **'Set up Direct Debit'**
  String get serviceBillingStart;

  /// No description provided for @serviceBillingResume.
  ///
  /// In en, this message translates to:
  /// **'Resume setup'**
  String get serviceBillingResume;

  /// No description provided for @serviceBillingOpen.
  ///
  /// In en, this message translates to:
  /// **'Open GoCardless'**
  String get serviceBillingOpen;

  /// No description provided for @serviceBillingChange.
  ///
  /// In en, this message translates to:
  /// **'Change next plan'**
  String get serviceBillingChange;

  /// No description provided for @serviceBillingTerms.
  ///
  /// In en, this message translates to:
  /// **'I agree to automatic monthly renewal. Use only test bank details.'**
  String get serviceBillingTerms;

  /// No description provided for @billingUpgrade.
  ///
  /// In en, this message translates to:
  /// **'Upgrade'**
  String get billingUpgrade;

  /// No description provided for @billingDowngrade.
  ///
  /// In en, this message translates to:
  /// **'Downgrade'**
  String get billingDowngrade;

  /// No description provided for @billingUndo.
  ///
  /// In en, this message translates to:
  /// **'Cancel plan change'**
  String get billingUndo;

  /// No description provided for @billingReactivate.
  ///
  /// In en, this message translates to:
  /// **'Reactivate subscription'**
  String get billingReactivate;

  /// No description provided for @billingDifference.
  ///
  /// In en, this message translates to:
  /// **'Additional charge'**
  String get billingDifference;

  /// No description provided for @serviceBillingCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel subscription'**
  String get serviceBillingCancel;

  /// No description provided for @serviceBillingChangeNote.
  ///
  /// In en, this message translates to:
  /// **'During the trial, benefits change immediately without changing the trial end. Paid upgrades start after confirmation of the difference. Downgrades start at renewal.'**
  String get serviceBillingChangeNote;

  /// No description provided for @serviceBillingCancelNote.
  ///
  /// In en, this message translates to:
  /// **'Already paid access remains until it expires. A payment already submitted to the bank may still settle.'**
  String get serviceBillingCancelNote;

  /// No description provided for @serviceBillingSync.
  ///
  /// In en, this message translates to:
  /// **'Check payment status'**
  String get serviceBillingSync;

  /// No description provided for @serviceBillingHistory.
  ///
  /// In en, this message translates to:
  /// **'Payment history'**
  String get serviceBillingHistory;

  /// No description provided for @serviceBillingGrant.
  ///
  /// In en, this message translates to:
  /// **'Time-limited access'**
  String get serviceBillingGrant;

  /// No description provided for @serviceBillingExpired.
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get serviceBillingExpired;

  /// No description provided for @serviceBillingPastDue.
  ///
  /// In en, this message translates to:
  /// **'Payment overdue'**
  String get serviceBillingPastDue;

  /// No description provided for @serviceBillingSuspended.
  ///
  /// In en, this message translates to:
  /// **'Suspended'**
  String get serviceBillingSuspended;

  /// No description provided for @serviceBillingSettled.
  ///
  /// In en, this message translates to:
  /// **'Confirmed'**
  String get serviceBillingSettled;

  /// No description provided for @serviceBillingFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed or reversed'**
  String get serviceBillingFailed;

  /// No description provided for @serviceBillingAdmin.
  ///
  /// In en, this message translates to:
  /// **'Services billing administration'**
  String get serviceBillingAdmin;

  /// No description provided for @serviceBillingPrice.
  ///
  /// In en, this message translates to:
  /// **'Publish price for new subscriptions'**
  String get serviceBillingPrice;

  /// No description provided for @serviceBillingPence.
  ///
  /// In en, this message translates to:
  /// **'Amount in pence (GBP)'**
  String get serviceBillingPence;

  /// No description provided for @serviceBillingProviderId.
  ///
  /// In en, this message translates to:
  /// **'Provider UID'**
  String get serviceBillingProviderId;

  /// No description provided for @serviceBillingComplimentary.
  ///
  /// In en, this message translates to:
  /// **'Complimentary'**
  String get serviceBillingComplimentary;

  /// No description provided for @serviceBillingPromotion.
  ///
  /// In en, this message translates to:
  /// **'Promotional'**
  String get serviceBillingPromotion;

  /// No description provided for @serviceBillingTesting.
  ///
  /// In en, this message translates to:
  /// **'Test access'**
  String get serviceBillingTesting;

  /// No description provided for @serviceBillingGrantAction.
  ///
  /// In en, this message translates to:
  /// **'Grant access'**
  String get serviceBillingGrantAction;

  /// No description provided for @serviceBillingRevoke.
  ///
  /// In en, this message translates to:
  /// **'Revoke grant'**
  String get serviceBillingRevoke;

  /// No description provided for @serviceBillingSuspend.
  ///
  /// In en, this message translates to:
  /// **'Suspend entitlements'**
  String get serviceBillingSuspend;

  /// No description provided for @serviceBillingRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore entitlements'**
  String get serviceBillingRestore;

  /// No description provided for @serviceBillingStartDate.
  ///
  /// In en, this message translates to:
  /// **'Start (UTC, YYYY-MM-DD)'**
  String get serviceBillingStartDate;

  /// No description provided for @serviceBillingEndDate.
  ///
  /// In en, this message translates to:
  /// **'Expiry (UTC, YYYY-MM-DD)'**
  String get serviceBillingEndDate;

  /// No description provided for @serviceBillingError.
  ///
  /// In en, this message translates to:
  /// **'Billing could not be updated. Refresh and try again.'**
  String get serviceBillingError;

  /// No description provided for @serviceBillingUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Preparing your profile is free. A plan preference does not activate a subscription.'**
  String get serviceBillingUnavailable;

  /// No description provided for @serviceBillingChangeBlocked.
  ///
  /// In en, this message translates to:
  /// **'The next payment is too close, already created, or the subscription changed. Refresh billing before trying again.'**
  String get serviceBillingChangeBlocked;

  /// No description provided for @serviceReviewWrite.
  ///
  /// In en, this message translates to:
  /// **'Write a review'**
  String get serviceReviewWrite;

  /// No description provided for @serviceReviewEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit your review'**
  String get serviceReviewEdit;

  /// No description provided for @serviceReviewService.
  ///
  /// In en, this message translates to:
  /// **'Service received'**
  String get serviceReviewService;

  /// No description provided for @serviceReviewRating.
  ///
  /// In en, this message translates to:
  /// **'Rating'**
  String get serviceReviewRating;

  /// No description provided for @serviceReviewDuplicate.
  ///
  /// In en, this message translates to:
  /// **'This account or text already has a review for this provider.'**
  String get serviceReviewDuplicate;

  /// No description provided for @serviceReviewRestricted.
  ///
  /// In en, this message translates to:
  /// **'Only customers can review a listed provider. You cannot review your own or a linked account.'**
  String get serviceReviewRestricted;

  /// No description provided for @serviceReviewInvalid.
  ///
  /// In en, this message translates to:
  /// **'Check the service is still offered, your rating and the review (15–1200 characters).'**
  String get serviceReviewInvalid;

  /// No description provided for @serviceReviewConflict.
  ///
  /// In en, this message translates to:
  /// **'This review changed. Refresh and retry.'**
  String get serviceReviewConflict;

  /// No description provided for @serviceReviewQuota.
  ///
  /// In en, this message translates to:
  /// **'Daily review limit reached.'**
  String get serviceReviewQuota;

  /// No description provided for @serviceReviewText.
  ///
  /// In en, this message translates to:
  /// **'Written review'**
  String get serviceReviewText;

  /// No description provided for @serviceReviewConfirm.
  ///
  /// In en, this message translates to:
  /// **'I received this service and this review reflects my own experience.'**
  String get serviceReviewConfirm;

  /// No description provided for @serviceReviewIncentive.
  ///
  /// In en, this message translates to:
  /// **'I was not paid, rewarded or offered a benefit for this review.'**
  String get serviceReviewIncentive;

  /// No description provided for @serviceReviewPolicy.
  ///
  /// In en, this message translates to:
  /// **'Reviews must be genuine and relevant. Fake or incentivised reviews and private information are not allowed. STROYKA has not verified the service transaction. Positive and negative reviews follow the same rules.'**
  String get serviceReviewPolicy;

  /// No description provided for @serviceReviewPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Do not include addresses, account details or confidential documents.'**
  String get serviceReviewPrivacy;

  /// No description provided for @serviceReviewRespond.
  ///
  /// In en, this message translates to:
  /// **'Respond to review'**
  String get serviceReviewRespond;

  /// No description provided for @serviceReviewResponse.
  ///
  /// In en, this message translates to:
  /// **'Provider response'**
  String get serviceReviewResponse;

  /// No description provided for @serviceReviewClarify.
  ///
  /// In en, this message translates to:
  /// **'Clarification requested'**
  String get serviceReviewClarify;

  /// No description provided for @serviceReviewClarifyAction.
  ///
  /// In en, this message translates to:
  /// **'Request clarification'**
  String get serviceReviewClarifyAction;

  /// No description provided for @serviceReviewRemoved.
  ///
  /// In en, this message translates to:
  /// **'Removed'**
  String get serviceReviewRemoved;

  /// No description provided for @serviceReviewReviewReport.
  ///
  /// In en, this message translates to:
  /// **'Report review'**
  String get serviceReviewReviewReport;

  /// No description provided for @serviceReviewResponseReport.
  ///
  /// In en, this message translates to:
  /// **'Report response'**
  String get serviceReviewResponseReport;

  /// No description provided for @serviceReviewFake.
  ///
  /// In en, this message translates to:
  /// **'Suspected fake content'**
  String get serviceReviewFake;

  /// No description provided for @serviceReviewReward.
  ///
  /// In en, this message translates to:
  /// **'Incentivised content'**
  String get serviceReviewReward;

  /// No description provided for @serviceReviewPrivate.
  ///
  /// In en, this message translates to:
  /// **'Private information'**
  String get serviceReviewPrivate;

  /// No description provided for @serviceReviewAbuse.
  ///
  /// In en, this message translates to:
  /// **'Abuse or inappropriate content'**
  String get serviceReviewAbuse;

  /// No description provided for @serviceReviewUnrelated.
  ///
  /// In en, this message translates to:
  /// **'Unrelated to the service'**
  String get serviceReviewUnrelated;

  /// No description provided for @serviceReviewOther.
  ///
  /// In en, this message translates to:
  /// **'Other policy issue'**
  String get serviceReviewOther;

  /// No description provided for @serviceReviewModeration.
  ///
  /// In en, this message translates to:
  /// **'Services review moderation'**
  String get serviceReviewModeration;

  /// No description provided for @serviceReviewEmptyQueue.
  ///
  /// In en, this message translates to:
  /// **'No cases awaiting moderation'**
  String get serviceReviewEmptyQueue;

  /// No description provided for @serviceReviewDismiss.
  ///
  /// In en, this message translates to:
  /// **'Dismiss report'**
  String get serviceReviewDismiss;

  /// No description provided for @serviceReviewStale.
  ///
  /// In en, this message translates to:
  /// **'The reported version is no longer public.'**
  String get serviceReviewStale;

  /// No description provided for @serviceReviewSent.
  ///
  /// In en, this message translates to:
  /// **'Review sent to the provider'**
  String get serviceReviewSent;

  /// No description provided for @serviceReviewSubmitted.
  ///
  /// In en, this message translates to:
  /// **'Submitted for moderation'**
  String get serviceReviewSubmitted;

  /// No description provided for @serviceReviewReviewError.
  ///
  /// In en, this message translates to:
  /// **'Could not complete the review action. Check your account and try again.'**
  String get serviceReviewReviewError;

  /// No description provided for @serviceReviewStats.
  ///
  /// In en, this message translates to:
  /// **'Profile statistics'**
  String get serviceReviewStats;

  /// No description provided for @serviceReviewWeek.
  ///
  /// In en, this message translates to:
  /// **'Last 7 days'**
  String get serviceReviewWeek;

  /// No description provided for @serviceReviewMonth.
  ///
  /// In en, this message translates to:
  /// **'Last 30 days'**
  String get serviceReviewMonth;

  /// No description provided for @serviceReviewAllTime.
  ///
  /// In en, this message translates to:
  /// **'All time'**
  String get serviceReviewAllTime;

  /// No description provided for @serviceReviewViews.
  ///
  /// In en, this message translates to:
  /// **'Profile views'**
  String get serviceReviewViews;

  /// No description provided for @serviceReviewCalls.
  ///
  /// In en, this message translates to:
  /// **'Call link taps'**
  String get serviceReviewCalls;

  /// No description provided for @serviceReviewEmails.
  ///
  /// In en, this message translates to:
  /// **'Email link taps'**
  String get serviceReviewEmails;

  /// No description provided for @serviceReviewWebsites.
  ///
  /// In en, this message translates to:
  /// **'Website link taps'**
  String get serviceReviewWebsites;

  /// No description provided for @serviceReviewStatsNote.
  ///
  /// In en, this message translates to:
  /// **'Link taps do not indicate completed calls, delivered emails or sales.'**
  String get serviceReviewStatsNote;

  /// No description provided for @serviceReviewContinueReview.
  ///
  /// In en, this message translates to:
  /// **'Open review'**
  String get serviceReviewContinueReview;

  /// No description provided for @serviceReviewRelated.
  ///
  /// In en, this message translates to:
  /// **'You cannot review a provider linked to your account.'**
  String get serviceReviewRelated;

  /// No description provided for @serviceReviewSecureEmail.
  ///
  /// In en, this message translates to:
  /// **'Verify your sign-in email to submit a review.'**
  String get serviceReviewSecureEmail;

  /// No description provided for @serviceReviewPublish.
  ///
  /// In en, this message translates to:
  /// **'Publish'**
  String get serviceReviewPublish;

  /// No description provided for @serviceReviewReject.
  ///
  /// In en, this message translates to:
  /// **'Reject'**
  String get serviceReviewReject;

  /// No description provided for @serviceReviewReason.
  ///
  /// In en, this message translates to:
  /// **'Reason'**
  String get serviceReviewReason;

  /// No description provided for @serviceReviewCustomer.
  ///
  /// In en, this message translates to:
  /// **'Customer review'**
  String get serviceReviewCustomer;

  /// No description provided for @servicesDirectory.
  ///
  /// In en, this message translates to:
  /// **'Services'**
  String get servicesDirectory;

  /// No description provided for @servicesDirectorySearch.
  ///
  /// In en, this message translates to:
  /// **'Search services, codes or provider names'**
  String get servicesDirectorySearch;

  /// No description provided for @servicesDirectoryLocal.
  ///
  /// In en, this message translates to:
  /// **'In person'**
  String get servicesDirectoryLocal;

  /// No description provided for @servicesDirectoryOnline.
  ///
  /// In en, this message translates to:
  /// **'Online across the UK'**
  String get servicesDirectoryOnline;

  /// No description provided for @servicesDirectoryLocation.
  ///
  /// In en, this message translates to:
  /// **'Town, city or UK postcode'**
  String get servicesDirectoryLocation;

  /// No description provided for @servicesDirectoryFindPlace.
  ///
  /// In en, this message translates to:
  /// **'Find location'**
  String get servicesDirectoryFindPlace;

  /// No description provided for @servicesDirectoryChoosePlace.
  ///
  /// In en, this message translates to:
  /// **'Choose a location'**
  String get servicesDirectoryChoosePlace;

  /// No description provided for @servicesDirectoryCurrent.
  ///
  /// In en, this message translates to:
  /// **'Use current location'**
  String get servicesDirectoryCurrent;

  /// No description provided for @servicesDirectoryCurrentDenied.
  ///
  /// In en, this message translates to:
  /// **'Location is unavailable. Enter a town or postcode.'**
  String get servicesDirectoryCurrentDenied;

  /// No description provided for @servicesDirectoryNoPlace.
  ///
  /// In en, this message translates to:
  /// **'No matching location. Try a nearby town or postcode.'**
  String get servicesDirectoryNoPlace;

  /// No description provided for @servicesDirectoryLocationFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not look up this location. Try again.'**
  String get servicesDirectoryLocationFailed;

  /// No description provided for @servicesDirectoryRadius.
  ///
  /// In en, this message translates to:
  /// **'Radius'**
  String get servicesDirectoryRadius;

  /// No description provided for @servicesDirectoryMiles.
  ///
  /// In en, this message translates to:
  /// **'mi'**
  String get servicesDirectoryMiles;

  /// No description provided for @servicesDirectoryDistance.
  ///
  /// In en, this message translates to:
  /// **'Approximate straight-line distance'**
  String get servicesDirectoryDistance;

  /// No description provided for @servicesDirectoryFind.
  ///
  /// In en, this message translates to:
  /// **'Find providers'**
  String get servicesDirectoryFind;

  /// No description provided for @servicesDirectoryClasses.
  ///
  /// In en, this message translates to:
  /// **'Browse categories'**
  String get servicesDirectoryClasses;

  /// No description provided for @servicesDirectoryAll.
  ///
  /// In en, this message translates to:
  /// **'All services'**
  String get servicesDirectoryAll;

  /// No description provided for @servicesDirectoryLanguage.
  ///
  /// In en, this message translates to:
  /// **'Spoken language'**
  String get servicesDirectoryLanguage;

  /// No description provided for @servicesDirectoryNoResults.
  ///
  /// In en, this message translates to:
  /// **'No matching providers'**
  String get servicesDirectoryNoResults;

  /// No description provided for @servicesDirectoryRefine.
  ///
  /// In en, this message translates to:
  /// **'Too many matches. Choose a service, narrow the radius or enter a more specific search.'**
  String get servicesDirectoryRefine;

  /// No description provided for @servicesDirectoryError.
  ///
  /// In en, this message translates to:
  /// **'Could not load Services. Try again.'**
  String get servicesDirectoryError;

  /// No description provided for @servicesDirectorySponsored.
  ///
  /// In en, this message translates to:
  /// **'Sponsored'**
  String get servicesDirectorySponsored;

  /// No description provided for @servicesDirectoryCall.
  ///
  /// In en, this message translates to:
  /// **'Call'**
  String get servicesDirectoryCall;

  /// No description provided for @servicesDirectoryEmail.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get servicesDirectoryEmail;

  /// No description provided for @servicesDirectoryWebsite.
  ///
  /// In en, this message translates to:
  /// **'Visit website'**
  String get servicesDirectoryWebsite;

  /// No description provided for @servicesDirectoryContactError.
  ///
  /// In en, this message translates to:
  /// **'Could not open this contact action.'**
  String get servicesDirectoryContactError;

  /// No description provided for @servicesDirectoryReport.
  ///
  /// In en, this message translates to:
  /// **'Report provider'**
  String get servicesDirectoryReport;

  /// No description provided for @servicesDirectoryMisleading.
  ///
  /// In en, this message translates to:
  /// **'Misleading information'**
  String get servicesDirectoryMisleading;

  /// No description provided for @servicesDirectoryContacts.
  ///
  /// In en, this message translates to:
  /// **'Incorrect contacts'**
  String get servicesDirectoryContacts;

  /// No description provided for @servicesDirectoryContent.
  ///
  /// In en, this message translates to:
  /// **'Inappropriate content'**
  String get servicesDirectoryContent;

  /// No description provided for @servicesDirectoryClaims.
  ///
  /// In en, this message translates to:
  /// **'False service claims'**
  String get servicesDirectoryClaims;

  /// No description provided for @servicesDirectoryFraud.
  ///
  /// In en, this message translates to:
  /// **'Suspected fraud'**
  String get servicesDirectoryFraud;

  /// No description provided for @servicesDirectoryNote.
  ///
  /// In en, this message translates to:
  /// **'Details (optional)'**
  String get servicesDirectoryNote;

  /// No description provided for @servicesDirectorySend.
  ///
  /// In en, this message translates to:
  /// **'Send report'**
  String get servicesDirectorySend;

  /// No description provided for @servicesDirectoryReported.
  ///
  /// In en, this message translates to:
  /// **'Report submitted'**
  String get servicesDirectoryReported;

  /// No description provided for @servicesDirectoryReportFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not submit this report.'**
  String get servicesDirectoryReportFailed;

  /// No description provided for @servicesCompanyLookup.
  ///
  /// In en, this message translates to:
  /// **'Search Companies House'**
  String get servicesCompanyLookup;

  /// No description provided for @servicesHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get servicesHome;

  /// No description provided for @servicesReviews.
  ///
  /// In en, this message translates to:
  /// **'Reviews'**
  String get servicesReviews;

  /// No description provided for @servicesSignOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get servicesSignOut;

  /// No description provided for @servicesDelivery.
  ///
  /// In en, this message translates to:
  /// **'Service delivery'**
  String get servicesDelivery;

  /// No description provided for @servicesViewPublic.
  ///
  /// In en, this message translates to:
  /// **'View public profile'**
  String get servicesViewPublic;

  /// No description provided for @servicesRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove service'**
  String get servicesRemove;

  /// No description provided for @servicesClear.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get servicesClear;

  /// No description provided for @servicesCredentials.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email and a password of at least six characters.'**
  String get servicesCredentials;

  /// No description provided for @servicesSeparateAccount.
  ///
  /// In en, this message translates to:
  /// **'Use a separate account for Services.'**
  String get servicesSeparateAccount;

  /// No description provided for @servicesCouldNotSave.
  ///
  /// In en, this message translates to:
  /// **'Could not save. Try again.'**
  String get servicesCouldNotSave;

  /// No description provided for @servicesProviderType.
  ///
  /// In en, this message translates to:
  /// **'Provider type'**
  String get servicesProviderType;

  /// No description provided for @servicesIndividual.
  ///
  /// In en, this message translates to:
  /// **'Individual specialist'**
  String get servicesIndividual;

  /// No description provided for @servicesAdviser.
  ///
  /// In en, this message translates to:
  /// **'Independent adviser'**
  String get servicesAdviser;

  /// No description provided for @servicesAssistant.
  ///
  /// In en, this message translates to:
  /// **'Administrative assistant'**
  String get servicesAssistant;

  /// No description provided for @servicesSelfEmployed.
  ///
  /// In en, this message translates to:
  /// **'Self-employed'**
  String get servicesSelfEmployed;

  /// No description provided for @servicesSoleTrader.
  ///
  /// In en, this message translates to:
  /// **'Sole trader'**
  String get servicesSoleTrader;

  /// No description provided for @servicesCompany.
  ///
  /// In en, this message translates to:
  /// **'Limited company'**
  String get servicesCompany;

  /// No description provided for @servicesTraining.
  ///
  /// In en, this message translates to:
  /// **'Training organisation'**
  String get servicesTraining;

  /// No description provided for @servicesOther.
  ///
  /// In en, this message translates to:
  /// **'Other structure'**
  String get servicesOther;

  /// No description provided for @servicesSelect.
  ///
  /// In en, this message translates to:
  /// **'Select services'**
  String get servicesSelect;

  /// No description provided for @servicesSearch.
  ///
  /// In en, this message translates to:
  /// **'Search services, aliases or codes'**
  String get servicesSearch;

  /// No description provided for @servicesSelected.
  ///
  /// In en, this message translates to:
  /// **'View selected services'**
  String get servicesSelected;

  /// No description provided for @servicesKeepSelecting.
  ///
  /// In en, this message translates to:
  /// **'Continue selecting'**
  String get servicesKeepSelecting;

  /// No description provided for @servicesMissing.
  ///
  /// In en, this message translates to:
  /// **'Can\'t find your service?'**
  String get servicesMissing;

  /// No description provided for @servicesCode.
  ///
  /// In en, this message translates to:
  /// **'Qualification code (optional)'**
  String get servicesCode;

  /// No description provided for @servicesSource.
  ///
  /// In en, this message translates to:
  /// **'Official source URL (optional)'**
  String get servicesSource;

  /// No description provided for @servicesExplanation.
  ///
  /// In en, this message translates to:
  /// **'Explanation (optional)'**
  String get servicesExplanation;

  /// No description provided for @servicesServiceName.
  ///
  /// In en, this message translates to:
  /// **'Service name'**
  String get servicesServiceName;

  /// No description provided for @servicesSuggestCategory.
  ///
  /// In en, this message translates to:
  /// **'Suggested category'**
  String get servicesSuggestCategory;

  /// No description provided for @servicesPublicName.
  ///
  /// In en, this message translates to:
  /// **'Individual or business name'**
  String get servicesPublicName;

  /// No description provided for @servicesProfessional.
  ///
  /// In en, this message translates to:
  /// **'Professional information (optional)'**
  String get servicesProfessional;

  /// No description provided for @servicesCompanyNumber.
  ///
  /// In en, this message translates to:
  /// **'Companies House number (optional)'**
  String get servicesCompanyNumber;

  /// No description provided for @servicesLanguages.
  ///
  /// In en, this message translates to:
  /// **'Spoken languages'**
  String get servicesLanguages;

  /// No description provided for @servicesOnline.
  ///
  /// In en, this message translates to:
  /// **'Online services'**
  String get servicesOnline;

  /// No description provided for @servicesInPerson.
  ///
  /// In en, this message translates to:
  /// **'In-person services'**
  String get servicesInPerson;

  /// No description provided for @servicesPrivateAddress.
  ///
  /// In en, this message translates to:
  /// **'Private street address (optional)'**
  String get servicesPrivateAddress;

  /// No description provided for @servicesPrivatePostcode.
  ///
  /// In en, this message translates to:
  /// **'Private postcode (optional)'**
  String get servicesPrivatePostcode;

  /// No description provided for @servicesBusinessEmail.
  ///
  /// In en, this message translates to:
  /// **'Business email'**
  String get servicesBusinessEmail;

  /// No description provided for @servicesWebsite.
  ///
  /// In en, this message translates to:
  /// **'Website'**
  String get servicesWebsite;

  /// No description provided for @servicesTelephone.
  ///
  /// In en, this message translates to:
  /// **'Telephone'**
  String get servicesTelephone;

  /// No description provided for @servicesShowTelephone.
  ///
  /// In en, this message translates to:
  /// **'Show telephone publicly'**
  String get servicesShowTelephone;

  /// No description provided for @servicesShowEmail.
  ///
  /// In en, this message translates to:
  /// **'Show business email publicly'**
  String get servicesShowEmail;

  /// No description provided for @servicesShowWebsite.
  ///
  /// In en, this message translates to:
  /// **'Show website publicly'**
  String get servicesShowWebsite;

  /// No description provided for @servicesReview.
  ///
  /// In en, this message translates to:
  /// **'Review public profile'**
  String get servicesReview;

  /// No description provided for @servicesSubscription.
  ///
  /// In en, this message translates to:
  /// **'Subscription'**
  String get servicesSubscription;

  /// No description provided for @servicesNoPayment.
  ///
  /// In en, this message translates to:
  /// **'Billing setup is pending. No payment is taken and no subscription is activated.'**
  String get servicesNoPayment;

  /// No description provided for @servicesDashboard.
  ///
  /// In en, this message translates to:
  /// **'Provider dashboard'**
  String get servicesDashboard;

  /// No description provided for @servicesReviewsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No service reviews yet.'**
  String get servicesReviewsEmpty;

  /// No description provided for @servicesManageServices.
  ///
  /// In en, this message translates to:
  /// **'Manage services'**
  String get servicesManageServices;

  /// No description provided for @servicesEditContacts.
  ///
  /// In en, this message translates to:
  /// **'Edit contacts'**
  String get servicesEditContacts;

  /// No description provided for @servicesEditLocation.
  ///
  /// In en, this message translates to:
  /// **'Edit location'**
  String get servicesEditLocation;

  /// No description provided for @servicesVisibility.
  ///
  /// In en, this message translates to:
  /// **'Profile visibility'**
  String get servicesVisibility;

  /// No description provided for @servicesShowListing.
  ///
  /// In en, this message translates to:
  /// **'Show profile'**
  String get servicesShowListing;

  /// No description provided for @servicesHide.
  ///
  /// In en, this message translates to:
  /// **'Hide profile'**
  String get servicesHide;

  /// No description provided for @servicesHidden.
  ///
  /// In en, this message translates to:
  /// **'Not public'**
  String get servicesHidden;

  /// No description provided for @servicesPublished.
  ///
  /// In en, this message translates to:
  /// **'Published'**
  String get servicesPublished;

  /// No description provided for @servicesGallery.
  ///
  /// In en, this message translates to:
  /// **'Service photos'**
  String get servicesGallery;

  /// No description provided for @servicesLogo.
  ///
  /// In en, this message translates to:
  /// **'Add or replace logo'**
  String get servicesLogo;

  /// No description provided for @servicesCover.
  ///
  /// In en, this message translates to:
  /// **'Add or replace cover'**
  String get servicesCover;

  /// No description provided for @servicesAddPhoto.
  ///
  /// In en, this message translates to:
  /// **'Add photo'**
  String get servicesAddPhoto;

  /// No description provided for @servicesPhotoFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save this photo.'**
  String get servicesPhotoFailed;

  /// No description provided for @servicesNoMatches.
  ///
  /// In en, this message translates to:
  /// **'No matching services.'**
  String get servicesNoMatches;

  /// No description provided for @servicesMore.
  ///
  /// In en, this message translates to:
  /// **'Load more'**
  String get servicesMore;

  /// No description provided for @servicesRequired.
  ///
  /// In en, this message translates to:
  /// **'Complete the indicated fields.'**
  String get servicesRequired;

  /// No description provided for @servicesPublicContacts.
  ///
  /// In en, this message translates to:
  /// **'Public contacts'**
  String get servicesPublicContacts;

  /// No description provided for @servicesEnablePublicContact.
  ///
  /// In en, this message translates to:
  /// **'To submit your listing, enable visibility for at least one valid phone number, business email or HTTPS website.'**
  String get servicesEnablePublicContact;

  /// No description provided for @servicesInvalidPublicContact.
  ///
  /// In en, this message translates to:
  /// **'Correct this public contact'**
  String get servicesInvalidPublicContact;

  /// No description provided for @servicesProposalSubmitted.
  ///
  /// In en, this message translates to:
  /// **'Request submitted for review.'**
  String get servicesProposalSubmitted;

  /// No description provided for @servicesProposalSendFailed.
  ///
  /// In en, this message translates to:
  /// **'The request could not be sent. Check your connection and try again.'**
  String get servicesProposalSendFailed;

  /// No description provided for @servicesVerify.
  ///
  /// In en, this message translates to:
  /// **'Verify your sign-in email before submitting your public listing.'**
  String get servicesVerify;

  /// No description provided for @servicesTermsTitle.
  ///
  /// In en, this message translates to:
  /// **'Terms & Conditions'**
  String get servicesTermsTitle;

  /// No description provided for @servicesAcceptTerms.
  ///
  /// In en, this message translates to:
  /// **'I agree to the Terms & Conditions.'**
  String get servicesAcceptTerms;

  /// No description provided for @servicesSelectPlan.
  ///
  /// In en, this message translates to:
  /// **'Select plan'**
  String get servicesSelectPlan;

  /// No description provided for @servicesPreferredPlan.
  ///
  /// In en, this message translates to:
  /// **'Preferred plan'**
  String get servicesPreferredPlan;

  /// No description provided for @servicesSendVerification.
  ///
  /// In en, this message translates to:
  /// **'Send verification email'**
  String get servicesSendVerification;

  /// No description provided for @servicesVerificationSent.
  ///
  /// In en, this message translates to:
  /// **'Verification email sent.'**
  String get servicesVerificationSent;

  /// No description provided for @servicesDraftSaved.
  ///
  /// In en, this message translates to:
  /// **'Draft saved'**
  String get servicesDraftSaved;

  /// No description provided for @servicesDraftConflict.
  ///
  /// In en, this message translates to:
  /// **'This profile changed elsewhere. Reload before saving again.'**
  String get servicesDraftConflict;

  /// No description provided for @servicesContinueAccount.
  ///
  /// In en, this message translates to:
  /// **'Continue Services registration'**
  String get servicesContinueAccount;

  /// No description provided for @servicesPrivatePhotos.
  ///
  /// In en, this message translates to:
  /// **'Saved gallery photos appear on your published profile if your plan includes a gallery. Do not upload private documents here.'**
  String get servicesPrivatePhotos;

  /// No description provided for @serviceCatalogue.
  ///
  /// In en, this message translates to:
  /// **'Service catalogue'**
  String get serviceCatalogue;

  /// No description provided for @serviceCatalogueProposal.
  ///
  /// In en, this message translates to:
  /// **'Suggest a service'**
  String get serviceCatalogueProposal;

  /// No description provided for @serviceCataloguePending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get serviceCataloguePending;

  /// No description provided for @serviceCatalogueApproved.
  ///
  /// In en, this message translates to:
  /// **'Approved'**
  String get serviceCatalogueApproved;

  /// No description provided for @serviceCatalogueMerged.
  ///
  /// In en, this message translates to:
  /// **'Merged'**
  String get serviceCatalogueMerged;

  /// No description provided for @serviceCatalogueRejected.
  ///
  /// In en, this message translates to:
  /// **'Rejected'**
  String get serviceCatalogueRejected;

  /// No description provided for @serviceProviderRole.
  ///
  /// In en, this message translates to:
  /// **'Service Provider'**
  String get serviceProviderRole;

  /// No description provided for @serviceProviderUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Services is not available for this account yet.'**
  String get serviceProviderUnavailable;

  /// No description provided for @vacancyAiFill.
  ///
  /// In en, this message translates to:
  /// **'Fill with AI'**
  String get vacancyAiFill;

  /// No description provided for @vacancyAiAdd.
  ///
  /// In en, this message translates to:
  /// **'Add details with AI'**
  String get vacancyAiAdd;

  /// No description provided for @vacancyAiPrompt.
  ///
  /// In en, this message translates to:
  /// **'Describe your vacancy in your own words.'**
  String get vacancyAiPrompt;

  /// No description provided for @vacancyAiStart.
  ///
  /// In en, this message translates to:
  /// **'Start recording'**
  String get vacancyAiStart;

  /// No description provided for @vacancyAiStop.
  ///
  /// In en, this message translates to:
  /// **'Stop recording'**
  String get vacancyAiStop;

  /// No description provided for @vacancyAiCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get vacancyAiCancel;

  /// No description provided for @vacancyAiRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry form filling'**
  String get vacancyAiRetry;

  /// No description provided for @vacancyAiRecording.
  ///
  /// In en, this message translates to:
  /// **'Recording…'**
  String get vacancyAiRecording;

  /// No description provided for @vacancyAiRecordingLimit.
  ///
  /// In en, this message translates to:
  /// **'Recording limit: {time}'**
  String vacancyAiRecordingLimit(String time);

  /// No description provided for @vacancyAiTranscribing.
  ///
  /// In en, this message translates to:
  /// **'Transcribing recording…'**
  String get vacancyAiTranscribing;

  /// No description provided for @vacancyAiProcessing.
  ///
  /// In en, this message translates to:
  /// **'Processing vacancy…'**
  String get vacancyAiProcessing;

  /// No description provided for @vacancyAiMicDenied.
  ///
  /// In en, this message translates to:
  /// **'Allow microphone access in your device settings to record.'**
  String get vacancyAiMicDenied;

  /// No description provided for @vacancyAiTooShort.
  ///
  /// In en, this message translates to:
  /// **'The recording was too short. Please try again.'**
  String get vacancyAiTooShort;

  /// No description provided for @vacancyAiInvalidRecording.
  ///
  /// In en, this message translates to:
  /// **'Could not read this recording. Record again.'**
  String get vacancyAiInvalidRecording;

  /// No description provided for @vacancyAiNoSpeech.
  ///
  /// In en, this message translates to:
  /// **'No speech was detected. Record again.'**
  String get vacancyAiNoSpeech;

  /// No description provided for @vacancyAiConnection.
  ///
  /// In en, this message translates to:
  /// **'Could not connect. Check your connection and try again.'**
  String get vacancyAiConnection;

  /// No description provided for @vacancyAiLimit.
  ///
  /// In en, this message translates to:
  /// **'The AI usage limit was reached. You can still fill in the form manually.'**
  String get vacancyAiLimit;

  /// No description provided for @vacancyAiUnavailable.
  ///
  /// In en, this message translates to:
  /// **'AI form filling is unavailable for this account right now.'**
  String get vacancyAiUnavailable;

  /// No description provided for @vacancyAiTranscriptionFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not transcribe the recording. Try recording again.'**
  String get vacancyAiTranscriptionFailed;

  /// No description provided for @vacancyAiExtractionFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not fill the form from this recording. Your existing details are unchanged.'**
  String get vacancyAiExtractionFailed;

  /// No description provided for @vacancyAiReview.
  ///
  /// In en, this message translates to:
  /// **'Review changes'**
  String get vacancyAiReview;

  /// No description provided for @vacancyAiApply.
  ///
  /// In en, this message translates to:
  /// **'Apply changes'**
  String get vacancyAiApply;

  /// No description provided for @vacancyAiCheck.
  ///
  /// In en, this message translates to:
  /// **'Please check: {fields}'**
  String vacancyAiCheck(String fields);

  /// No description provided for @vacancyAiMissing.
  ///
  /// In en, this message translates to:
  /// **'Missing or incomplete: {fields}'**
  String vacancyAiMissing(String fields);

  /// No description provided for @vacancyAiBefore.
  ///
  /// In en, this message translates to:
  /// **'Previous: {value}'**
  String vacancyAiBefore(String value);

  /// No description provided for @vacancyAiEmptyValue.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get vacancyAiEmptyValue;

  /// No description provided for @vacancyAiNoChanges.
  ///
  /// In en, this message translates to:
  /// **'No changes to apply.'**
  String get vacancyAiNoChanges;

  /// No description provided for @vacancyAiChooseSite.
  ///
  /// In en, this message translates to:
  /// **'Choose the correct Site'**
  String get vacancyAiChooseSite;

  /// No description provided for @vacancyAiLinkedSite.
  ///
  /// In en, this message translates to:
  /// **'Link to Site: {name}'**
  String vacancyAiLinkedSite(String name);

  /// No description provided for @vacancyAiUnlinkedSite.
  ///
  /// In en, this message translates to:
  /// **'The vacancy will no longer be linked to its previous Site.'**
  String get vacancyAiUnlinkedSite;

  /// No description provided for @vacancyAiAddressLine2.
  ///
  /// In en, this message translates to:
  /// **'Address line 2'**
  String get vacancyAiAddressLine2;

  /// No description provided for @vacancyAiAddressLine3.
  ///
  /// In en, this message translates to:
  /// **'Address line 3'**
  String get vacancyAiAddressLine3;

  /// No description provided for @vacancyAiCounty.
  ///
  /// In en, this message translates to:
  /// **'County'**
  String get vacancyAiCounty;

  /// No description provided for @vacancyAiSchedule.
  ///
  /// In en, this message translates to:
  /// **'Work schedule'**
  String get vacancyAiSchedule;

  /// No description provided for @vacancyAiDetails.
  ///
  /// In en, this message translates to:
  /// **'Vacancy details'**
  String get vacancyAiDetails;

  /// No description provided for @chooseLanguage.
  ///
  /// In en, this message translates to:
  /// **'App language'**
  String get chooseLanguage;

  /// No description provided for @languageNotSaved.
  ///
  /// In en, this message translates to:
  /// **'Could not save the language choice.'**
  String get languageNotSaved;

  /// No description provided for @appLanguage.
  ///
  /// In en, this message translates to:
  /// **'App language'**
  String get appLanguage;

  /// No description provided for @jobs.
  ///
  /// In en, this message translates to:
  /// **'Jobs'**
  String get jobs;

  /// No description provided for @map.
  ///
  /// In en, this message translates to:
  /// **'Map'**
  String get map;

  /// No description provided for @applications.
  ///
  /// In en, this message translates to:
  /// **'Applications'**
  String get applications;

  /// No description provided for @chat.
  ///
  /// In en, this message translates to:
  /// **'Chat'**
  String get chat;

  /// No description provided for @profile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get profile;

  /// No description provided for @calendar.
  ///
  /// In en, this message translates to:
  /// **'Calendar'**
  String get calendar;

  /// No description provided for @notifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notifications;

  /// No description provided for @opportunities.
  ///
  /// In en, this message translates to:
  /// **'Opportunities'**
  String get opportunities;

  /// No description provided for @profileMyAccount.
  ///
  /// In en, this message translates to:
  /// **'Profile / My Account'**
  String get profileMyAccount;

  /// No description provided for @admin.
  ///
  /// In en, this message translates to:
  /// **'Admin'**
  String get admin;

  /// No description provided for @info.
  ///
  /// In en, this message translates to:
  /// **'Info'**
  String get info;

  /// No description provided for @contacts.
  ///
  /// In en, this message translates to:
  /// **'Contacts'**
  String get contacts;

  /// No description provided for @photos.
  ///
  /// In en, this message translates to:
  /// **'Photos'**
  String get photos;

  /// No description provided for @vacancies.
  ///
  /// In en, this message translates to:
  /// **'Vacancies'**
  String get vacancies;

  /// No description provided for @teams.
  ///
  /// In en, this message translates to:
  /// **'Teams'**
  String get teams;

  /// No description provided for @team.
  ///
  /// In en, this message translates to:
  /// **'Team'**
  String get team;

  /// No description provided for @single.
  ///
  /// In en, this message translates to:
  /// **'Single'**
  String get single;

  /// No description provided for @worker.
  ///
  /// In en, this message translates to:
  /// **'Worker'**
  String get worker;

  /// No description provided for @employer.
  ///
  /// In en, this message translates to:
  /// **'Employer'**
  String get employer;

  /// No description provided for @company.
  ///
  /// In en, this message translates to:
  /// **'Company'**
  String get company;

  /// No description provided for @workerProfile.
  ///
  /// In en, this message translates to:
  /// **'Worker Profile'**
  String get workerProfile;

  /// No description provided for @companyProfile.
  ///
  /// In en, this message translates to:
  /// **'Company Profile'**
  String get companyProfile;

  /// No description provided for @billing.
  ///
  /// In en, this message translates to:
  /// **'Billing'**
  String get billing;

  /// No description provided for @search.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get search;

  /// No description provided for @filter.
  ///
  /// In en, this message translates to:
  /// **'Filter'**
  String get filter;

  /// No description provided for @filters.
  ///
  /// In en, this message translates to:
  /// **'Filters'**
  String get filters;

  /// No description provided for @sort.
  ///
  /// In en, this message translates to:
  /// **'Sort'**
  String get sort;

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @next.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get next;

  /// No description provided for @previous.
  ///
  /// In en, this message translates to:
  /// **'Previous'**
  String get previous;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @add.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get add;

  /// No description provided for @create.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get create;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @yes.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get yes;

  /// No description provided for @skip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get skip;

  /// No description provided for @continueAction.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueAction;

  /// No description provided for @send.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get send;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @tryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get tryAgain;

  /// No description provided for @refresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get refresh;

  /// No description provided for @refreshStatus.
  ///
  /// In en, this message translates to:
  /// **'Refresh status'**
  String get refreshStatus;

  /// No description provided for @open.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get open;

  /// No description provided for @openProfile.
  ///
  /// In en, this message translates to:
  /// **'Open profile'**
  String get openProfile;

  /// No description provided for @actions.
  ///
  /// In en, this message translates to:
  /// **'Actions'**
  String get actions;

  /// No description provided for @menu.
  ///
  /// In en, this message translates to:
  /// **'Menu'**
  String get menu;

  /// No description provided for @noActionsAvailable.
  ///
  /// In en, this message translates to:
  /// **'No actions available'**
  String get noActionsAvailable;

  /// No description provided for @reset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get reset;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading...'**
  String get loading;

  /// No description provided for @email.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get email;

  /// No description provided for @emailAddress.
  ///
  /// In en, this message translates to:
  /// **'Email address'**
  String get emailAddress;

  /// No description provided for @phone.
  ///
  /// In en, this message translates to:
  /// **'Phone'**
  String get phone;

  /// No description provided for @phoneNumber.
  ///
  /// In en, this message translates to:
  /// **'Phone number'**
  String get phoneNumber;

  /// No description provided for @contactPhone.
  ///
  /// In en, this message translates to:
  /// **'Contact phone'**
  String get contactPhone;

  /// No description provided for @contactEmail.
  ///
  /// In en, this message translates to:
  /// **'Contact email'**
  String get contactEmail;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @accountType.
  ///
  /// In en, this message translates to:
  /// **'Account type'**
  String get accountType;

  /// No description provided for @name.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get name;

  /// No description provided for @fullName.
  ///
  /// In en, this message translates to:
  /// **'Full name'**
  String get fullName;

  /// No description provided for @firstName.
  ///
  /// In en, this message translates to:
  /// **'First name'**
  String get firstName;

  /// No description provided for @lastName.
  ///
  /// In en, this message translates to:
  /// **'Last name'**
  String get lastName;

  /// No description provided for @companyName.
  ///
  /// In en, this message translates to:
  /// **'Company name'**
  String get companyName;

  /// No description provided for @nickname.
  ///
  /// In en, this message translates to:
  /// **'Nickname'**
  String get nickname;

  /// No description provided for @website.
  ///
  /// In en, this message translates to:
  /// **'Website'**
  String get website;

  /// No description provided for @postcode.
  ///
  /// In en, this message translates to:
  /// **'Postcode'**
  String get postcode;

  /// No description provided for @addressLine1.
  ///
  /// In en, this message translates to:
  /// **'Address Line 1'**
  String get addressLine1;

  /// No description provided for @addressLine2.
  ///
  /// In en, this message translates to:
  /// **'Address Line 2'**
  String get addressLine2;

  /// No description provided for @addressLine3.
  ///
  /// In en, this message translates to:
  /// **'Address Line 3'**
  String get addressLine3;

  /// No description provided for @townCity.
  ///
  /// In en, this message translates to:
  /// **'Town / City'**
  String get townCity;

  /// No description provided for @county.
  ///
  /// In en, this message translates to:
  /// **'County'**
  String get county;

  /// No description provided for @country.
  ///
  /// In en, this message translates to:
  /// **'Country'**
  String get country;

  /// No description provided for @about.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get about;

  /// No description provided for @signIn.
  ///
  /// In en, this message translates to:
  /// **'Sign In'**
  String get signIn;

  /// No description provided for @signUp.
  ///
  /// In en, this message translates to:
  /// **'Sign Up'**
  String get signUp;

  /// No description provided for @enter.
  ///
  /// In en, this message translates to:
  /// **'Enter'**
  String get enter;

  /// No description provided for @registration.
  ///
  /// In en, this message translates to:
  /// **'Registration'**
  String get registration;

  /// No description provided for @registerWithEmail.
  ///
  /// In en, this message translates to:
  /// **'Register with email'**
  String get registerWithEmail;

  /// No description provided for @signInWithEmail.
  ///
  /// In en, this message translates to:
  /// **'Sign in with email'**
  String get signInWithEmail;

  /// No description provided for @signInEmailPassword.
  ///
  /// In en, this message translates to:
  /// **'Sign in with email and password'**
  String get signInEmailPassword;

  /// No description provided for @forgotPassword.
  ///
  /// In en, this message translates to:
  /// **'Forgot password?'**
  String get forgotPassword;

  /// No description provided for @passwordRecovery.
  ///
  /// In en, this message translates to:
  /// **'Password recovery'**
  String get passwordRecovery;

  /// No description provided for @restoreAccess.
  ///
  /// In en, this message translates to:
  /// **'Restore access'**
  String get restoreAccess;

  /// No description provided for @backToSignIn.
  ///
  /// In en, this message translates to:
  /// **'Back to sign in'**
  String get backToSignIn;

  /// No description provided for @createYourAccount.
  ///
  /// In en, this message translates to:
  /// **'Create your account'**
  String get createYourAccount;

  /// No description provided for @createAccount.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get createAccount;

  /// No description provided for @createNewAccount.
  ///
  /// In en, this message translates to:
  /// **'Create new account'**
  String get createNewAccount;

  /// No description provided for @loginExisting.
  ///
  /// In en, this message translates to:
  /// **'Log in to existing account'**
  String get loginExisting;

  /// No description provided for @addAnotherAccount.
  ///
  /// In en, this message translates to:
  /// **'Add another account'**
  String get addAnotherAccount;

  /// No description provided for @logInAndLink.
  ///
  /// In en, this message translates to:
  /// **'Log in and link'**
  String get logInAndLink;

  /// No description provided for @accountLinkPrompt.
  ///
  /// In en, this message translates to:
  /// **'Sign in to an existing STROYKA account or create a new one.'**
  String get accountLinkPrompt;

  /// No description provided for @cancelRegistration.
  ///
  /// In en, this message translates to:
  /// **'Cancel registration'**
  String get cancelRegistration;

  /// No description provided for @cancelRegistrationQuestion.
  ///
  /// In en, this message translates to:
  /// **'Cancel registration?'**
  String get cancelRegistrationQuestion;

  /// No description provided for @leaveRegistration.
  ///
  /// In en, this message translates to:
  /// **'Leave registration?'**
  String get leaveRegistration;

  /// No description provided for @keepRegistering.
  ///
  /// In en, this message translates to:
  /// **'Keep registering'**
  String get keepRegistering;

  /// No description provided for @discardRegistration.
  ///
  /// In en, this message translates to:
  /// **'Discard registration'**
  String get discardRegistration;

  /// No description provided for @stay.
  ///
  /// In en, this message translates to:
  /// **'Stay'**
  String get stay;

  /// No description provided for @useLogin.
  ///
  /// In en, this message translates to:
  /// **'Use Login'**
  String get useLogin;

  /// No description provided for @verifyEmail.
  ///
  /// In en, this message translates to:
  /// **'Verify email'**
  String get verifyEmail;

  /// No description provided for @verifyYourEmail.
  ///
  /// In en, this message translates to:
  /// **'Verify your email'**
  String get verifyYourEmail;

  /// No description provided for @verifyPhone.
  ///
  /// In en, this message translates to:
  /// **'Verify phone'**
  String get verifyPhone;

  /// No description provided for @verifyYourPhone.
  ///
  /// In en, this message translates to:
  /// **'Verify your phone number'**
  String get verifyYourPhone;

  /// No description provided for @checkEmail.
  ///
  /// In en, this message translates to:
  /// **'Check your email'**
  String get checkEmail;

  /// No description provided for @changeEmail.
  ///
  /// In en, this message translates to:
  /// **'Change email'**
  String get changeEmail;

  /// No description provided for @changePhone.
  ///
  /// In en, this message translates to:
  /// **'Change phone number'**
  String get changePhone;

  /// No description provided for @sendVerificationLink.
  ///
  /// In en, this message translates to:
  /// **'Send verification link'**
  String get sendVerificationLink;

  /// No description provided for @sendSms.
  ///
  /// In en, this message translates to:
  /// **'Send SMS'**
  String get sendSms;

  /// No description provided for @sendSmsCode.
  ///
  /// In en, this message translates to:
  /// **'Send SMS code'**
  String get sendSmsCode;

  /// No description provided for @smsIntro.
  ///
  /// In en, this message translates to:
  /// **'We will send a verification code by SMS.'**
  String get smsIntro;

  /// No description provided for @verificationCode.
  ///
  /// In en, this message translates to:
  /// **'6-digit verification code'**
  String get verificationCode;

  /// No description provided for @verificationRequired.
  ///
  /// In en, this message translates to:
  /// **'Verification required'**
  String get verificationRequired;

  /// No description provided for @verification.
  ///
  /// In en, this message translates to:
  /// **'Verification'**
  String get verification;

  /// No description provided for @verify.
  ///
  /// In en, this message translates to:
  /// **'Verify'**
  String get verify;

  /// No description provided for @profileReady.
  ///
  /// In en, this message translates to:
  /// **'Your profile is ready'**
  String get profileReady;

  /// No description provided for @registrationCompleted.
  ///
  /// In en, this message translates to:
  /// **'Registration completed'**
  String get registrationCompleted;

  /// No description provided for @couldNotSaveProfile.
  ///
  /// In en, this message translates to:
  /// **'Could not save profile'**
  String get couldNotSaveProfile;

  /// No description provided for @profileSaved.
  ///
  /// In en, this message translates to:
  /// **'Profile saved'**
  String get profileSaved;

  /// No description provided for @saveProfile.
  ///
  /// In en, this message translates to:
  /// **'Save profile'**
  String get saveProfile;

  /// No description provided for @authenticationMethod.
  ///
  /// In en, this message translates to:
  /// **'Authentication method'**
  String get authenticationMethod;

  /// No description provided for @authenticationMethods.
  ///
  /// In en, this message translates to:
  /// **'Authentication methods'**
  String get authenticationMethods;

  /// No description provided for @passwordLogin.
  ///
  /// In en, this message translates to:
  /// **'Password login'**
  String get passwordLogin;

  /// No description provided for @biometricLogin.
  ///
  /// In en, this message translates to:
  /// **'Biometric login'**
  String get biometricLogin;

  /// No description provided for @simpleEnter.
  ///
  /// In en, this message translates to:
  /// **'Simple Enter'**
  String get simpleEnter;

  /// No description provided for @biometricUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Biometric sign-in unavailable'**
  String get biometricUnavailable;

  /// No description provided for @biometricNotSetUp.
  ///
  /// In en, this message translates to:
  /// **'Biometric login is not set up.'**
  String get biometricNotSetUp;

  /// No description provided for @biometricUsePassword.
  ///
  /// In en, this message translates to:
  /// **'Biometric sign-in could not be completed. Try your password.'**
  String get biometricUsePassword;

  /// No description provided for @restoreSessionError.
  ///
  /// In en, this message translates to:
  /// **'Could not restore your secure session. Sign in with email and password.'**
  String get restoreSessionError;

  /// No description provided for @signInAgainVerifyPhone.
  ///
  /// In en, this message translates to:
  /// **'Please sign in again before verifying your phone number.'**
  String get signInAgainVerifyPhone;

  /// No description provided for @accountLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not load your account. Retry'**
  String get accountLoadError;

  /// No description provided for @accountsLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not load accounts. Retry'**
  String get accountsLoadError;

  /// No description provided for @openVerificationEmail.
  ///
  /// In en, this message translates to:
  /// **'Open the verification link sent to your email. Check your Inbox and Spam or Junk folder, then return here.'**
  String get openVerificationEmail;

  /// No description provided for @openFirebaseVerification.
  ///
  /// In en, this message translates to:
  /// **'Open the verification link from Firebase, then return to the app and tap Refresh.'**
  String get openFirebaseVerification;

  /// No description provided for @smsUnavailable.
  ///
  /// In en, this message translates to:
  /// **'SMS verification provider is not configured yet.'**
  String get smsUnavailable;

  /// No description provided for @legalConsent.
  ///
  /// In en, this message translates to:
  /// **'Legal consent'**
  String get legalConsent;

  /// No description provided for @legalAgeIntro.
  ///
  /// In en, this message translates to:
  /// **'Please confirm you are over 18 and agree to the required platform documents before continuing.'**
  String get legalAgeIntro;

  /// No description provided for @legalAgeConfirm.
  ///
  /// In en, this message translates to:
  /// **'I confirm that I am over 18 years old and agree to the required legal documents.'**
  String get legalAgeConfirm;

  /// No description provided for @versionLabel.
  ///
  /// In en, this message translates to:
  /// **'Version'**
  String get versionLabel;

  /// No description provided for @effective.
  ///
  /// In en, this message translates to:
  /// **'Effective'**
  String get effective;

  /// No description provided for @reviewRegistration.
  ///
  /// In en, this message translates to:
  /// **'Review registration details'**
  String get reviewRegistration;

  /// No description provided for @backToDetails.
  ///
  /// In en, this message translates to:
  /// **'Back to details'**
  String get backToDetails;

  /// No description provided for @addProfileDetails.
  ///
  /// In en, this message translates to:
  /// **'Add more to your profile'**
  String get addProfileDetails;

  /// No description provided for @optionalProfileDetails.
  ///
  /// In en, this message translates to:
  /// **'These details are optional. You can add them later.'**
  String get optionalProfileDetails;

  /// No description provided for @experience.
  ///
  /// In en, this message translates to:
  /// **'Experience'**
  String get experience;

  /// No description provided for @years.
  ///
  /// In en, this message translates to:
  /// **'Years'**
  String get years;

  /// No description provided for @months.
  ///
  /// In en, this message translates to:
  /// **'Months'**
  String get months;

  /// No description provided for @experienceYears.
  ///
  /// In en, this message translates to:
  /// **'Experience years'**
  String get experienceYears;

  /// No description provided for @experienceDetails.
  ///
  /// In en, this message translates to:
  /// **'Experience details'**
  String get experienceDetails;

  /// No description provided for @certificates.
  ///
  /// In en, this message translates to:
  /// **'Certificates'**
  String get certificates;

  /// No description provided for @certifications.
  ///
  /// In en, this message translates to:
  /// **'Certifications'**
  String get certifications;

  /// No description provided for @qualifications.
  ///
  /// In en, this message translates to:
  /// **'Qualifications'**
  String get qualifications;

  /// No description provided for @permitsLicences.
  ///
  /// In en, this message translates to:
  /// **'Permits / licences'**
  String get permitsLicences;

  /// No description provided for @educationOptional.
  ///
  /// In en, this message translates to:
  /// **'Education (optional)'**
  String get educationOptional;

  /// No description provided for @previousWork.
  ///
  /// In en, this message translates to:
  /// **'Previous work'**
  String get previousWork;

  /// No description provided for @references.
  ///
  /// In en, this message translates to:
  /// **'References'**
  String get references;

  /// No description provided for @referencesOptional.
  ///
  /// In en, this message translates to:
  /// **'References (optional)'**
  String get referencesOptional;

  /// No description provided for @addReference.
  ///
  /// In en, this message translates to:
  /// **'Add reference'**
  String get addReference;

  /// No description provided for @refereeName.
  ///
  /// In en, this message translates to:
  /// **'Referee name'**
  String get refereeName;

  /// No description provided for @companyRole.
  ///
  /// In en, this message translates to:
  /// **'Company / role'**
  String get companyRole;

  /// No description provided for @contactPerson.
  ///
  /// In en, this message translates to:
  /// **'Contact person'**
  String get contactPerson;

  /// No description provided for @mainPhone.
  ///
  /// In en, this message translates to:
  /// **'Main phone'**
  String get mainPhone;

  /// No description provided for @additionalPhones.
  ///
  /// In en, this message translates to:
  /// **'Additional phones'**
  String get additionalPhones;

  /// No description provided for @addPhone.
  ///
  /// In en, this message translates to:
  /// **'Add phone'**
  String get addPhone;

  /// No description provided for @companyPostcode.
  ///
  /// In en, this message translates to:
  /// **'Company postcode'**
  String get companyPostcode;

  /// No description provided for @companyAddressLine1.
  ///
  /// In en, this message translates to:
  /// **'Company Address Line 1'**
  String get companyAddressLine1;

  /// No description provided for @ourGoals.
  ///
  /// In en, this message translates to:
  /// **'Our goals and objectives'**
  String get ourGoals;

  /// No description provided for @ourAdvantages.
  ///
  /// In en, this message translates to:
  /// **'Our advantages'**
  String get ourAdvantages;

  /// No description provided for @ourClients.
  ///
  /// In en, this message translates to:
  /// **'Our clients'**
  String get ourClients;

  /// No description provided for @whoWeAre.
  ///
  /// In en, this message translates to:
  /// **'Who we are'**
  String get whoWeAre;

  /// No description provided for @ourHistory.
  ///
  /// In en, this message translates to:
  /// **'Our history'**
  String get ourHistory;

  /// No description provided for @aboutCompany.
  ///
  /// In en, this message translates to:
  /// **'About company'**
  String get aboutCompany;

  /// No description provided for @profileHeaderBackground.
  ///
  /// In en, this message translates to:
  /// **'Profile header background'**
  String get profileHeaderBackground;

  /// No description provided for @chooseBackground.
  ///
  /// In en, this message translates to:
  /// **'Choose background'**
  String get chooseBackground;

  /// No description provided for @chooseAvatar.
  ///
  /// In en, this message translates to:
  /// **'Choose avatar'**
  String get chooseAvatar;

  /// No description provided for @positionAvatar.
  ///
  /// In en, this message translates to:
  /// **'Position avatar'**
  String get positionAvatar;

  /// No description provided for @useAvatar.
  ///
  /// In en, this message translates to:
  /// **'Use avatar'**
  String get useAvatar;

  /// No description provided for @dragPinch.
  ///
  /// In en, this message translates to:
  /// **'Drag to position. Pinch to zoom.'**
  String get dragPinch;

  /// No description provided for @workGallery.
  ///
  /// In en, this message translates to:
  /// **'Work gallery'**
  String get workGallery;

  /// No description provided for @myWorkGallery.
  ///
  /// In en, this message translates to:
  /// **'My Work Gallery'**
  String get myWorkGallery;

  /// No description provided for @noWorkPhotos.
  ///
  /// In en, this message translates to:
  /// **'No work photos yet'**
  String get noWorkPhotos;

  /// No description provided for @noCompanyPhotos.
  ///
  /// In en, this message translates to:
  /// **'No company photos yet'**
  String get noCompanyPhotos;

  /// No description provided for @removePhoto.
  ///
  /// In en, this message translates to:
  /// **'Remove photo'**
  String get removePhoto;

  /// No description provided for @support.
  ///
  /// In en, this message translates to:
  /// **'Support'**
  String get support;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @myAccount.
  ///
  /// In en, this message translates to:
  /// **'My Account'**
  String get myAccount;

  /// No description provided for @aboutApp.
  ///
  /// In en, this message translates to:
  /// **'About App'**
  String get aboutApp;

  /// No description provided for @logout.
  ///
  /// In en, this message translates to:
  /// **'Logout'**
  String get logout;

  /// No description provided for @deleteAccount.
  ///
  /// In en, this message translates to:
  /// **'Delete Account'**
  String get deleteAccount;

  /// No description provided for @editProfile.
  ///
  /// In en, this message translates to:
  /// **'Edit profile'**
  String get editProfile;

  /// No description provided for @inboxAdmin.
  ///
  /// In en, this message translates to:
  /// **'Inbox from Admin'**
  String get inboxAdmin;

  /// No description provided for @viewAdminMessage.
  ///
  /// In en, this message translates to:
  /// **'View Administrator Message'**
  String get viewAdminMessage;

  /// No description provided for @subscriptions.
  ///
  /// In en, this message translates to:
  /// **'Subscribes'**
  String get subscriptions;

  /// No description provided for @jobSubscription.
  ///
  /// In en, this message translates to:
  /// **'Job subscription'**
  String get jobSubscription;

  /// No description provided for @apply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get apply;

  /// No description provided for @applied.
  ///
  /// In en, this message translates to:
  /// **'Applied'**
  String get applied;

  /// No description provided for @notApplied.
  ///
  /// In en, this message translates to:
  /// **'Not Applied'**
  String get notApplied;

  /// No description provided for @pending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get pending;

  /// No description provided for @review.
  ///
  /// In en, this message translates to:
  /// **'Review'**
  String get review;

  /// No description provided for @accepted.
  ///
  /// In en, this message translates to:
  /// **'Accepted'**
  String get accepted;

  /// No description provided for @rejected.
  ///
  /// In en, this message translates to:
  /// **'Rejected'**
  String get rejected;

  /// No description provided for @left.
  ///
  /// In en, this message translates to:
  /// **'Left'**
  String get left;

  /// No description provided for @withdrawn.
  ///
  /// In en, this message translates to:
  /// **'Withdrawn'**
  String get withdrawn;

  /// No description provided for @offer.
  ///
  /// In en, this message translates to:
  /// **'Offer'**
  String get offer;

  /// No description provided for @offers.
  ///
  /// In en, this message translates to:
  /// **'Offers'**
  String get offers;

  /// No description provided for @makeOffer.
  ///
  /// In en, this message translates to:
  /// **'Make offer'**
  String get makeOffer;

  /// No description provided for @sendOffer.
  ///
  /// In en, this message translates to:
  /// **'Send offer'**
  String get sendOffer;

  /// No description provided for @offerSent.
  ///
  /// In en, this message translates to:
  /// **'Offer sent'**
  String get offerSent;

  /// No description provided for @offerAccepted.
  ///
  /// In en, this message translates to:
  /// **'Offer accepted'**
  String get offerAccepted;

  /// No description provided for @offerRejected.
  ///
  /// In en, this message translates to:
  /// **'Offer rejected'**
  String get offerRejected;

  /// No description provided for @offerWithdrawn.
  ///
  /// In en, this message translates to:
  /// **'Offer withdrawn'**
  String get offerWithdrawn;

  /// No description provided for @acceptOffer.
  ///
  /// In en, this message translates to:
  /// **'Accept offer'**
  String get acceptOffer;

  /// No description provided for @rejectOffer.
  ///
  /// In en, this message translates to:
  /// **'Reject offer'**
  String get rejectOffer;

  /// No description provided for @withdrawOffer.
  ///
  /// In en, this message translates to:
  /// **'Withdraw Offer'**
  String get withdrawOffer;

  /// No description provided for @reject.
  ///
  /// In en, this message translates to:
  /// **'Reject'**
  String get reject;

  /// No description provided for @offerDetails.
  ///
  /// In en, this message translates to:
  /// **'Offer details'**
  String get offerDetails;

  /// No description provided for @yourOffer.
  ///
  /// In en, this message translates to:
  /// **'Your offer'**
  String get yourOffer;

  /// No description provided for @offerDetailsOptional.
  ///
  /// In en, this message translates to:
  /// **'Offer details (optional)'**
  String get offerDetailsOptional;

  /// No description provided for @noOfferDetails.
  ///
  /// In en, this message translates to:
  /// **'Offer details not provided'**
  String get noOfferDetails;

  /// No description provided for @offerReviewPrompt.
  ///
  /// In en, this message translates to:
  /// **'Review your offer before sending. Only the start date is required.'**
  String get offerReviewPrompt;

  /// No description provided for @offerRecipient.
  ///
  /// In en, this message translates to:
  /// **'To: {value}'**
  String offerRecipient(String value);

  /// No description provided for @labelValue.
  ///
  /// In en, this message translates to:
  /// **'{label}: {value}'**
  String labelValue(String label, String value);

  /// No description provided for @startDateRequired.
  ///
  /// In en, this message translates to:
  /// **'Start date (required)'**
  String get startDateRequired;

  /// No description provided for @selectStartDate.
  ///
  /// In en, this message translates to:
  /// **'Select a start date.'**
  String get selectStartDate;

  /// No description provided for @futureStartDate.
  ///
  /// In en, this message translates to:
  /// **'Choose today or a future start date.'**
  String get futureStartDate;

  /// No description provided for @invalidRate.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid positive rate or price.'**
  String get invalidRate;

  /// No description provided for @chooseDeadline.
  ///
  /// In en, this message translates to:
  /// **'Choose both a date and time for the offer deadline.'**
  String get chooseDeadline;

  /// No description provided for @futureDeadline.
  ///
  /// In en, this message translates to:
  /// **'Offer deadline must be in the future.'**
  String get futureDeadline;

  /// No description provided for @workEndAfterStart.
  ///
  /// In en, this message translates to:
  /// **'Work end must be after work start.'**
  String get workEndAfterStart;

  /// No description provided for @couldNotAcceptOffer.
  ///
  /// In en, this message translates to:
  /// **'Could not accept offer'**
  String get couldNotAcceptOffer;

  /// No description provided for @couldNotRejectOffer.
  ///
  /// In en, this message translates to:
  /// **'Could not reject offer'**
  String get couldNotRejectOffer;

  /// No description provided for @couldNotSendOffer.
  ///
  /// In en, this message translates to:
  /// **'Could not send offer'**
  String get couldNotSendOffer;

  /// No description provided for @trade.
  ///
  /// In en, this message translates to:
  /// **'Trade'**
  String get trade;

  /// No description provided for @tradeRole.
  ///
  /// In en, this message translates to:
  /// **'Trade / role'**
  String get tradeRole;

  /// No description provided for @primaryTrade.
  ///
  /// In en, this message translates to:
  /// **'Primary trade'**
  String get primaryTrade;

  /// No description provided for @addTrade.
  ///
  /// In en, this message translates to:
  /// **'Add trade'**
  String get addTrade;

  /// No description provided for @searchTrades.
  ///
  /// In en, this message translates to:
  /// **'Search construction trades'**
  String get searchTrades;

  /// No description provided for @workFormat.
  ///
  /// In en, this message translates to:
  /// **'Work format'**
  String get workFormat;

  /// No description provided for @workFormatsHint.
  ///
  /// In en, this message translates to:
  /// **'Daywork, price, negotiable'**
  String get workFormatsHint;

  /// No description provided for @daywork.
  ///
  /// In en, this message translates to:
  /// **'Daywork'**
  String get daywork;

  /// No description provided for @price.
  ///
  /// In en, this message translates to:
  /// **'Price'**
  String get price;

  /// No description provided for @negotiable.
  ///
  /// In en, this message translates to:
  /// **'Negotiable'**
  String get negotiable;

  /// No description provided for @notSpecified.
  ///
  /// In en, this message translates to:
  /// **'Not specified'**
  String get notSpecified;

  /// No description provided for @priceGbp.
  ///
  /// In en, this message translates to:
  /// **'Price (£)'**
  String get priceGbp;

  /// No description provided for @rateGbp.
  ///
  /// In en, this message translates to:
  /// **'Rate (£)'**
  String get rateGbp;

  /// No description provided for @projectPrice.
  ///
  /// In en, this message translates to:
  /// **'Total project price'**
  String get projectPrice;

  /// No description provided for @hourlyRate.
  ///
  /// In en, this message translates to:
  /// **'Hourly rate'**
  String get hourlyRate;

  /// No description provided for @rateAmount.
  ///
  /// In en, this message translates to:
  /// **'Rate amount'**
  String get rateAmount;

  /// No description provided for @ratePrice.
  ///
  /// In en, this message translates to:
  /// **'Rate / price'**
  String get ratePrice;

  /// No description provided for @workPeriod.
  ///
  /// In en, this message translates to:
  /// **'Work period'**
  String get workPeriod;

  /// No description provided for @hoursPerWeek.
  ///
  /// In en, this message translates to:
  /// **'Hours per week'**
  String get hoursPerWeek;

  /// No description provided for @workSchedule.
  ///
  /// In en, this message translates to:
  /// **'Work schedule'**
  String get workSchedule;

  /// No description provided for @schedule.
  ///
  /// In en, this message translates to:
  /// **'Schedule'**
  String get schedule;

  /// No description provided for @workStarts.
  ///
  /// In en, this message translates to:
  /// **'Work starts'**
  String get workStarts;

  /// No description provided for @workEnds.
  ///
  /// In en, this message translates to:
  /// **'Work ends'**
  String get workEnds;

  /// No description provided for @selectTime.
  ///
  /// In en, this message translates to:
  /// **'Select time'**
  String get selectTime;

  /// No description provided for @clearWorkStart.
  ///
  /// In en, this message translates to:
  /// **'Clear work start time'**
  String get clearWorkStart;

  /// No description provided for @clearWorkEnd.
  ///
  /// In en, this message translates to:
  /// **'Clear work end time'**
  String get clearWorkEnd;

  /// No description provided for @sitePostcode.
  ///
  /// In en, this message translates to:
  /// **'Site postcode'**
  String get sitePostcode;

  /// No description provided for @siteAddressLine1.
  ///
  /// In en, this message translates to:
  /// **'Site Address Line 1'**
  String get siteAddressLine1;

  /// No description provided for @siteAddress.
  ///
  /// In en, this message translates to:
  /// **'Site address'**
  String get siteAddress;

  /// No description provided for @firstDay.
  ///
  /// In en, this message translates to:
  /// **'Required on first day'**
  String get firstDay;

  /// No description provided for @offerRequirementsHint.
  ///
  /// In en, this message translates to:
  /// **'Documents, certifications, tools, PPE, etc.'**
  String get offerRequirementsHint;

  /// No description provided for @offerDescription.
  ///
  /// In en, this message translates to:
  /// **'Offer description'**
  String get offerDescription;

  /// No description provided for @offerDescriptionHint.
  ///
  /// In en, this message translates to:
  /// **'Additional conditions, notes, or expectations'**
  String get offerDescriptionHint;

  /// No description provided for @offerValidUntil.
  ///
  /// In en, this message translates to:
  /// **'Offer valid until'**
  String get offerValidUntil;

  /// No description provided for @validUntil.
  ///
  /// In en, this message translates to:
  /// **'Valid until'**
  String get validUntil;

  /// No description provided for @clearDeadline.
  ///
  /// In en, this message translates to:
  /// **'Clear offer deadline'**
  String get clearDeadline;

  /// No description provided for @durationExample.
  ///
  /// In en, this message translates to:
  /// **'2 weeks, 3 months, ongoing'**
  String get durationExample;

  /// No description provided for @scheduleExample.
  ///
  /// In en, this message translates to:
  /// **'7:00-17:00, 1 hour break'**
  String get scheduleExample;

  /// No description provided for @startDate.
  ///
  /// In en, this message translates to:
  /// **'Start date'**
  String get startDate;

  /// No description provided for @endDate.
  ///
  /// In en, this message translates to:
  /// **'End date'**
  String get endDate;

  /// No description provided for @date.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get date;

  /// No description provided for @time.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get time;

  /// No description provided for @start.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get start;

  /// No description provided for @end.
  ///
  /// In en, this message translates to:
  /// **'End'**
  String get end;

  /// No description provided for @workingHours.
  ///
  /// In en, this message translates to:
  /// **'Working hours'**
  String get workingHours;

  /// No description provided for @toolsEquipment.
  ///
  /// In en, this message translates to:
  /// **'Tools / equipment'**
  String get toolsEquipment;

  /// No description provided for @ppe.
  ///
  /// In en, this message translates to:
  /// **'PPE'**
  String get ppe;

  /// No description provided for @licences.
  ///
  /// In en, this message translates to:
  /// **'Licences'**
  String get licences;

  /// No description provided for @permits.
  ///
  /// In en, this message translates to:
  /// **'Permits'**
  String get permits;

  /// No description provided for @induction.
  ///
  /// In en, this message translates to:
  /// **'Induction'**
  String get induction;

  /// No description provided for @inductionTime.
  ///
  /// In en, this message translates to:
  /// **'Induction time'**
  String get inductionTime;

  /// No description provided for @recipient.
  ///
  /// In en, this message translates to:
  /// **'Recipient'**
  String get recipient;

  /// No description provided for @vacancy.
  ///
  /// In en, this message translates to:
  /// **'Vacancy'**
  String get vacancy;

  /// No description provided for @location.
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get location;

  /// No description provided for @site.
  ///
  /// In en, this message translates to:
  /// **'Site'**
  String get site;

  /// No description provided for @siteLocation.
  ///
  /// In en, this message translates to:
  /// **'Site / Location'**
  String get siteLocation;

  /// No description provided for @description.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get description;

  /// No description provided for @jobDescription.
  ///
  /// In en, this message translates to:
  /// **'Job description'**
  String get jobDescription;

  /// No description provided for @responsibilities.
  ///
  /// In en, this message translates to:
  /// **'Responsibilities'**
  String get responsibilities;

  /// No description provided for @candidateRequirements.
  ///
  /// In en, this message translates to:
  /// **'Candidate requirements'**
  String get candidateRequirements;

  /// No description provided for @requirements.
  ///
  /// In en, this message translates to:
  /// **'Requirements'**
  String get requirements;

  /// No description provided for @requiredDocuments.
  ///
  /// In en, this message translates to:
  /// **'Required documents / certifications'**
  String get requiredDocuments;

  /// No description provided for @additionalInformation.
  ///
  /// In en, this message translates to:
  /// **'Additional information'**
  String get additionalInformation;

  /// No description provided for @durationField.
  ///
  /// In en, this message translates to:
  /// **'Duration (e.g. 2 weeks)'**
  String get durationField;

  /// No description provided for @expectedStartDate.
  ///
  /// In en, this message translates to:
  /// **'Expected start date'**
  String get expectedStartDate;

  /// No description provided for @expectedStartHelp.
  ///
  /// In en, this message translates to:
  /// **'Choose the expected or approximate date the work will begin.'**
  String get expectedStartHelp;

  /// No description provided for @workersNeeded.
  ///
  /// In en, this message translates to:
  /// **'Workers needed'**
  String get workersNeeded;

  /// No description provided for @withdrawApplication.
  ///
  /// In en, this message translates to:
  /// **'Withdraw application'**
  String get withdrawApplication;

  /// No description provided for @reopenApplication.
  ///
  /// In en, this message translates to:
  /// **'Reopen Application'**
  String get reopenApplication;

  /// No description provided for @couldNotUpdateApplication.
  ///
  /// In en, this message translates to:
  /// **'Could not update application'**
  String get couldNotUpdateApplication;

  /// No description provided for @couldNotSendApplication.
  ///
  /// In en, this message translates to:
  /// **'Could not send application'**
  String get couldNotSendApplication;

  /// No description provided for @applicationSent.
  ///
  /// In en, this message translates to:
  /// **'Application sent'**
  String get applicationSent;

  /// No description provided for @teamApplicationSent.
  ///
  /// In en, this message translates to:
  /// **'Team application sent'**
  String get teamApplicationSent;

  /// No description provided for @applicationWithdrawn.
  ///
  /// In en, this message translates to:
  /// **'Application withdrawn'**
  String get applicationWithdrawn;

  /// No description provided for @couldNotWithdrawApplication.
  ///
  /// In en, this message translates to:
  /// **'Could not withdraw application'**
  String get couldNotWithdrawApplication;

  /// No description provided for @applicationNotFound.
  ///
  /// In en, this message translates to:
  /// **'Application not found'**
  String get applicationNotFound;

  /// No description provided for @applyForJob.
  ///
  /// In en, this message translates to:
  /// **'Apply for this job'**
  String get applyForJob;

  /// No description provided for @applyAsWorker.
  ///
  /// In en, this message translates to:
  /// **'Apply as worker'**
  String get applyAsWorker;

  /// No description provided for @applyAsTeam.
  ///
  /// In en, this message translates to:
  /// **'Apply as team'**
  String get applyAsTeam;

  /// No description provided for @application.
  ///
  /// In en, this message translates to:
  /// **'Application'**
  String get application;

  /// No description provided for @applicants.
  ///
  /// In en, this message translates to:
  /// **'Applicants'**
  String get applicants;

  /// No description provided for @hiredWorkers.
  ///
  /// In en, this message translates to:
  /// **'Hired workers'**
  String get hiredWorkers;

  /// No description provided for @workerHired.
  ///
  /// In en, this message translates to:
  /// **'Worker hired'**
  String get workerHired;

  /// No description provided for @filterApplications.
  ///
  /// In en, this message translates to:
  /// **'Filter applications'**
  String get filterApplications;

  /// No description provided for @sortApplications.
  ///
  /// In en, this message translates to:
  /// **'Sort applications'**
  String get sortApplications;

  /// No description provided for @status.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get status;

  /// No description provided for @clearFilters.
  ///
  /// In en, this message translates to:
  /// **'Clear filters'**
  String get clearFilters;

  /// No description provided for @oldestFirst.
  ///
  /// In en, this message translates to:
  /// **'Oldest first'**
  String get oldestFirst;

  /// No description provided for @newestFirst.
  ///
  /// In en, this message translates to:
  /// **'Newest first'**
  String get newestFirst;

  /// No description provided for @showOnMap.
  ///
  /// In en, this message translates to:
  /// **'Show on map'**
  String get showOnMap;

  /// No description provided for @showLocationOnMap.
  ///
  /// In en, this message translates to:
  /// **'Show location on map'**
  String get showLocationOnMap;

  /// No description provided for @viewVacancy.
  ///
  /// In en, this message translates to:
  /// **'View vacancy'**
  String get viewVacancy;

  /// No description provided for @notInterested.
  ///
  /// In en, this message translates to:
  /// **'Not interested'**
  String get notInterested;

  /// No description provided for @searchJobs.
  ///
  /// In en, this message translates to:
  /// **'Search jobs'**
  String get searchJobs;

  /// No description provided for @searchMapJobs.
  ///
  /// In en, this message translates to:
  /// **'Search jobs on map'**
  String get searchMapJobs;

  /// No description provided for @searchArea.
  ///
  /// In en, this message translates to:
  /// **'Search this area'**
  String get searchArea;

  /// No description provided for @yourLocation.
  ///
  /// In en, this message translates to:
  /// **'Your Location'**
  String get yourLocation;

  /// No description provided for @jobsMap.
  ///
  /// In en, this message translates to:
  /// **'Jobs Map'**
  String get jobsMap;

  /// No description provided for @job.
  ///
  /// In en, this message translates to:
  /// **'Job'**
  String get job;

  /// No description provided for @savedJobs.
  ///
  /// In en, this message translates to:
  /// **'Saved Jobs'**
  String get savedJobs;

  /// No description provided for @saveJob.
  ///
  /// In en, this message translates to:
  /// **'Save job'**
  String get saveJob;

  /// No description provided for @removeSaved.
  ///
  /// In en, this message translates to:
  /// **'Remove from saved'**
  String get removeSaved;

  /// No description provided for @showSaved.
  ///
  /// In en, this message translates to:
  /// **'Show saved jobs'**
  String get showSaved;

  /// No description provided for @showAllJobs.
  ///
  /// In en, this message translates to:
  /// **'Show all jobs'**
  String get showAllJobs;

  /// No description provided for @allJobs.
  ///
  /// In en, this message translates to:
  /// **'All jobs'**
  String get allJobs;

  /// No description provided for @myJobs.
  ///
  /// In en, this message translates to:
  /// **'My jobs'**
  String get myJobs;

  /// No description provided for @marketJobs.
  ///
  /// In en, this message translates to:
  /// **'Market Jobs'**
  String get marketJobs;

  /// No description provided for @postJob.
  ///
  /// In en, this message translates to:
  /// **'Post Job'**
  String get postJob;

  /// No description provided for @editJob.
  ///
  /// In en, this message translates to:
  /// **'Edit job'**
  String get editJob;

  /// No description provided for @deleteJob.
  ///
  /// In en, this message translates to:
  /// **'Delete job'**
  String get deleteJob;

  /// No description provided for @deleteVacancy.
  ///
  /// In en, this message translates to:
  /// **'Delete vacancy'**
  String get deleteVacancy;

  /// No description provided for @confirmDeleteJob.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete this job?'**
  String get confirmDeleteJob;

  /// No description provided for @completeJob.
  ///
  /// In en, this message translates to:
  /// **'Complete job'**
  String get completeJob;

  /// No description provided for @makeActive.
  ///
  /// In en, this message translates to:
  /// **'Make active'**
  String get makeActive;

  /// No description provided for @makeInactive.
  ///
  /// In en, this message translates to:
  /// **'Make inactive'**
  String get makeInactive;

  /// No description provided for @subscribeJobs.
  ///
  /// In en, this message translates to:
  /// **'Subscribe to jobs'**
  String get subscribeJobs;

  /// No description provided for @jobsRefreshError.
  ///
  /// In en, this message translates to:
  /// **'Could not refresh jobs. Showing current results.'**
  String get jobsRefreshError;

  /// No description provided for @vacanciesRefreshError.
  ///
  /// In en, this message translates to:
  /// **'Could not refresh vacancies. Showing current results.'**
  String get vacanciesRefreshError;

  /// No description provided for @jobsLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not load jobs. Retry'**
  String get jobsLoadError;

  /// No description provided for @applicationsLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not load applications. Retry'**
  String get applicationsLoadError;

  /// No description provided for @noMatchingJobs.
  ///
  /// In en, this message translates to:
  /// **'No matching jobs found.'**
  String get noMatchingJobs;

  /// No description provided for @expandLocation.
  ///
  /// In en, this message translates to:
  /// **'Expand location'**
  String get expandLocation;

  /// No description provided for @changeTrade.
  ///
  /// In en, this message translates to:
  /// **'Change trade'**
  String get changeTrade;

  /// No description provided for @removeDatePreference.
  ///
  /// In en, this message translates to:
  /// **'Remove date preference'**
  String get removeDatePreference;

  /// No description provided for @clearSearchFilters.
  ///
  /// In en, this message translates to:
  /// **'Clear search filters'**
  String get clearSearchFilters;

  /// No description provided for @couldNotSaveJob.
  ///
  /// In en, this message translates to:
  /// **'Could not save job'**
  String get couldNotSaveJob;

  /// No description provided for @vacancyReview.
  ///
  /// In en, this message translates to:
  /// **'Vacancy sent for approval'**
  String get vacancyReview;

  /// No description provided for @vacancyEditReview.
  ///
  /// In en, this message translates to:
  /// **'Vacancy edit sent for review'**
  String get vacancyEditReview;

  /// No description provided for @vacancyUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This vacancy is no longer available'**
  String get vacancyUnavailable;

  /// No description provided for @searchRoleCompany.
  ///
  /// In en, this message translates to:
  /// **'Search role or company'**
  String get searchRoleCompany;

  /// No description provided for @enterRoleCompany.
  ///
  /// In en, this message translates to:
  /// **'Enter position or company you want to find'**
  String get enterRoleCompany;

  /// No description provided for @distance.
  ///
  /// In en, this message translates to:
  /// **'Distance'**
  String get distance;

  /// No description provided for @distanceFromCity.
  ///
  /// In en, this message translates to:
  /// **'Distance from city'**
  String get distanceFromCity;

  /// No description provided for @distancePostcodeHelp.
  ///
  /// In en, this message translates to:
  /// **'Distance is calculated from this postcode.'**
  String get distancePostcodeHelp;

  /// No description provided for @cities.
  ///
  /// In en, this message translates to:
  /// **'Cities'**
  String get cities;

  /// No description provided for @salaryPay.
  ///
  /// In en, this message translates to:
  /// **'Salary / Pay'**
  String get salaryPay;

  /// No description provided for @payRange.
  ///
  /// In en, this message translates to:
  /// **'Select pay range per hour'**
  String get payRange;

  /// No description provided for @employmentType.
  ///
  /// In en, this message translates to:
  /// **'Employment Type'**
  String get employmentType;

  /// No description provided for @searchPostcode.
  ///
  /// In en, this message translates to:
  /// **'Search postcode'**
  String get searchPostcode;

  /// No description provided for @enterAddressManually.
  ///
  /// In en, this message translates to:
  /// **'Enter address manually'**
  String get enterAddressManually;

  /// No description provided for @availableFrom.
  ///
  /// In en, this message translates to:
  /// **'Available from'**
  String get availableFrom;

  /// No description provided for @availableFromDate.
  ///
  /// In en, this message translates to:
  /// **'Available from {value}'**
  String availableFromDate(String value);

  /// No description provided for @availableNow.
  ///
  /// In en, this message translates to:
  /// **'Available now'**
  String get availableNow;

  /// No description provided for @busy.
  ///
  /// In en, this message translates to:
  /// **'Busy'**
  String get busy;

  /// No description provided for @notLooking.
  ///
  /// In en, this message translates to:
  /// **'Not looking for work'**
  String get notLooking;

  /// No description provided for @editAvailability.
  ///
  /// In en, this message translates to:
  /// **'Edit availability'**
  String get editAvailability;

  /// No description provided for @workAvailability.
  ///
  /// In en, this message translates to:
  /// **'Work availability'**
  String get workAvailability;

  /// No description provided for @clearAvailabilityDate.
  ///
  /// In en, this message translates to:
  /// **'Clear available-from date'**
  String get clearAvailabilityDate;

  /// No description provided for @couldNotUpdateAvailability.
  ///
  /// In en, this message translates to:
  /// **'Could not update availability.'**
  String get couldNotUpdateAvailability;

  /// No description provided for @allowInvites.
  ///
  /// In en, this message translates to:
  /// **'Allow verified employers to send me relevant vacancy invitations through STROYKA'**
  String get allowInvites;

  /// No description provided for @invitePrivacy.
  ///
  /// In en, this message translates to:
  /// **'Invitations stay inside STROYKA. Your phone, email and exact address are not shared.'**
  String get invitePrivacy;

  /// No description provided for @currentNextWork.
  ///
  /// In en, this message translates to:
  /// **'Current / next work'**
  String get currentNextWork;

  /// No description provided for @message.
  ///
  /// In en, this message translates to:
  /// **'Message'**
  String get message;

  /// No description provided for @messages.
  ///
  /// In en, this message translates to:
  /// **'Messages'**
  String get messages;

  /// No description provided for @myChats.
  ///
  /// In en, this message translates to:
  /// **'My Chats'**
  String get myChats;

  /// No description provided for @newMessage.
  ///
  /// In en, this message translates to:
  /// **'New Message'**
  String get newMessage;

  /// No description provided for @recentChat.
  ///
  /// In en, this message translates to:
  /// **'Recent chat'**
  String get recentChat;

  /// No description provided for @searchChatTargets.
  ///
  /// In en, this message translates to:
  /// **'Search users, teams or chats'**
  String get searchChatTargets;

  /// No description provided for @searchUsersTeams.
  ///
  /// In en, this message translates to:
  /// **'Search users or teams'**
  String get searchUsersTeams;

  /// No description provided for @searchChats.
  ///
  /// In en, this message translates to:
  /// **'Search chats'**
  String get searchChats;

  /// No description provided for @closeSearch.
  ///
  /// In en, this message translates to:
  /// **'Close search'**
  String get closeSearch;

  /// No description provided for @reply.
  ///
  /// In en, this message translates to:
  /// **'Reply'**
  String get reply;

  /// No description provided for @copy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get copy;

  /// No description provided for @forward.
  ///
  /// In en, this message translates to:
  /// **'Forward'**
  String get forward;

  /// No description provided for @deleteForMe.
  ///
  /// In en, this message translates to:
  /// **'Delete for me'**
  String get deleteForMe;

  /// No description provided for @deleteForEveryone.
  ///
  /// In en, this message translates to:
  /// **'Delete for everyone'**
  String get deleteForEveryone;

  /// No description provided for @deleteItem.
  ///
  /// In en, this message translates to:
  /// **'Delete item'**
  String get deleteItem;

  /// No description provided for @deleteItemConfirm.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete this item?'**
  String get deleteItemConfirm;

  /// No description provided for @editMessage.
  ///
  /// In en, this message translates to:
  /// **'Edit message'**
  String get editMessage;

  /// No description provided for @messageDeleted.
  ///
  /// In en, this message translates to:
  /// **'Message deleted'**
  String get messageDeleted;

  /// No description provided for @edited.
  ///
  /// In en, this message translates to:
  /// **'edited'**
  String get edited;

  /// No description provided for @typeMessage.
  ///
  /// In en, this message translates to:
  /// **'Type a message'**
  String get typeMessage;

  /// No description provided for @cancelReply.
  ///
  /// In en, this message translates to:
  /// **'Cancel reply'**
  String get cancelReply;

  /// No description provided for @videos.
  ///
  /// In en, this message translates to:
  /// **'Videos'**
  String get videos;

  /// No description provided for @files.
  ///
  /// In en, this message translates to:
  /// **'Files'**
  String get files;

  /// No description provided for @attachFiles.
  ///
  /// In en, this message translates to:
  /// **'Attach files'**
  String get attachFiles;

  /// No description provided for @voiceMessage.
  ///
  /// In en, this message translates to:
  /// **'Voice message'**
  String get voiceMessage;

  /// No description provided for @chatLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not load this chat.'**
  String get chatLoadError;

  /// No description provided for @couldNotOpenChat.
  ///
  /// In en, this message translates to:
  /// **'Could not open chat'**
  String get couldNotOpenChat;

  /// No description provided for @noChats.
  ///
  /// In en, this message translates to:
  /// **'No chats yet'**
  String get noChats;

  /// No description provided for @chatUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This chat is no longer available'**
  String get chatUnavailable;

  /// No description provided for @typing.
  ///
  /// In en, this message translates to:
  /// **'typing...'**
  String get typing;

  /// No description provided for @call.
  ///
  /// In en, this message translates to:
  /// **'Call'**
  String get call;

  /// No description provided for @callWorker.
  ///
  /// In en, this message translates to:
  /// **'Call worker'**
  String get callWorker;

  /// No description provided for @callTeam.
  ///
  /// In en, this message translates to:
  /// **'Call team'**
  String get callTeam;

  /// No description provided for @messageWorker.
  ///
  /// In en, this message translates to:
  /// **'Message worker'**
  String get messageWorker;

  /// No description provided for @messageEmployer.
  ///
  /// In en, this message translates to:
  /// **'Message employer'**
  String get messageEmployer;

  /// No description provided for @messageTeam.
  ///
  /// In en, this message translates to:
  /// **'Message team'**
  String get messageTeam;

  /// No description provided for @messageCompany.
  ///
  /// In en, this message translates to:
  /// **'Message company'**
  String get messageCompany;

  /// No description provided for @messageToWorker.
  ///
  /// In en, this message translates to:
  /// **'Message to worker'**
  String get messageToWorker;

  /// No description provided for @messageToEmployer.
  ///
  /// In en, this message translates to:
  /// **'Message to employer'**
  String get messageToEmployer;

  /// No description provided for @messageNegotiation.
  ///
  /// In en, this message translates to:
  /// **'Message / Negotiation'**
  String get messageNegotiation;

  /// No description provided for @reportChat.
  ///
  /// In en, this message translates to:
  /// **'Report chat'**
  String get reportChat;

  /// No description provided for @reportWorker.
  ///
  /// In en, this message translates to:
  /// **'Report worker'**
  String get reportWorker;

  /// No description provided for @reportCompany.
  ///
  /// In en, this message translates to:
  /// **'Report company'**
  String get reportCompany;

  /// No description provided for @reportJob.
  ///
  /// In en, this message translates to:
  /// **'Report job'**
  String get reportJob;

  /// No description provided for @previousImage.
  ///
  /// In en, this message translates to:
  /// **'Previous image'**
  String get previousImage;

  /// No description provided for @nextImage.
  ///
  /// In en, this message translates to:
  /// **'Next image'**
  String get nextImage;

  /// No description provided for @addPhoto.
  ///
  /// In en, this message translates to:
  /// **'Add photo'**
  String get addPhoto;

  /// No description provided for @event.
  ///
  /// In en, this message translates to:
  /// **'Event'**
  String get event;

  /// No description provided for @reminder.
  ///
  /// In en, this message translates to:
  /// **'Reminder'**
  String get reminder;

  /// No description provided for @title.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get title;

  /// No description provided for @alert.
  ///
  /// In en, this message translates to:
  /// **'Alert'**
  String get alert;

  /// No description provided for @notesOptional.
  ///
  /// In en, this message translates to:
  /// **'Notes (optional)'**
  String get notesOptional;

  /// No description provided for @optionalNote.
  ///
  /// In en, this message translates to:
  /// **'Optional note'**
  String get optionalNote;

  /// No description provided for @type.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get type;

  /// No description provided for @addToCalendar.
  ///
  /// In en, this message translates to:
  /// **'Add to Calendar'**
  String get addToCalendar;

  /// No description provided for @addToPhoneCalendar.
  ///
  /// In en, this message translates to:
  /// **'Add to phone calendar'**
  String get addToPhoneCalendar;

  /// No description provided for @calendarLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not load calendar. Retry'**
  String get calendarLoadError;

  /// No description provided for @previousMonth.
  ///
  /// In en, this message translates to:
  /// **'Previous month'**
  String get previousMonth;

  /// No description provided for @nextMonth.
  ///
  /// In en, this message translates to:
  /// **'Next month'**
  String get nextMonth;

  /// No description provided for @searchCalendar.
  ///
  /// In en, this message translates to:
  /// **'Search calendar'**
  String get searchCalendar;

  /// No description provided for @searchEventTitles.
  ///
  /// In en, this message translates to:
  /// **'Search event titles'**
  String get searchEventTitles;

  /// No description provided for @createCalendarEntry.
  ///
  /// In en, this message translates to:
  /// **'Create calendar entry'**
  String get createCalendarEntry;

  /// No description provided for @couldNotSaveCalendar.
  ///
  /// In en, this message translates to:
  /// **'Could not save calendar entry. Try again.'**
  String get couldNotSaveCalendar;

  /// No description provided for @couldNotUpdateCalendar.
  ///
  /// In en, this message translates to:
  /// **'Could not update calendar entry.'**
  String get couldNotUpdateCalendar;

  /// No description provided for @couldNotOpenCalendar.
  ///
  /// In en, this message translates to:
  /// **'Could not open the calendar. Try again.'**
  String get couldNotOpenCalendar;

  /// No description provided for @noEventsToday.
  ///
  /// In en, this message translates to:
  /// **'No events for this day'**
  String get noEventsToday;

  /// No description provided for @searchResults.
  ///
  /// In en, this message translates to:
  /// **'Search results'**
  String get searchResults;

  /// No description provided for @hourAccessibility.
  ///
  /// In en, this message translates to:
  /// **'Hour, 24-hour format'**
  String get hourAccessibility;

  /// No description provided for @minuteAccessibility.
  ///
  /// In en, this message translates to:
  /// **'Minute, five-minute increments'**
  String get minuteAccessibility;

  /// No description provided for @checkingAvailability.
  ///
  /// In en, this message translates to:
  /// **'Checking current availability...'**
  String get checkingAvailability;

  /// No description provided for @addUnavailablePeriod.
  ///
  /// In en, this message translates to:
  /// **'Add unavailable period'**
  String get addUnavailablePeriod;

  /// No description provided for @couldNotLoadPeriods.
  ///
  /// In en, this message translates to:
  /// **'Could not load periods.'**
  String get couldNotLoadPeriods;

  /// No description provided for @noUnavailablePeriods.
  ///
  /// In en, this message translates to:
  /// **'No unavailable periods'**
  String get noUnavailablePeriods;

  /// No description provided for @editPeriod.
  ///
  /// In en, this message translates to:
  /// **'Edit period'**
  String get editPeriod;

  /// No description provided for @deletePeriod.
  ///
  /// In en, this message translates to:
  /// **'Delete period'**
  String get deletePeriod;

  /// No description provided for @deleteUnavailablePeriod.
  ///
  /// In en, this message translates to:
  /// **'Delete unavailable period?'**
  String get deleteUnavailablePeriod;

  /// No description provided for @findJobs.
  ///
  /// In en, this message translates to:
  /// **'Find jobs'**
  String get findJobs;

  /// No description provided for @sendRequest.
  ///
  /// In en, this message translates to:
  /// **'Send request'**
  String get sendRequest;

  /// No description provided for @closeVoiceSearch.
  ///
  /// In en, this message translates to:
  /// **'Close voice search'**
  String get closeVoiceSearch;

  /// No description provided for @voiceCorrect.
  ///
  /// In en, this message translates to:
  /// **'Is this correct?'**
  String get voiceCorrect;

  /// No description provided for @voiceFindJobs.
  ///
  /// In en, this message translates to:
  /// **'Yes, find jobs'**
  String get voiceFindJobs;

  /// No description provided for @change.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get change;

  /// No description provided for @voiceSessionEnded.
  ///
  /// In en, this message translates to:
  /// **'Voice session ended. Close and reopen to try again.'**
  String get voiceSessionEnded;

  /// No description provided for @voiceRecording.
  ///
  /// In en, this message translates to:
  /// **'Recording. Release to search'**
  String get voiceRecording;

  /// No description provided for @holdMicrophone.
  ///
  /// In en, this message translates to:
  /// **'Hold microphone to speak'**
  String get holdMicrophone;

  /// No description provided for @cancelRecording.
  ///
  /// In en, this message translates to:
  /// **'Cancel recording'**
  String get cancelRecording;

  /// No description provided for @voiceLimitReached.
  ///
  /// In en, this message translates to:
  /// **'Voice limit reached. Use normal job search.'**
  String get voiceLimitReached;

  /// No description provided for @voicePrivacy.
  ///
  /// In en, this message translates to:
  /// **'Voice search is used only to understand your job search and is not saved.'**
  String get voicePrivacy;

  /// No description provided for @normalSearch.
  ///
  /// In en, this message translates to:
  /// **'Use normal job search'**
  String get normalSearch;

  /// No description provided for @dictationHelp.
  ///
  /// In en, this message translates to:
  /// **'Hold the microphone, then release to insert editable text.'**
  String get dictationHelp;

  /// No description provided for @dictationRecording.
  ///
  /// In en, this message translates to:
  /// **'Recording. Release to insert text'**
  String get dictationRecording;

  /// No description provided for @holdDictation.
  ///
  /// In en, this message translates to:
  /// **'Hold microphone to dictate'**
  String get holdDictation;

  /// No description provided for @createTeam.
  ///
  /// In en, this message translates to:
  /// **'Create team'**
  String get createTeam;

  /// No description provided for @teamCreated.
  ///
  /// In en, this message translates to:
  /// **'Team created'**
  String get teamCreated;

  /// No description provided for @teamName.
  ///
  /// In en, this message translates to:
  /// **'Team name'**
  String get teamName;

  /// No description provided for @teamDescription.
  ///
  /// In en, this message translates to:
  /// **'Team description'**
  String get teamDescription;

  /// No description provided for @teamContacts.
  ///
  /// In en, this message translates to:
  /// **'Team contacts'**
  String get teamContacts;

  /// No description provided for @workerTeams.
  ///
  /// In en, this message translates to:
  /// **'Worker Teams'**
  String get workerTeams;

  /// No description provided for @noWorkerTeams.
  ///
  /// In en, this message translates to:
  /// **'No worker teams yet'**
  String get noWorkerTeams;

  /// No description provided for @noTeamDescription.
  ///
  /// In en, this message translates to:
  /// **'No team description yet'**
  String get noTeamDescription;

  /// No description provided for @noTeamPortfolio.
  ///
  /// In en, this message translates to:
  /// **'No team portfolio yet'**
  String get noTeamPortfolio;

  /// No description provided for @noMembers.
  ///
  /// In en, this message translates to:
  /// **'No members yet'**
  String get noMembers;

  /// No description provided for @noContacts.
  ///
  /// In en, this message translates to:
  /// **'No contacts yet'**
  String get noContacts;

  /// No description provided for @noContactDetails.
  ///
  /// In en, this message translates to:
  /// **'No contact details available'**
  String get noContactDetails;

  /// No description provided for @teamLeaderContact.
  ///
  /// In en, this message translates to:
  /// **'Team leader contact'**
  String get teamLeaderContact;

  /// No description provided for @teamMemberAdded.
  ///
  /// In en, this message translates to:
  /// **'Team member added'**
  String get teamMemberAdded;

  /// No description provided for @couldNotAddTeamMember.
  ///
  /// In en, this message translates to:
  /// **'Could not add team member'**
  String get couldNotAddTeamMember;

  /// No description provided for @removeFromTeam.
  ///
  /// In en, this message translates to:
  /// **'Remove from team'**
  String get removeFromTeam;

  /// No description provided for @removeWorkerConfirm.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to remove this worker from the team?'**
  String get removeWorkerConfirm;

  /// No description provided for @workerRemoved.
  ///
  /// In en, this message translates to:
  /// **'Worker removed from team'**
  String get workerRemoved;

  /// No description provided for @couldNotRemoveWorker.
  ///
  /// In en, this message translates to:
  /// **'Could not remove worker from team'**
  String get couldNotRemoveWorker;

  /// No description provided for @leaveTeam.
  ///
  /// In en, this message translates to:
  /// **'Leave team'**
  String get leaveTeam;

  /// No description provided for @leaveTeamConfirm.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to leave this team?'**
  String get leaveTeamConfirm;

  /// No description provided for @leave.
  ///
  /// In en, this message translates to:
  /// **'Leave'**
  String get leave;

  /// No description provided for @deleteTeam.
  ///
  /// In en, this message translates to:
  /// **'Delete team'**
  String get deleteTeam;

  /// No description provided for @deleteTeamConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this team permanently? This cannot be undone, but existing applications and chats will not be automatically deleted.'**
  String get deleteTeamConfirm;

  /// No description provided for @memberActions.
  ///
  /// In en, this message translates to:
  /// **'Member actions'**
  String get memberActions;

  /// No description provided for @addMember.
  ///
  /// In en, this message translates to:
  /// **'Add member'**
  String get addMember;

  /// No description provided for @addTeamMember.
  ///
  /// In en, this message translates to:
  /// **'Add team member'**
  String get addTeamMember;

  /// No description provided for @backToTeam.
  ///
  /// In en, this message translates to:
  /// **'Back to team'**
  String get backToTeam;

  /// No description provided for @nicknameOrPhone.
  ///
  /// In en, this message translates to:
  /// **'Nickname or phone'**
  String get nicknameOrPhone;

  /// No description provided for @workerNicknameOrPhone.
  ///
  /// In en, this message translates to:
  /// **'Worker nickname or phone number'**
  String get workerNicknameOrPhone;

  /// No description provided for @positionTeamAvatar.
  ///
  /// In en, this message translates to:
  /// **'Position team avatar'**
  String get positionTeamAvatar;

  /// No description provided for @editDescription.
  ///
  /// In en, this message translates to:
  /// **'Edit description'**
  String get editDescription;

  /// No description provided for @couldNotCreateTeam.
  ///
  /// In en, this message translates to:
  /// **'Could not create team'**
  String get couldNotCreateTeam;

  /// No description provided for @reviewWorker.
  ///
  /// In en, this message translates to:
  /// **'Review Worker'**
  String get reviewWorker;

  /// No description provided for @rateWorker.
  ///
  /// In en, this message translates to:
  /// **'Rate the worker'**
  String get rateWorker;

  /// No description provided for @leaveReview.
  ///
  /// In en, this message translates to:
  /// **'Leave a review'**
  String get leaveReview;

  /// No description provided for @submitReview.
  ///
  /// In en, this message translates to:
  /// **'Submit review'**
  String get submitReview;

  /// No description provided for @writtenReview.
  ///
  /// In en, this message translates to:
  /// **'Written review'**
  String get writtenReview;

  /// No description provided for @requestReview.
  ///
  /// In en, this message translates to:
  /// **'Request a review'**
  String get requestReview;

  /// No description provided for @viewReviews.
  ///
  /// In en, this message translates to:
  /// **'View reviews'**
  String get viewReviews;

  /// No description provided for @closeReviews.
  ///
  /// In en, this message translates to:
  /// **'Close reviews'**
  String get closeReviews;

  /// No description provided for @couldNotLoadReviews.
  ///
  /// In en, this message translates to:
  /// **'Could not load reviews'**
  String get couldNotLoadReviews;

  /// No description provided for @couldNotLoadReviewRequests.
  ///
  /// In en, this message translates to:
  /// **'Could not load review requests. Retry'**
  String get couldNotLoadReviewRequests;

  /// No description provided for @noEligibleReview.
  ///
  /// In en, this message translates to:
  /// **'No eligible completed or accepted work relationships were found.'**
  String get noEligibleReview;

  /// No description provided for @chooseReviewCompany.
  ///
  /// In en, this message translates to:
  /// **'Choose a company from confirmed work engagements.'**
  String get chooseReviewCompany;

  /// No description provided for @employerReview.
  ///
  /// In en, this message translates to:
  /// **'Employer review'**
  String get employerReview;

  /// No description provided for @reviewHint.
  ///
  /// In en, this message translates to:
  /// **'Quality of work, reliability and communication'**
  String get reviewHint;

  /// No description provided for @reviewPrivacy.
  ///
  /// In en, this message translates to:
  /// **'This review is private until you choose Publish on my profile.'**
  String get reviewPrivacy;

  /// No description provided for @decline.
  ///
  /// In en, this message translates to:
  /// **'Decline'**
  String get decline;

  /// No description provided for @publishReview.
  ///
  /// In en, this message translates to:
  /// **'Publish on my profile'**
  String get publishReview;

  /// No description provided for @billingRequired.
  ///
  /// In en, this message translates to:
  /// **'Billing required'**
  String get billingRequired;

  /// No description provided for @openBilling.
  ///
  /// In en, this message translates to:
  /// **'Open Billing'**
  String get openBilling;

  /// No description provided for @billingEmail.
  ///
  /// In en, this message translates to:
  /// **'Billing email'**
  String get billingEmail;

  /// No description provided for @companyBillingEmail.
  ///
  /// In en, this message translates to:
  /// **'Company billing email *'**
  String get companyBillingEmail;

  /// No description provided for @billingEmailHelp.
  ///
  /// In en, this message translates to:
  /// **'Direct Debit and billing notices will use this email.'**
  String get billingEmailHelp;

  /// No description provided for @billingEmailStatus.
  ///
  /// In en, this message translates to:
  /// **'Billing email status'**
  String get billingEmailStatus;

  /// No description provided for @billingStatus.
  ///
  /// In en, this message translates to:
  /// **'Billing status'**
  String get billingStatus;

  /// No description provided for @paymentStatus.
  ///
  /// In en, this message translates to:
  /// **'Payment status'**
  String get paymentStatus;

  /// No description provided for @subscriptionStatus.
  ///
  /// In en, this message translates to:
  /// **'Subscription status'**
  String get subscriptionStatus;

  /// No description provided for @nextBillingDate.
  ///
  /// In en, this message translates to:
  /// **'Next billing date'**
  String get nextBillingDate;

  /// No description provided for @trialActive.
  ///
  /// In en, this message translates to:
  /// **'Trial active'**
  String get trialActive;

  /// No description provided for @trialStatus.
  ///
  /// In en, this message translates to:
  /// **'Trial status'**
  String get trialStatus;

  /// No description provided for @trialEndDate.
  ///
  /// In en, this message translates to:
  /// **'Trial end date'**
  String get trialEndDate;

  /// No description provided for @trialDaysLeft.
  ///
  /// In en, this message translates to:
  /// **'Trial days left'**
  String get trialDaysLeft;

  /// No description provided for @currentPlan.
  ///
  /// In en, this message translates to:
  /// **'Current plan'**
  String get currentPlan;

  /// No description provided for @pendingPlan.
  ///
  /// In en, this message translates to:
  /// **'Pending plan'**
  String get pendingPlan;

  /// No description provided for @vacancySlotLimit.
  ///
  /// In en, this message translates to:
  /// **'Vacancy slot limit'**
  String get vacancySlotLimit;

  /// No description provided for @usedSlots.
  ///
  /// In en, this message translates to:
  /// **'Used slots'**
  String get usedSlots;

  /// No description provided for @availableSlots.
  ///
  /// In en, this message translates to:
  /// **'Available slots'**
  String get availableSlots;

  /// No description provided for @setupDirectDebit.
  ///
  /// In en, this message translates to:
  /// **'Set up Direct Debit'**
  String get setupDirectDebit;

  /// No description provided for @replaceDirectDebit.
  ///
  /// In en, this message translates to:
  /// **'Replace Direct Debit'**
  String get replaceDirectDebit;

  /// No description provided for @cancelDirectDebit.
  ///
  /// In en, this message translates to:
  /// **'Cancel Direct Debit'**
  String get cancelDirectDebit;

  /// No description provided for @cancelDirectDebitQuestion.
  ///
  /// In en, this message translates to:
  /// **'Cancel Direct Debit?'**
  String get cancelDirectDebitQuestion;

  /// No description provided for @cancelSubscription.
  ///
  /// In en, this message translates to:
  /// **'Cancel subscription?'**
  String get cancelSubscription;

  /// No description provided for @billingRecovery.
  ///
  /// In en, this message translates to:
  /// **'New vacancy publishing will pause while Direct Debit is restored. Existing live vacancies stay visible during the 3 day recovery window.'**
  String get billingRecovery;

  /// No description provided for @notification.
  ///
  /// In en, this message translates to:
  /// **'Notification'**
  String get notification;

  /// No description provided for @collapse.
  ///
  /// In en, this message translates to:
  /// **'Collapse'**
  String get collapse;

  /// No description provided for @allNotifications.
  ///
  /// In en, this message translates to:
  /// **'All notifications'**
  String get allNotifications;

  /// No description provided for @notificationControls.
  ///
  /// In en, this message translates to:
  /// **'Choose which phone alerts, sounds and app badge counts are enabled for this account.'**
  String get notificationControls;

  /// No description provided for @pushMaster.
  ///
  /// In en, this message translates to:
  /// **'Master switch for phone push alerts.'**
  String get pushMaster;

  /// No description provided for @jobAlerts.
  ///
  /// In en, this message translates to:
  /// **'Job alerts'**
  String get jobAlerts;

  /// No description provided for @jobAlertsInfo.
  ///
  /// In en, this message translates to:
  /// **'New matching jobs and job updates.'**
  String get jobAlertsInfo;

  /// No description provided for @applicationUpdates.
  ///
  /// In en, this message translates to:
  /// **'Application updates'**
  String get applicationUpdates;

  /// No description provided for @applicationUpdatesInfo.
  ///
  /// In en, this message translates to:
  /// **'Application status changes and decisions.'**
  String get applicationUpdatesInfo;

  /// No description provided for @offersAlertsInfo.
  ///
  /// In en, this message translates to:
  /// **'New offers, accepted offers and rejected offers.'**
  String get offersAlertsInfo;

  /// No description provided for @messagesChats.
  ///
  /// In en, this message translates to:
  /// **'Messages and chats'**
  String get messagesChats;

  /// No description provided for @messagesChatsInfo.
  ///
  /// In en, this message translates to:
  /// **'Unread chat message alerts.'**
  String get messagesChatsInfo;

  /// No description provided for @adminMessages.
  ///
  /// In en, this message translates to:
  /// **'Admin messages'**
  String get adminMessages;

  /// No description provided for @adminMessagesInfo.
  ///
  /// In en, this message translates to:
  /// **'Inbox from Admin and official notices.'**
  String get adminMessagesInfo;

  /// No description provided for @billingNotifications.
  ///
  /// In en, this message translates to:
  /// **'Billing notifications'**
  String get billingNotifications;

  /// No description provided for @billingNotificationsInfo.
  ///
  /// In en, this message translates to:
  /// **'Invoices, payment reminders and plan updates.'**
  String get billingNotificationsInfo;

  /// No description provided for @supportReplies.
  ///
  /// In en, this message translates to:
  /// **'Support replies'**
  String get supportReplies;

  /// No description provided for @supportRepliesInfo.
  ///
  /// In en, this message translates to:
  /// **'Replies and updates for support requests.'**
  String get supportRepliesInfo;

  /// No description provided for @policyUpdates.
  ///
  /// In en, this message translates to:
  /// **'Policy/document updates'**
  String get policyUpdates;

  /// No description provided for @policyUpdatesInfo.
  ///
  /// In en, this message translates to:
  /// **'Required legal document and policy updates.'**
  String get policyUpdatesInfo;

  /// No description provided for @sound.
  ///
  /// In en, this message translates to:
  /// **'Sound'**
  String get sound;

  /// No description provided for @soundInfo.
  ///
  /// In en, this message translates to:
  /// **'Play sound for eligible push notifications.'**
  String get soundInfo;

  /// No description provided for @badgeCounts.
  ///
  /// In en, this message translates to:
  /// **'Badge counts'**
  String get badgeCounts;

  /// No description provided for @badgeCountsInfo.
  ///
  /// In en, this message translates to:
  /// **'Show unread count on the app icon when supported.'**
  String get badgeCountsInfo;

  /// No description provided for @deleteSubscription.
  ///
  /// In en, this message translates to:
  /// **'Delete subscription'**
  String get deleteSubscription;

  /// No description provided for @deleteSubscriptionQuestion.
  ///
  /// In en, this message translates to:
  /// **'Delete subscription?'**
  String get deleteSubscriptionQuestion;

  /// No description provided for @subscriptionStops.
  ///
  /// In en, this message translates to:
  /// **'This job subscription will stop sending matching job alerts.'**
  String get subscriptionStops;

  /// No description provided for @incoming.
  ///
  /// In en, this message translates to:
  /// **'Incoming'**
  String get incoming;

  /// No description provided for @adminMail.
  ///
  /// In en, this message translates to:
  /// **'Admin mail'**
  String get adminMail;

  /// No description provided for @mailActions.
  ///
  /// In en, this message translates to:
  /// **'Mail actions'**
  String get mailActions;

  /// No description provided for @replyToAdmin.
  ///
  /// In en, this message translates to:
  /// **'Reply to Admin'**
  String get replyToAdmin;

  /// No description provided for @writeReply.
  ///
  /// In en, this message translates to:
  /// **'Write your reply'**
  String get writeReply;

  /// No description provided for @hold.
  ///
  /// In en, this message translates to:
  /// **'Hold'**
  String get hold;

  /// No description provided for @holdWorker.
  ///
  /// In en, this message translates to:
  /// **'Hold worker profile'**
  String get holdWorker;

  /// No description provided for @holdEmployer.
  ///
  /// In en, this message translates to:
  /// **'Hold employer profile'**
  String get holdEmployer;

  /// No description provided for @holdProfileReason.
  ///
  /// In en, this message translates to:
  /// **'Explain why this profile is temporarily suspended'**
  String get holdProfileReason;

  /// No description provided for @holdVacancyReason.
  ///
  /// In en, this message translates to:
  /// **'Explain why this vacancy is temporarily suspended'**
  String get holdVacancyReason;

  /// No description provided for @profileSuspended.
  ///
  /// In en, this message translates to:
  /// **'Profile temporarily suspended'**
  String get profileSuspended;

  /// No description provided for @vacancySuspended.
  ///
  /// In en, this message translates to:
  /// **'Vacancy temporarily suspended'**
  String get vacancySuspended;

  /// No description provided for @holdVacancy.
  ///
  /// In en, this message translates to:
  /// **'Hold vacancy'**
  String get holdVacancy;

  /// No description provided for @restoreVacancy.
  ///
  /// In en, this message translates to:
  /// **'Restore vacancy'**
  String get restoreVacancy;

  /// No description provided for @active.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get active;

  /// No description provided for @inactive.
  ///
  /// In en, this message translates to:
  /// **'Inactive'**
  String get inactive;

  /// No description provided for @closed.
  ///
  /// In en, this message translates to:
  /// **'Closed'**
  String get closed;

  /// No description provided for @negotiation.
  ///
  /// In en, this message translates to:
  /// **'Negotiation'**
  String get negotiation;

  /// No description provided for @inReview.
  ///
  /// In en, this message translates to:
  /// **'In Review'**
  String get inReview;

  /// No description provided for @all.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get all;

  /// No description provided for @notLoggedIn.
  ///
  /// In en, this message translates to:
  /// **'Not logged in'**
  String get notLoggedIn;

  /// No description provided for @noTeamPhotos.
  ///
  /// In en, this message translates to:
  /// **'No team photos yet'**
  String get noTeamPhotos;

  /// No description provided for @noTeamContact.
  ///
  /// In en, this message translates to:
  /// **'No team contact available'**
  String get noTeamContact;

  /// No description provided for @teamDeleted.
  ///
  /// In en, this message translates to:
  /// **'Team deleted'**
  String get teamDeleted;

  /// No description provided for @teamUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Team is no longer available.'**
  String get teamUnavailable;

  /// No description provided for @noPortfolio.
  ///
  /// In en, this message translates to:
  /// **'No portfolio yet'**
  String get noPortfolio;

  /// No description provided for @companyNotFound.
  ///
  /// In en, this message translates to:
  /// **'Company not found'**
  String get companyNotFound;

  /// No description provided for @couldNotCrop.
  ///
  /// In en, this message translates to:
  /// **'Could not crop avatar image'**
  String get couldNotCrop;

  /// No description provided for @couldNotLoadPortfolio.
  ///
  /// In en, this message translates to:
  /// **'Could not load portfolio'**
  String get couldNotLoadPortfolio;

  /// No description provided for @couldNotLoadSavedJobs.
  ///
  /// In en, this message translates to:
  /// **'Could not load saved jobs'**
  String get couldNotLoadSavedJobs;

  /// No description provided for @couldNotLoadInbox.
  ///
  /// In en, this message translates to:
  /// **'Could not load inbox messages'**
  String get couldNotLoadInbox;

  /// No description provided for @couldNotLoadThread.
  ///
  /// In en, this message translates to:
  /// **'Could not load message thread'**
  String get couldNotLoadThread;

  /// No description provided for @billingRefreshed.
  ///
  /// In en, this message translates to:
  /// **'Billing status refreshed'**
  String get billingRefreshed;

  /// No description provided for @couldNotRefreshBilling.
  ///
  /// In en, this message translates to:
  /// **'Could not refresh billing status'**
  String get couldNotRefreshBilling;

  /// No description provided for @billingPlanUpdated.
  ///
  /// In en, this message translates to:
  /// **'Billing plan updated'**
  String get billingPlanUpdated;

  /// No description provided for @couldNotChangePlan.
  ///
  /// In en, this message translates to:
  /// **'Could not change billing plan'**
  String get couldNotChangePlan;

  /// No description provided for @couldNotSetupDebit.
  ///
  /// In en, this message translates to:
  /// **'Could not start Direct Debit setup'**
  String get couldNotSetupDebit;

  /// No description provided for @couldNotDiscardRegistration.
  ///
  /// In en, this message translates to:
  /// **'Could not discard registration. Try again.'**
  String get couldNotDiscardRegistration;

  /// No description provided for @couldNotSaveConsent.
  ///
  /// In en, this message translates to:
  /// **'Could not save legal acceptance. Please try again.'**
  String get couldNotSaveConsent;

  /// No description provided for @couldNotCall.
  ///
  /// In en, this message translates to:
  /// **'Could not start phone call'**
  String get couldNotCall;

  /// No description provided for @enterEmailPassword.
  ///
  /// In en, this message translates to:
  /// **'Enter email and password'**
  String get enterEmailPassword;

  /// No description provided for @validEmail.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email'**
  String get validEmail;

  /// No description provided for @enterPhone.
  ///
  /// In en, this message translates to:
  /// **'Enter phone number'**
  String get enterPhone;

  /// No description provided for @alreadyApplied.
  ///
  /// In en, this message translates to:
  /// **'You already applied'**
  String get alreadyApplied;

  /// No description provided for @couldNotManageTeam.
  ///
  /// In en, this message translates to:
  /// **'Sign in again to manage this team'**
  String get couldNotManageTeam;

  /// No description provided for @authUsePassword.
  ///
  /// In en, this message translates to:
  /// **'Use Firebase email and password. This remains available as a safe fallback.'**
  String get authUsePassword;

  /// No description provided for @authUseSession.
  ///
  /// In en, this message translates to:
  /// **'Show an Enter button on launch when your Firebase session is still valid. Password remains the fallback.'**
  String get authUseSession;

  /// No description provided for @authBiometricHint.
  ///
  /// In en, this message translates to:
  /// **'Validates Face ID / Touch ID availability and keeps password login as fallback.'**
  String get authBiometricHint;

  /// No description provided for @notificationsSettings.
  ///
  /// In en, this message translates to:
  /// **'Notification settings'**
  String get notificationsSettings;

  /// No description provided for @authSettings.
  ///
  /// In en, this message translates to:
  /// **'Authentication settings'**
  String get authSettings;

  /// No description provided for @searchExample.
  ///
  /// In en, this message translates to:
  /// **'Dryliner in Manchester from 14 October'**
  String get searchExample;

  /// No description provided for @askStroyka.
  ///
  /// In en, this message translates to:
  /// **'Ask STROYKA'**
  String get askStroyka;

  /// No description provided for @numberApplications.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 application} other{{count} applications}}'**
  String numberApplications(int count);

  /// No description provided for @applicationsLoading.
  ///
  /// In en, this message translates to:
  /// **'Applications: ...'**
  String get applicationsLoading;

  /// No description provided for @applyParsed.
  ///
  /// In en, this message translates to:
  /// **'Apply Parsed Text'**
  String get applyParsed;

  /// No description provided for @emailRecoveryHelp.
  ///
  /// In en, this message translates to:
  /// **'Email recovery uses Firebase secure password reset. SMS recovery will be enabled when a phone verification provider is configured.'**
  String get emailRecoveryHelp;

  /// No description provided for @englishParser.
  ///
  /// In en, this message translates to:
  /// **'English-only parser. Imported content is plain text and can be edited before publishing.'**
  String get englishParser;

  /// No description provided for @manualFields.
  ///
  /// In en, this message translates to:
  /// **'Manual fields still required'**
  String get manualFields;

  /// No description provided for @previewImportedJob.
  ///
  /// In en, this message translates to:
  /// **'Preview Parsed Vacancy'**
  String get previewImportedJob;

  /// No description provided for @confirmImportedRole.
  ///
  /// In en, this message translates to:
  /// **'The role is not selected automatically. Please confirm it manually on the job form.'**
  String get confirmImportedRole;

  /// No description provided for @nicknameHelp.
  ///
  /// In en, this message translates to:
  /// **'Used by teammates to add you to a team'**
  String get nicknameHelp;

  /// No description provided for @teamSkillsHint.
  ///
  /// In en, this message translates to:
  /// **'Team skills, trades, availability, typical projects'**
  String get teamSkillsHint;

  /// No description provided for @skillsHint.
  ///
  /// In en, this message translates to:
  /// **'Trades, skills, availability, typical projects'**
  String get skillsHint;

  /// No description provided for @requirementsHint.
  ///
  /// In en, this message translates to:
  /// **'Experience, skills, right to work, references'**
  String get requirementsHint;

  /// No description provided for @jobDocumentsHint.
  ///
  /// In en, this message translates to:
  /// **'CSCS, PPE, certifications, tools, documents'**
  String get jobDocumentsHint;

  /// No description provided for @mainSkillsHint.
  ///
  /// In en, this message translates to:
  /// **'Main skills, project types, responsibilities'**
  String get mainSkillsHint;

  /// No description provided for @permitHint.
  ///
  /// In en, this message translates to:
  /// **'CSCS, right to work, driving licence, permits'**
  String get permitHint;

  /// No description provided for @educationHint.
  ///
  /// In en, this message translates to:
  /// **'Courses, college, training'**
  String get educationHint;

  /// No description provided for @qualificationHint.
  ///
  /// In en, this message translates to:
  /// **'NVQ, trade qualifications, specialist skills'**
  String get qualificationHint;

  /// No description provided for @certificationHint.
  ///
  /// In en, this message translates to:
  /// **'CSCS, IPAF, PASMA, First Aid, asbestos awareness'**
  String get certificationHint;

  /// No description provided for @previousWorkHint.
  ///
  /// In en, this message translates to:
  /// **'Previous projects, employers, responsibilities'**
  String get previousWorkHint;

  /// No description provided for @referenceHint.
  ///
  /// In en, this message translates to:
  /// **'Company, site manager, supervisor'**
  String get referenceHint;

  /// No description provided for @makeOfferVariant.
  ///
  /// In en, this message translates to:
  /// **'Make Offer'**
  String get makeOfferVariant;

  /// No description provided for @withdrawApplicationVariant.
  ///
  /// In en, this message translates to:
  /// **'Withdraw Application'**
  String get withdrawApplicationVariant;

  /// No description provided for @acceptOfferVariant.
  ///
  /// In en, this message translates to:
  /// **'Accept Offer'**
  String get acceptOfferVariant;

  /// No description provided for @rejectOfferVariant.
  ///
  /// In en, this message translates to:
  /// **'Reject Offer'**
  String get rejectOfferVariant;

  /// No description provided for @offerAcceptedVariant.
  ///
  /// In en, this message translates to:
  /// **'Offer accepted.'**
  String get offerAcceptedVariant;

  /// No description provided for @forgotPasswordVariant.
  ///
  /// In en, this message translates to:
  /// **'Forgot Password?'**
  String get forgotPasswordVariant;

  /// No description provided for @addToCalendarVariant.
  ///
  /// In en, this message translates to:
  /// **'Add to calendar'**
  String get addToCalendarVariant;

  /// No description provided for @couldNotRemoveWorkerVariant.
  ///
  /// In en, this message translates to:
  /// **'Could not remove worker from team.'**
  String get couldNotRemoveWorkerVariant;

  /// No description provided for @jobDescriptionVariant.
  ///
  /// In en, this message translates to:
  /// **'Job Description'**
  String get jobDescriptionVariant;

  /// No description provided for @additionalInformationVariant.
  ///
  /// In en, this message translates to:
  /// **'Additional Information'**
  String get additionalInformationVariant;

  /// No description provided for @chooseBackgroundVariant.
  ///
  /// In en, this message translates to:
  /// **'Choose Background'**
  String get chooseBackgroundVariant;

  /// No description provided for @chooseAvatarVariant.
  ///
  /// In en, this message translates to:
  /// **'Choose Avatar'**
  String get chooseAvatarVariant;

  /// No description provided for @deleteAccountVariant.
  ///
  /// In en, this message translates to:
  /// **'Delete account'**
  String get deleteAccountVariant;

  /// No description provided for @teamNotFound.
  ///
  /// In en, this message translates to:
  /// **'Team not found'**
  String get teamNotFound;

  /// No description provided for @noApplicants.
  ///
  /// In en, this message translates to:
  /// **'No applicants yet'**
  String get noApplicants;

  /// No description provided for @offerCalendarAdded.
  ///
  /// In en, this message translates to:
  /// **'Offer added to calendar'**
  String get offerCalendarAdded;

  /// No description provided for @calendarReadableDate.
  ///
  /// In en, this message translates to:
  /// **'Enter the start date in a calendar-readable format'**
  String get calendarReadableDate;

  /// No description provided for @workersInactive.
  ///
  /// In en, this message translates to:
  /// **'Some selected workers are no longer active.'**
  String get workersInactive;

  /// No description provided for @selectWorkers.
  ///
  /// In en, this message translates to:
  /// **'Please select workers first.'**
  String get selectWorkers;

  /// No description provided for @noTeamsFound.
  ///
  /// In en, this message translates to:
  /// **'No teams found'**
  String get noTeamsFound;

  /// No description provided for @teamMembers.
  ///
  /// In en, this message translates to:
  /// **'Team members'**
  String get teamMembers;

  /// No description provided for @deselectAll.
  ///
  /// In en, this message translates to:
  /// **'Deselect All'**
  String get deselectAll;

  /// No description provided for @selectAll.
  ///
  /// In en, this message translates to:
  /// **'Select All'**
  String get selectAll;

  /// No description provided for @emptyMessage.
  ///
  /// In en, this message translates to:
  /// **'Message cannot be empty'**
  String get emptyMessage;

  /// No description provided for @nothingToCopy.
  ///
  /// In en, this message translates to:
  /// **'Nothing to copy'**
  String get nothingToCopy;

  /// No description provided for @copied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get copied;

  /// No description provided for @nothingToForward.
  ///
  /// In en, this message translates to:
  /// **'Nothing to forward'**
  String get nothingToForward;

  /// No description provided for @messageForwarded.
  ///
  /// In en, this message translates to:
  /// **'Message forwarded'**
  String get messageForwarded;

  /// No description provided for @couldNotForward.
  ///
  /// In en, this message translates to:
  /// **'Could not forward message'**
  String get couldNotForward;

  /// No description provided for @recipientDeleted.
  ///
  /// In en, this message translates to:
  /// **'Message cannot be sent. This user has deleted their profile.'**
  String get recipientDeleted;

  /// No description provided for @couldNotUploadAttachment.
  ///
  /// In en, this message translates to:
  /// **'Could not upload attachment. Please try again.'**
  String get couldNotUploadAttachment;

  /// No description provided for @couldNotSendMessage.
  ///
  /// In en, this message translates to:
  /// **'Could not send message'**
  String get couldNotSendMessage;

  /// No description provided for @couldNotReadFile.
  ///
  /// In en, this message translates to:
  /// **'Could not read selected file'**
  String get couldNotReadFile;

  /// No description provided for @couldNotSelectPhoto.
  ///
  /// In en, this message translates to:
  /// **'Could not select photo'**
  String get couldNotSelectPhoto;

  /// No description provided for @couldNotSelectVideo.
  ///
  /// In en, this message translates to:
  /// **'Could not select video'**
  String get couldNotSelectVideo;

  /// No description provided for @couldNotSelectFile.
  ///
  /// In en, this message translates to:
  /// **'Could not select file'**
  String get couldNotSelectFile;

  /// No description provided for @microphoneRequired.
  ///
  /// In en, this message translates to:
  /// **'Microphone permission is required'**
  String get microphoneRequired;

  /// No description provided for @couldNotStartRecording.
  ///
  /// In en, this message translates to:
  /// **'Could not start recording'**
  String get couldNotStartRecording;

  /// No description provided for @couldNotReadRecording.
  ///
  /// In en, this message translates to:
  /// **'Could not read voice recording'**
  String get couldNotReadRecording;

  /// No description provided for @couldNotSendVoice.
  ///
  /// In en, this message translates to:
  /// **'Could not send voice message'**
  String get couldNotSendVoice;

  /// No description provided for @forwarded.
  ///
  /// In en, this message translates to:
  /// **'Forwarded'**
  String get forwarded;

  /// No description provided for @noPhone.
  ///
  /// In en, this message translates to:
  /// **'No phone number available'**
  String get noPhone;

  /// No description provided for @online.
  ///
  /// In en, this message translates to:
  /// **'Online'**
  String get online;

  /// No description provided for @noMessages.
  ///
  /// In en, this message translates to:
  /// **'No messages yet.'**
  String get noMessages;

  /// No description provided for @emailVerified.
  ///
  /// In en, this message translates to:
  /// **'Email verified'**
  String get emailVerified;

  /// No description provided for @verificationEmailSent.
  ///
  /// In en, this message translates to:
  /// **'Verification email sent'**
  String get verificationEmailSent;

  /// No description provided for @emailPending.
  ///
  /// In en, this message translates to:
  /// **'Email verification is still pending.'**
  String get emailPending;

  /// No description provided for @phoneVerified.
  ///
  /// In en, this message translates to:
  /// **'Phone verified'**
  String get phoneVerified;

  /// No description provided for @couldNotRemoveCompanyPhoto.
  ///
  /// In en, this message translates to:
  /// **'Could not remove company photo'**
  String get couldNotRemoveCompanyPhoto;

  /// No description provided for @selectAtLeastOneTrade.
  ///
  /// In en, this message translates to:
  /// **'Select at least one trade.'**
  String get selectAtLeastOneTrade;

  /// No description provided for @enterName.
  ///
  /// In en, this message translates to:
  /// **'Enter your name'**
  String get enterName;

  /// No description provided for @enterCompanyName.
  ///
  /// In en, this message translates to:
  /// **'Enter company name'**
  String get enterCompanyName;

  /// No description provided for @enterFullName.
  ///
  /// In en, this message translates to:
  /// **'Enter your first and last name.'**
  String get enterFullName;

  /// No description provided for @acceptLegalFirst.
  ///
  /// In en, this message translates to:
  /// **'Please accept required legal documents first.'**
  String get acceptLegalFirst;

  /// No description provided for @companyProfileIntro.
  ///
  /// In en, this message translates to:
  /// **'Completing your profile helps workers understand your company and reliability, and can improve your chances of finding suitable people.'**
  String get companyProfileIntro;

  /// No description provided for @workerProfileIntro.
  ///
  /// In en, this message translates to:
  /// **'Completing your profile helps employers understand your experience and reliability, and can improve your chances of receiving suitable opportunities.'**
  String get workerProfileIntro;

  /// No description provided for @changeBackground.
  ///
  /// In en, this message translates to:
  /// **'Change background'**
  String get changeBackground;

  /// No description provided for @discardWarn.
  ///
  /// In en, this message translates to:
  /// **'Unfinished registration data will be lost. Your sign-in identity will remain available.'**
  String get discardWarn;

  /// No description provided for @discardWarnReuse.
  ///
  /// In en, this message translates to:
  /// **'Unfinished registration data will be lost. You can use the same sign-in identity to register again.'**
  String get discardWarnReuse;

  /// No description provided for @discardConnection.
  ///
  /// In en, this message translates to:
  /// **'Could not discard registration. Check your connection and try again.'**
  String get discardConnection;

  /// No description provided for @selectTradeList.
  ///
  /// In en, this message translates to:
  /// **'Select a trade from the list.'**
  String get selectTradeList;

  /// No description provided for @saveRegDetailsError.
  ///
  /// In en, this message translates to:
  /// **'Could not save registration details. Try again.'**
  String get saveRegDetailsError;

  /// No description provided for @companyGallery.
  ///
  /// In en, this message translates to:
  /// **'Company gallery'**
  String get companyGallery;

  /// No description provided for @uploading.
  ///
  /// In en, this message translates to:
  /// **'Uploading...'**
  String get uploading;

  /// No description provided for @emailNotVerified.
  ///
  /// In en, this message translates to:
  /// **'Email not verified'**
  String get emailNotVerified;

  /// No description provided for @sendLink.
  ///
  /// In en, this message translates to:
  /// **'Send link'**
  String get sendLink;

  /// No description provided for @phoneNotVerified.
  ///
  /// In en, this message translates to:
  /// **'Phone not verified'**
  String get phoneNotVerified;

  /// No description provided for @verifyBeforeContinue.
  ///
  /// In en, this message translates to:
  /// **'Verify your email before continuing. Check Inbox and Spam or Junk.'**
  String get verifyBeforeContinue;

  /// No description provided for @verifyPhoneBeforeContinue.
  ///
  /// In en, this message translates to:
  /// **'Verify your phone number before continuing.'**
  String get verifyPhoneBeforeContinue;

  /// No description provided for @continueVerification.
  ///
  /// In en, this message translates to:
  /// **'Continue to verification'**
  String get continueVerification;

  /// No description provided for @completeRegistration.
  ///
  /// In en, this message translates to:
  /// **'Complete registration'**
  String get completeRegistration;

  /// No description provided for @resendCode.
  ///
  /// In en, this message translates to:
  /// **'Resend code'**
  String get resendCode;

  /// No description provided for @noApplications.
  ///
  /// In en, this message translates to:
  /// **'No applications yet'**
  String get noApplications;

  /// No description provided for @teamApplication.
  ///
  /// In en, this message translates to:
  /// **'Team application'**
  String get teamApplication;

  /// No description provided for @vacancyActivated.
  ///
  /// In en, this message translates to:
  /// **'Vacancy activated'**
  String get vacancyActivated;

  /// No description provided for @vacancyMadeInactive.
  ///
  /// In en, this message translates to:
  /// **'Vacancy made inactive'**
  String get vacancyMadeInactive;

  /// No description provided for @vacancyDeleted.
  ///
  /// In en, this message translates to:
  /// **'Vacancy deleted'**
  String get vacancyDeleted;

  /// No description provided for @userNotLoggedIn.
  ///
  /// In en, this message translates to:
  /// **'User not logged in'**
  String get userNotLoggedIn;

  /// No description provided for @couldNotUploadCompanyPhotos.
  ///
  /// In en, this message translates to:
  /// **'Could not upload company photos'**
  String get couldNotUploadCompanyPhotos;

  /// No description provided for @profileUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This profile is temporarily unavailable.'**
  String get profileUnavailable;

  /// No description provided for @restoreProfile.
  ///
  /// In en, this message translates to:
  /// **'Restore Profile'**
  String get restoreProfile;

  /// No description provided for @holdProfile.
  ///
  /// In en, this message translates to:
  /// **'Hold Profile'**
  String get holdProfile;

  /// No description provided for @couldNotLoadVacancies.
  ///
  /// In en, this message translates to:
  /// **'Could not load vacancies'**
  String get couldNotLoadVacancies;

  /// No description provided for @noVacancies.
  ///
  /// In en, this message translates to:
  /// **'No vacancies to display.'**
  String get noVacancies;

  /// No description provided for @addCompanyPhotos.
  ///
  /// In en, this message translates to:
  /// **'Add company photos'**
  String get addCompanyPhotos;

  /// No description provided for @debitSetupOpened.
  ///
  /// In en, this message translates to:
  /// **'Direct Debit setup opened. Return here to refresh status.'**
  String get debitSetupOpened;

  /// No description provided for @debitSetupReturn.
  ///
  /// In en, this message translates to:
  /// **'Direct Debit setup opened. Return here to refresh.'**
  String get debitSetupReturn;

  /// No description provided for @debitCancelRequested.
  ///
  /// In en, this message translates to:
  /// **'Direct Debit cancellation requested'**
  String get debitCancelRequested;

  /// No description provided for @couldNotCancelDebit.
  ///
  /// In en, this message translates to:
  /// **'Could not cancel Direct Debit'**
  String get couldNotCancelDebit;

  /// No description provided for @updatingPlan.
  ///
  /// In en, this message translates to:
  /// **'Updating plan...'**
  String get updatingPlan;

  /// No description provided for @changePlan.
  ///
  /// In en, this message translates to:
  /// **'Change plan'**
  String get changePlan;

  /// No description provided for @openingDebit.
  ///
  /// In en, this message translates to:
  /// **'Opening Direct Debit...'**
  String get openingDebit;

  /// No description provided for @noHiredWorkers.
  ///
  /// In en, this message translates to:
  /// **'No hired workers'**
  String get noHiredWorkers;

  /// No description provided for @acceptLegalContinue.
  ///
  /// In en, this message translates to:
  /// **'Please accept required legal documents to continue'**
  String get acceptLegalContinue;

  /// No description provided for @finish.
  ///
  /// In en, this message translates to:
  /// **'Finish'**
  String get finish;

  /// No description provided for @vacancyTemporarilyHeld.
  ///
  /// In en, this message translates to:
  /// **'This vacancy is temporarily suspended.'**
  String get vacancyTemporarilyHeld;

  /// No description provided for @employerTemporarilyHeld.
  ///
  /// In en, this message translates to:
  /// **'This employer is temporarily suspended.'**
  String get employerTemporarilyHeld;

  /// No description provided for @noPositionsLeft.
  ///
  /// In en, this message translates to:
  /// **'No positions left'**
  String get noPositionsLeft;

  /// No description provided for @notEnoughSpots.
  ///
  /// In en, this message translates to:
  /// **'Not enough spots'**
  String get notEnoughSpots;

  /// No description provided for @jobDeleted.
  ///
  /// In en, this message translates to:
  /// **'Job deleted'**
  String get jobDeleted;

  /// No description provided for @noDescription.
  ///
  /// In en, this message translates to:
  /// **'No description'**
  String get noDescription;

  /// No description provided for @jobCompleted.
  ///
  /// In en, this message translates to:
  /// **'Job completed'**
  String get jobCompleted;

  /// No description provided for @noPhotos.
  ///
  /// In en, this message translates to:
  /// **'No photos yet'**
  String get noPhotos;

  /// No description provided for @companyDetailsUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Company details not available'**
  String get companyDetailsUnavailable;

  /// No description provided for @companyJobsLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not load company jobs'**
  String get companyJobsLoadError;

  /// No description provided for @noActiveCompanyJobs.
  ///
  /// In en, this message translates to:
  /// **'No active company jobs'**
  String get noActiveCompanyJobs;

  /// No description provided for @pleaseLogIn.
  ///
  /// In en, this message translates to:
  /// **'Please log in first'**
  String get pleaseLogIn;

  /// No description provided for @jobAlertPostcode.
  ///
  /// In en, this message translates to:
  /// **'Enter a postcode for this job subscription'**
  String get jobAlertPostcode;

  /// No description provided for @postcodeNotFound.
  ///
  /// In en, this message translates to:
  /// **'Could not find that postcode'**
  String get postcodeNotFound;

  /// No description provided for @jobAlertSaved.
  ///
  /// In en, this message translates to:
  /// **'Job alert saved'**
  String get jobAlertSaved;

  /// No description provided for @noSavedJobs.
  ///
  /// In en, this message translates to:
  /// **'No saved jobs yet.'**
  String get noSavedJobs;

  /// No description provided for @noSavedJobsYou.
  ///
  /// In en, this message translates to:
  /// **'You have no saved jobs yet.'**
  String get noSavedJobsYou;

  /// No description provided for @noJobs.
  ///
  /// In en, this message translates to:
  /// **'No jobs found.'**
  String get noJobs;

  /// No description provided for @restoreRegError.
  ///
  /// In en, this message translates to:
  /// **'Could not restore registration. Please try again.'**
  String get restoreRegError;

  /// No description provided for @createAccountError.
  ///
  /// In en, this message translates to:
  /// **'Could not create account. Please try again.'**
  String get createAccountError;

  /// No description provided for @signInError.
  ///
  /// In en, this message translates to:
  /// **'Could not sign in. Please try again.'**
  String get signInError;

  /// No description provided for @appliedSuccessfully.
  ///
  /// In en, this message translates to:
  /// **'Applied successfully'**
  String get appliedSuccessfully;

  /// No description provided for @noActiveVacancies.
  ///
  /// In en, this message translates to:
  /// **'No active vacancies available.'**
  String get noActiveVacancies;

  /// No description provided for @loadError.
  ///
  /// In en, this message translates to:
  /// **'Error loading'**
  String get loadError;

  /// No description provided for @hired.
  ///
  /// In en, this message translates to:
  /// **'Hired'**
  String get hired;

  /// No description provided for @chatSearchError.
  ///
  /// In en, this message translates to:
  /// **'Could not search chats.'**
  String get chatSearchError;

  /// No description provided for @noUsers.
  ///
  /// In en, this message translates to:
  /// **'No users found.'**
  String get noUsers;

  /// No description provided for @startChat.
  ///
  /// In en, this message translates to:
  /// **'Start chat'**
  String get startChat;

  /// No description provided for @openChat.
  ///
  /// In en, this message translates to:
  /// **'Open chat'**
  String get openChat;

  /// No description provided for @jobUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This job is no longer available'**
  String get jobUnavailable;

  /// No description provided for @itemUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This item is no longer available.'**
  String get itemUnavailable;

  /// No description provided for @applicationUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This application is no longer available'**
  String get applicationUnavailable;

  /// No description provided for @missingOfferJob.
  ///
  /// In en, this message translates to:
  /// **'This offer is missing the related job details'**
  String get missingOfferJob;

  /// No description provided for @noNotifications.
  ///
  /// In en, this message translates to:
  /// **'No notifications'**
  String get noNotifications;

  /// No description provided for @smsRecoveryUnavailable.
  ///
  /// In en, this message translates to:
  /// **'SMS password recovery is not configured yet. Use email recovery.'**
  String get smsRecoveryUnavailable;

  /// No description provided for @validEmailAddress.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email address'**
  String get validEmailAddress;

  /// No description provided for @passwordResetSent.
  ///
  /// In en, this message translates to:
  /// **'Password reset email sent. Follow the secure Firebase link to set a new password.'**
  String get passwordResetSent;

  /// No description provided for @sendResetEmail.
  ///
  /// In en, this message translates to:
  /// **'Send reset email'**
  String get sendResetEmail;

  /// No description provided for @couldNotUploadPortfolio.
  ///
  /// In en, this message translates to:
  /// **'Could not upload portfolio photos'**
  String get couldNotUploadPortfolio;

  /// No description provided for @couldNotSelectJobPhotos.
  ///
  /// In en, this message translates to:
  /// **'Could not select job photos'**
  String get couldNotSelectJobPhotos;

  /// No description provided for @vacancyTextImported.
  ///
  /// In en, this message translates to:
  /// **'Vacancy text imported'**
  String get vacancyTextImported;

  /// No description provided for @vacancyImportFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not import this vacancy file. You can create it manually.'**
  String get vacancyImportFailed;

  /// No description provided for @retryAccess.
  ///
  /// In en, this message translates to:
  /// **'Retry access check'**
  String get retryAccess;

  /// No description provided for @parsingVacancy.
  ///
  /// In en, this message translates to:
  /// **'Parsing vacancy file...'**
  String get parsingVacancy;

  /// No description provided for @importVacancy.
  ///
  /// In en, this message translates to:
  /// **'Import Vacancy File'**
  String get importVacancy;

  /// No description provided for @openingPhotos.
  ///
  /// In en, this message translates to:
  /// **'Opening photos...'**
  String get openingPhotos;

  /// No description provided for @addPhotos.
  ///
  /// In en, this message translates to:
  /// **'Add photos'**
  String get addPhotos;

  /// No description provided for @updateJob.
  ///
  /// In en, this message translates to:
  /// **'Update Job'**
  String get updateJob;

  /// No description provided for @createJob.
  ///
  /// In en, this message translates to:
  /// **'Create Job'**
  String get createJob;

  /// No description provided for @teamBackgroundError.
  ///
  /// In en, this message translates to:
  /// **'Could not update team background.'**
  String get teamBackgroundError;

  /// No description provided for @teamPhotosError.
  ///
  /// In en, this message translates to:
  /// **'Could not upload team photos'**
  String get teamPhotosError;

  /// No description provided for @workerNotFound.
  ///
  /// In en, this message translates to:
  /// **'Worker not found'**
  String get workerNotFound;

  /// No description provided for @onlyWorkers.
  ///
  /// In en, this message translates to:
  /// **'Only workers can be added'**
  String get onlyWorkers;

  /// No description provided for @alreadyInTeam.
  ///
  /// In en, this message translates to:
  /// **'Worker is already in this team'**
  String get alreadyInTeam;

  /// No description provided for @leaderCannotRemoveSelf.
  ///
  /// In en, this message translates to:
  /// **'Team leader cannot remove themselves here.'**
  String get leaderCannotRemoveSelf;

  /// No description provided for @onlyLeaderManages.
  ///
  /// In en, this message translates to:
  /// **'Only the team leader can manage team members.'**
  String get onlyLeaderManages;

  /// No description provided for @workerNotInTeam.
  ///
  /// In en, this message translates to:
  /// **'This worker is no longer in the team.'**
  String get workerNotInTeam;

  /// No description provided for @leaderShouldDelete.
  ///
  /// In en, this message translates to:
  /// **'Team leader should delete the team instead'**
  String get leaderShouldDelete;

  /// No description provided for @youLeftTeam.
  ///
  /// In en, this message translates to:
  /// **'You left the team'**
  String get youLeftTeam;

  /// No description provided for @couldNotDeleteTeam.
  ///
  /// In en, this message translates to:
  /// **'Could not delete team'**
  String get couldNotDeleteTeam;

  /// No description provided for @teamPortfolio.
  ///
  /// In en, this message translates to:
  /// **'Team portfolio'**
  String get teamPortfolio;

  /// No description provided for @teamLeader.
  ///
  /// In en, this message translates to:
  /// **'Leader'**
  String get teamLeader;

  /// No description provided for @couldNotAddAssignment.
  ///
  /// In en, this message translates to:
  /// **'Could not add assignment to calendar.'**
  String get couldNotAddAssignment;

  /// No description provided for @currentAssignment.
  ///
  /// In en, this message translates to:
  /// **'Current assignment'**
  String get currentAssignment;

  /// No description provided for @nextAssignment.
  ///
  /// In en, this message translates to:
  /// **'Next assignment'**
  String get nextAssignment;

  /// No description provided for @opportunityUnavailable.
  ///
  /// In en, this message translates to:
  /// **'This opportunity is no longer available.'**
  String get opportunityUnavailable;

  /// No description provided for @vacancyDetailsUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Vacancy details are unavailable.'**
  String get vacancyDetailsUnavailable;

  /// No description provided for @opportunityOpenError.
  ///
  /// In en, this message translates to:
  /// **'Could not open this opportunity.'**
  String get opportunityOpenError;

  /// No description provided for @opportunityUpdateError.
  ///
  /// In en, this message translates to:
  /// **'Could not update this opportunity.'**
  String get opportunityUpdateError;

  /// No description provided for @accountChangedOpportunities.
  ///
  /// In en, this message translates to:
  /// **'Account changed. Reopen Opportunities.'**
  String get accountChangedOpportunities;

  /// No description provided for @opportunityLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not load opportunities.'**
  String get opportunityLoadError;

  /// No description provided for @noInvites.
  ///
  /// In en, this message translates to:
  /// **'No vacancy invitations yet.'**
  String get noInvites;

  /// No description provided for @employerReviews.
  ///
  /// In en, this message translates to:
  /// **'Employer reviews'**
  String get employerReviews;

  /// No description provided for @teamAlreadyExists.
  ///
  /// In en, this message translates to:
  /// **'Team already exists'**
  String get teamAlreadyExists;

  /// No description provided for @switchAccount.
  ///
  /// In en, this message translates to:
  /// **'Switch account'**
  String get switchAccount;

  /// No description provided for @askPrivacy.
  ///
  /// In en, this message translates to:
  /// **'Ask STROYKA helps you search jobs. This conversation is not saved.'**
  String get askPrivacy;

  /// No description provided for @askIntro.
  ///
  /// In en, this message translates to:
  /// **'Tell me what job you are looking for, where, and when you can start.'**
  String get askIntro;

  /// No description provided for @voiceIntroLong.
  ///
  /// In en, this message translates to:
  /// **'Hi, I\'m your voice assistant. I can help you find jobs. Tell me the trade, where you want to work, and when you can start.'**
  String get voiceIntroLong;

  /// No description provided for @recordingRelease.
  ///
  /// In en, this message translates to:
  /// **'Recording · release to finish'**
  String get recordingRelease;

  /// No description provided for @holdToTalk.
  ///
  /// In en, this message translates to:
  /// **'Hold to talk · max 30 sec'**
  String get holdToTalk;

  /// No description provided for @noCompanyDescription.
  ///
  /// In en, this message translates to:
  /// **'No company description yet'**
  String get noCompanyDescription;

  /// No description provided for @transcribing.
  ///
  /// In en, this message translates to:
  /// **'Transcribing...'**
  String get transcribing;

  /// No description provided for @upTo60Seconds.
  ///
  /// In en, this message translates to:
  /// **'Up to 60 seconds'**
  String get upTo60Seconds;

  /// No description provided for @couldNotLoadDocument.
  ///
  /// In en, this message translates to:
  /// **'Could not load document'**
  String get couldNotLoadDocument;

  /// No description provided for @legalConfirmRead.
  ///
  /// In en, this message translates to:
  /// **'You must confirm that you have read and agree to the required documents before continuing.'**
  String get legalConfirmRead;

  /// No description provided for @employerRegistration.
  ///
  /// In en, this message translates to:
  /// **'Employer registration'**
  String get employerRegistration;

  /// No description provided for @workerRegistration.
  ///
  /// In en, this message translates to:
  /// **'Worker registration'**
  String get workerRegistration;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @newReminder.
  ///
  /// In en, this message translates to:
  /// **'New reminder'**
  String get newReminder;

  /// No description provided for @newEvent.
  ///
  /// In en, this message translates to:
  /// **'New event'**
  String get newEvent;

  /// No description provided for @registerWith.
  ///
  /// In en, this message translates to:
  /// **'Register with'**
  String get registerWith;

  /// No description provided for @signInWith.
  ///
  /// In en, this message translates to:
  /// **'Sign in with'**
  String get signInWith;

  /// No description provided for @companyMenu.
  ///
  /// In en, this message translates to:
  /// **'Company Menu'**
  String get companyMenu;

  /// No description provided for @workerMenu.
  ///
  /// In en, this message translates to:
  /// **'Worker Menu'**
  String get workerMenu;

  /// No description provided for @cancelRequested.
  ///
  /// In en, this message translates to:
  /// **'Subscription cancellation requested'**
  String get cancelRequested;

  /// No description provided for @couldNotCancelSubscription.
  ///
  /// In en, this message translates to:
  /// **'Could not cancel subscription'**
  String get couldNotCancelSubscription;

  /// No description provided for @updating.
  ///
  /// In en, this message translates to:
  /// **'Updating...'**
  String get updating;

  /// No description provided for @current.
  ///
  /// In en, this message translates to:
  /// **'Current'**
  String get current;

  /// No description provided for @couldNotSaveAuth.
  ///
  /// In en, this message translates to:
  /// **'Could not save auth setting'**
  String get couldNotSaveAuth;

  /// No description provided for @notificationSaved.
  ///
  /// In en, this message translates to:
  /// **'Notification setting saved'**
  String get notificationSaved;

  /// No description provided for @notificationSaveError.
  ///
  /// In en, this message translates to:
  /// **'Could not save notification setting'**
  String get notificationSaveError;

  /// No description provided for @subscriptionDeleted.
  ///
  /// In en, this message translates to:
  /// **'Subscription deleted'**
  String get subscriptionDeleted;

  /// No description provided for @subscriptionsLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not load subscriptions'**
  String get subscriptionsLoadError;

  /// No description provided for @noSubscriptions.
  ///
  /// In en, this message translates to:
  /// **'No job subscriptions yet'**
  String get noSubscriptions;

  /// No description provided for @noIncomingAdmin.
  ///
  /// In en, this message translates to:
  /// **'No incoming admin mail yet'**
  String get noIncomingAdmin;

  /// No description provided for @noSentAdmin.
  ///
  /// In en, this message translates to:
  /// **'No sent admin mail yet'**
  String get noSentAdmin;

  /// No description provided for @noDeletedAdmin.
  ///
  /// In en, this message translates to:
  /// **'No deleted admin mail'**
  String get noDeletedAdmin;

  /// No description provided for @adminInfoOnly.
  ///
  /// In en, this message translates to:
  /// **'Informational message. Reply is not available.'**
  String get adminInfoOnly;

  /// No description provided for @replySent.
  ///
  /// In en, this message translates to:
  /// **'Reply sent'**
  String get replySent;

  /// No description provided for @messageThreadMissing.
  ///
  /// In en, this message translates to:
  /// **'Message thread not found'**
  String get messageThreadMissing;

  /// No description provided for @opened.
  ///
  /// In en, this message translates to:
  /// **'Opened'**
  String get opened;

  /// No description provided for @markUnread.
  ///
  /// In en, this message translates to:
  /// **'Mark unread'**
  String get markUnread;

  /// No description provided for @writeOrAttach.
  ///
  /// In en, this message translates to:
  /// **'Write a message or attach a file'**
  String get writeOrAttach;

  /// No description provided for @attachmentsUploadError.
  ///
  /// In en, this message translates to:
  /// **'Could not upload attachments'**
  String get attachmentsUploadError;

  /// No description provided for @sending.
  ///
  /// In en, this message translates to:
  /// **'Sending...'**
  String get sending;

  /// No description provided for @markRead.
  ///
  /// In en, this message translates to:
  /// **'Mark as read'**
  String get markRead;

  /// No description provided for @removeImportant.
  ///
  /// In en, this message translates to:
  /// **'Remove important'**
  String get removeImportant;

  /// No description provided for @markImportant.
  ///
  /// In en, this message translates to:
  /// **'Mark important'**
  String get markImportant;

  /// No description provided for @checkTradeSpelling.
  ///
  /// In en, this message translates to:
  /// **'Check spelling or try another trade'**
  String get checkTradeSpelling;

  /// No description provided for @enterCityForDistance.
  ///
  /// In en, this message translates to:
  /// **'Enter a city first to use distance.'**
  String get enterCityForDistance;

  /// No description provided for @cityRadius.
  ///
  /// In en, this message translates to:
  /// **'Radius from each selected city'**
  String get cityRadius;

  /// No description provided for @anyStartDate.
  ///
  /// In en, this message translates to:
  /// **'Any start date'**
  String get anyStartDate;

  /// No description provided for @selectAddress.
  ///
  /// In en, this message translates to:
  /// **'Select address'**
  String get selectAddress;

  /// No description provided for @confirmAvailability.
  ///
  /// In en, this message translates to:
  /// **'Confirm availability'**
  String get confirmAvailability;

  /// No description provided for @availability.
  ///
  /// In en, this message translates to:
  /// **'Availability'**
  String get availability;

  /// No description provided for @confirmAvailabilityDate.
  ///
  /// In en, this message translates to:
  /// **'Is your planned availability date still correct?'**
  String get confirmAvailabilityDate;

  /// No description provided for @stillAvailable.
  ///
  /// In en, this message translates to:
  /// **'Are you still available for work?'**
  String get stillAvailable;

  /// No description provided for @chooseAvailableDate.
  ///
  /// In en, this message translates to:
  /// **'Choose available date'**
  String get chooseAvailableDate;

  /// No description provided for @later.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get later;

  /// No description provided for @workerReviews.
  ///
  /// In en, this message translates to:
  /// **'Worker reviews'**
  String get workerReviews;

  /// No description provided for @highestRating.
  ///
  /// In en, this message translates to:
  /// **'Highest rating first'**
  String get highestRating;

  /// No description provided for @lowestRating.
  ///
  /// In en, this message translates to:
  /// **'Lowest rating first'**
  String get lowestRating;

  /// No description provided for @noReviews.
  ///
  /// In en, this message translates to:
  /// **'No reviews yet'**
  String get noReviews;

  /// No description provided for @editUnavailablePeriod.
  ///
  /// In en, this message translates to:
  /// **'Edit unavailable period'**
  String get editUnavailablePeriod;

  /// No description provided for @holiday.
  ///
  /// In en, this message translates to:
  /// **'Holiday'**
  String get holiday;

  /// No description provided for @personal.
  ///
  /// In en, this message translates to:
  /// **'Personal'**
  String get personal;

  /// No description provided for @externalWork.
  ///
  /// In en, this message translates to:
  /// **'External work'**
  String get externalWork;

  /// No description provided for @other.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get other;

  /// No description provided for @unavailableSaveError.
  ///
  /// In en, this message translates to:
  /// **'Could not save unavailable period.'**
  String get unavailableSaveError;

  /// No description provided for @unavailablePeriods.
  ///
  /// In en, this message translates to:
  /// **'Unavailable periods'**
  String get unavailablePeriods;

  /// No description provided for @couldNotDeletePeriod.
  ///
  /// In en, this message translates to:
  /// **'Could not delete period.'**
  String get couldNotDeletePeriod;

  /// No description provided for @viewVacancyVariant.
  ///
  /// In en, this message translates to:
  /// **'View Vacancy'**
  String get viewVacancyVariant;

  /// No description provided for @offerRejectedVariant.
  ///
  /// In en, this message translates to:
  /// **'Offer rejected.'**
  String get offerRejectedVariant;

  /// No description provided for @signInVariant.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signInVariant;

  /// No description provided for @inReviewVariant.
  ///
  /// In en, this message translates to:
  /// **'In review'**
  String get inReviewVariant;

  /// No description provided for @couldNotOpenChatVariant.
  ///
  /// In en, this message translates to:
  /// **'Could not open chat.'**
  String get couldNotOpenChatVariant;

  /// No description provided for @editJobVariant.
  ///
  /// In en, this message translates to:
  /// **'Edit Job'**
  String get editJobVariant;

  /// No description provided for @noSavedJobsVariant.
  ///
  /// In en, this message translates to:
  /// **'No saved jobs yet'**
  String get noSavedJobsVariant;

  /// No description provided for @offerReceived.
  ///
  /// In en, this message translates to:
  /// **'Offer Received'**
  String get offerReceived;

  /// No description provided for @availabilityDateNeeded.
  ///
  /// In en, this message translates to:
  /// **'Available from (date needed)'**
  String get availabilityDateNeeded;

  /// No description provided for @availabilityUnconfirmed.
  ///
  /// In en, this message translates to:
  /// **'Availability not confirmed'**
  String get availabilityUnconfirmed;

  /// No description provided for @unavailable.
  ///
  /// In en, this message translates to:
  /// **'Unavailable'**
  String get unavailable;

  /// No description provided for @busyUntil.
  ///
  /// In en, this message translates to:
  /// **'Busy until {value}'**
  String busyUntil(String value);

  /// No description provided for @unavailableUntil.
  ///
  /// In en, this message translates to:
  /// **'Unavailable until {value}'**
  String unavailableUntil(String value);

  /// No description provided for @allDay.
  ///
  /// In en, this message translates to:
  /// **'All day'**
  String get allDay;

  /// No description provided for @calendarTitleDatesError.
  ///
  /// In en, this message translates to:
  /// **'Enter a title and check the dates.'**
  String get calendarTitleDatesError;

  /// No description provided for @minutesBefore.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 minute before} other{{count} minutes before}}'**
  String minutesBefore(int count);

  /// No description provided for @noAlert.
  ///
  /// In en, this message translates to:
  /// **'No alert'**
  String get noAlert;

  /// No description provided for @atTime.
  ///
  /// In en, this message translates to:
  /// **'At time of event'**
  String get atTime;

  /// No description provided for @oneHourBefore.
  ///
  /// In en, this message translates to:
  /// **'1 hour before'**
  String get oneHourBefore;

  /// No description provided for @twoHoursBefore.
  ///
  /// In en, this message translates to:
  /// **'2 hours before'**
  String get twoHoursBefore;

  /// No description provided for @oneDayBefore.
  ///
  /// In en, this message translates to:
  /// **'1 day before'**
  String get oneDayBefore;

  /// No description provided for @twoDaysBefore.
  ///
  /// In en, this message translates to:
  /// **'2 days before'**
  String get twoDaysBefore;

  /// No description provided for @oneWeekBefore.
  ///
  /// In en, this message translates to:
  /// **'1 week before'**
  String get oneWeekBefore;

  /// No description provided for @heard.
  ///
  /// In en, this message translates to:
  /// **'Heard: {value}'**
  String heard(String value);

  /// No description provided for @dictateField.
  ///
  /// In en, this message translates to:
  /// **'Dictate {value}'**
  String dictateField(String value);

  /// No description provided for @voiceIntroShort.
  ///
  /// In en, this message translates to:
  /// **'Tell me the trade, where you want to work, and when you can start.'**
  String get voiceIntroShort;

  /// No description provided for @appliedOn.
  ///
  /// In en, this message translates to:
  /// **'Applied {value}'**
  String appliedOn(String value);

  /// No description provided for @latestUpdate.
  ///
  /// In en, this message translates to:
  /// **'Latest update {value}'**
  String latestUpdate(String value);

  /// No description provided for @stepOf.
  ///
  /// In en, this message translates to:
  /// **'Step {step} of {total}'**
  String stepOf(int step, int total);

  /// No description provided for @useProvider.
  ///
  /// In en, this message translates to:
  /// **'Continue with your {value} account.'**
  String useProvider(String value);

  /// No description provided for @biometricIntro.
  ///
  /// In en, this message translates to:
  /// **'Use Face ID / Touch ID to enter your saved STROYKA session.'**
  String get biometricIntro;

  /// No description provided for @secureSessionIntro.
  ///
  /// In en, this message translates to:
  /// **'Enter with your saved Firebase session. Password is required if the session is not valid.'**
  String get secureSessionIntro;

  /// No description provided for @newLabel.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get newLabel;

  /// No description provided for @viewed.
  ///
  /// In en, this message translates to:
  /// **'Viewed'**
  String get viewed;

  /// No description provided for @vacancyFilled.
  ///
  /// In en, this message translates to:
  /// **'Vacancy filled'**
  String get vacancyFilled;

  /// No description provided for @vacancyClosed.
  ///
  /// In en, this message translates to:
  /// **'Vacancy closed'**
  String get vacancyClosed;

  /// No description provided for @currentPreference.
  ///
  /// In en, this message translates to:
  /// **'Your preference: {value}'**
  String currentPreference(String value);

  /// No description provided for @voiceSignIn.
  ///
  /// In en, this message translates to:
  /// **'Your session has expired. Sign in again to use voice search.'**
  String get voiceSignIn;

  /// No description provided for @voiceNotAvailable.
  ///
  /// In en, this message translates to:
  /// **'Voice search is not available for this account.'**
  String get voiceNotAvailable;

  /// No description provided for @recordingInvalid.
  ///
  /// In en, this message translates to:
  /// **'That recording could not be processed. Record it again.'**
  String get recordingInvalid;

  /// No description provided for @voiceTryRephrase.
  ///
  /// In en, this message translates to:
  /// **'I could not understand that search. Try rephrasing it.'**
  String get voiceTryRephrase;

  /// No description provided for @voiceTryInterpret.
  ///
  /// In en, this message translates to:
  /// **'I could not interpret that search. Try rephrasing it.'**
  String get voiceTryInterpret;

  /// No description provided for @voiceLimitLater.
  ///
  /// In en, this message translates to:
  /// **'Voice search limit reached. Try again later.'**
  String get voiceLimitLater;

  /// No description provided for @transcriptionUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Voice transcription is temporarily unavailable. Try again later.'**
  String get transcriptionUnavailable;

  /// No description provided for @interpretationUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Job search interpretation is temporarily unavailable. Try again later.'**
  String get interpretationUnavailable;

  /// No description provided for @voiceConnection.
  ///
  /// In en, this message translates to:
  /// **'Voice search could not connect. Try again or use normal job search.'**
  String get voiceConnection;

  /// No description provided for @microphoneBlocked.
  ///
  /// In en, this message translates to:
  /// **'Microphone access is blocked. Enable it in Settings.'**
  String get microphoneBlocked;

  /// No description provided for @allowVoiceMicrophone.
  ///
  /// In en, this message translates to:
  /// **'Allow microphone access to use voice search.'**
  String get allowVoiceMicrophone;

  /// No description provided for @voiceRecordingStartError.
  ///
  /// In en, this message translates to:
  /// **'Could not start recording. Try again or use normal job search.'**
  String get voiceRecordingStartError;

  /// No description provided for @recordingTooShort.
  ///
  /// In en, this message translates to:
  /// **'Recording was too short. Hold the microphone and try again.'**
  String get recordingTooShort;

  /// No description provided for @voiceNotUnderstood.
  ///
  /// In en, this message translates to:
  /// **'I didn\'t catch that. Hold the button and try again.'**
  String get voiceNotUnderstood;

  /// No description provided for @dictationPermission.
  ///
  /// In en, this message translates to:
  /// **'Allow microphone access to dictate this field.'**
  String get dictationPermission;

  /// No description provided for @recordStartTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Could not start recording. Try again.'**
  String get recordStartTryAgain;

  /// No description provided for @dictationError.
  ///
  /// In en, this message translates to:
  /// **'Could not transcribe. Try again or type it.'**
  String get dictationError;

  /// No description provided for @useFaceId.
  ///
  /// In en, this message translates to:
  /// **'Use Face ID / Touch ID'**
  String get useFaceId;

  /// No description provided for @enterSitePostcode.
  ///
  /// In en, this message translates to:
  /// **'Enter a site postcode.'**
  String get enterSitePostcode;

  /// No description provided for @enterStreet.
  ///
  /// In en, this message translates to:
  /// **'Enter Address Line 1.'**
  String get enterStreet;

  /// No description provided for @enterCity.
  ///
  /// In en, this message translates to:
  /// **'Enter Town / City.'**
  String get enterCity;

  /// No description provided for @enterCountry.
  ///
  /// In en, this message translates to:
  /// **'Enter Country.'**
  String get enterCountry;

  /// No description provided for @selectExpectedStart.
  ///
  /// In en, this message translates to:
  /// **'Choose the expected start date.'**
  String get selectExpectedStart;

  /// No description provided for @expectedNotPast.
  ///
  /// In en, this message translates to:
  /// **'Expected start date cannot be in the past.'**
  String get expectedNotPast;

  /// No description provided for @tourEmployerJobs.
  ///
  /// In en, this message translates to:
  /// **'Here you can manage your vacancies and view active vacancies published by other employers.'**
  String get tourEmployerJobs;

  /// No description provided for @tourMap.
  ///
  /// In en, this message translates to:
  /// **'Here you can view active vacancies on the UK map.'**
  String get tourMap;

  /// No description provided for @tourEmployerApplications.
  ///
  /// In en, this message translates to:
  /// **'Here you can view applications from workers and teams, communicate with applicants, and manage offers.'**
  String get tourEmployerApplications;

  /// No description provided for @tourEmployerChat.
  ///
  /// In en, this message translates to:
  /// **'Here you can communicate with workers, teams, and applicants.'**
  String get tourEmployerChat;

  /// No description provided for @tourEmployerProfile.
  ///
  /// In en, this message translates to:
  /// **'Here you can manage your company profile, billing plan, support requests, admin inbox, and account settings.'**
  String get tourEmployerProfile;

  /// No description provided for @tourWorkerJobs.
  ///
  /// In en, this message translates to:
  /// **'Here you can view active vacancies published by employers.'**
  String get tourWorkerJobs;

  /// No description provided for @tourWorkerApplications.
  ///
  /// In en, this message translates to:
  /// **'Here you can track your applications, offers, and status changes.'**
  String get tourWorkerApplications;

  /// No description provided for @tourWorkerChat.
  ///
  /// In en, this message translates to:
  /// **'Here you can communicate with employers, teams, and the admin team.'**
  String get tourWorkerChat;

  /// No description provided for @tourWorkerProfile.
  ///
  /// In en, this message translates to:
  /// **'Here you can manage your profile, teams, photos, support requests, admin inbox, and account settings.'**
  String get tourWorkerProfile;

  /// No description provided for @additionalPhonesLabel.
  ///
  /// In en, this message translates to:
  /// **'Additional phones'**
  String get additionalPhonesLabel;

  /// No description provided for @chooseRole.
  ///
  /// In en, this message translates to:
  /// **'Choose Worker or Employer.'**
  String get chooseRole;

  /// No description provided for @enterYourCompany.
  ///
  /// In en, this message translates to:
  /// **'Enter your company name.'**
  String get enterYourCompany;

  /// No description provided for @enterProfession.
  ///
  /// In en, this message translates to:
  /// **'Enter your profession or trade.'**
  String get enterProfession;

  /// No description provided for @enterRequiredAddress.
  ///
  /// In en, this message translates to:
  /// **'Enter Address Line 1, town or city, and country.'**
  String get enterRequiredAddress;

  /// No description provided for @validUkPostcode.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid UK postcode.'**
  String get validUkPostcode;

  /// No description provided for @validPhoneNumber.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid phone number.'**
  String get validPhoneNumber;

  /// No description provided for @passwordOrProvider.
  ///
  /// In en, this message translates to:
  /// **'Enter a password of at least 6 characters, or choose a provider.'**
  String get passwordOrProvider;

  /// No description provided for @fullUkPostcode.
  ///
  /// In en, this message translates to:
  /// **'Enter a full UK postcode, for example SW1A 1AA.'**
  String get fullUkPostcode;

  /// No description provided for @invalidPostcodeHelp.
  ///
  /// In en, this message translates to:
  /// **'Invalid UK postcode. Check it or enter address manually.'**
  String get invalidPostcodeHelp;

  /// No description provided for @noAddressFound.
  ///
  /// In en, this message translates to:
  /// **'No address found. Enter address manually.'**
  String get noAddressFound;

  /// No description provided for @manualAddressSentence.
  ///
  /// In en, this message translates to:
  /// **'Enter address manually.'**
  String get manualAddressSentence;

  /// No description provided for @memberCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 member} other{{count} members}}'**
  String memberCount(int count);

  /// No description provided for @photosSelected.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 new photo selected} other{{count} new photos selected}}'**
  String photosSelected(int count);

  /// No description provided for @sendVerificationTo.
  ///
  /// In en, this message translates to:
  /// **'Send verification email to {value}?'**
  String sendVerificationTo(String value);

  /// No description provided for @verificationSentTo.
  ///
  /// In en, this message translates to:
  /// **'Verification email sent to {value}'**
  String verificationSentTo(String value);

  /// No description provided for @sendSmsTo.
  ///
  /// In en, this message translates to:
  /// **'Send SMS verification code to {value}?'**
  String sendSmsTo(String value);

  /// No description provided for @legalDocumentLanguage.
  ///
  /// In en, this message translates to:
  /// **'Document language'**
  String get legalDocumentLanguage;

  /// No description provided for @hoursPerWeekValue.
  ///
  /// In en, this message translates to:
  /// **'{value} hours per week'**
  String hoursPerWeekValue(String value);

  /// No description provided for @expectedStart.
  ///
  /// In en, this message translates to:
  /// **'Expected start'**
  String get expectedStart;

  /// No description provided for @applyFilters.
  ///
  /// In en, this message translates to:
  /// **'Apply filters'**
  String get applyFilters;

  /// No description provided for @availableLater.
  ///
  /// In en, this message translates to:
  /// **'Available later'**
  String get availableLater;

  /// No description provided for @currentStatus.
  ///
  /// In en, this message translates to:
  /// **'Current status'**
  String get currentStatus;

  /// No description provided for @scheduledWork.
  ///
  /// In en, this message translates to:
  /// **'Scheduled work'**
  String get scheduledWork;

  /// No description provided for @fromLabel.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get fromLabel;

  /// No description provided for @toLabel.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get toLabel;

  /// No description provided for @currentAuthMethod.
  ///
  /// In en, this message translates to:
  /// **'Current method'**
  String get currentAuthMethod;

  /// No description provided for @matchingJobs.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 matching job} other{{count} matching jobs}}'**
  String matchingJobs(int count);

  /// No description provided for @similarJobs.
  ///
  /// In en, this message translates to:
  /// **'No best matches. Found {count, plural, one{1 similar job} other{{count} similar jobs}}.'**
  String similarJobs(int count);

  /// No description provided for @newApplicationNotice.
  ///
  /// In en, this message translates to:
  /// **'New application received'**
  String get newApplicationNotice;

  /// No description provided for @acceptedNotice.
  ///
  /// In en, this message translates to:
  /// **'You got accepted'**
  String get acceptedNotice;

  /// No description provided for @rejectedNotice.
  ///
  /// In en, this message translates to:
  /// **'Application rejected'**
  String get rejectedNotice;

  /// No description provided for @matchingJobNotice.
  ///
  /// In en, this message translates to:
  /// **'New matching job'**
  String get matchingJobNotice;

  /// No description provided for @applicationStatusNotice.
  ///
  /// In en, this message translates to:
  /// **'Application status updated'**
  String get applicationStatusNotice;

  /// No description provided for @newOfferNotice.
  ///
  /// In en, this message translates to:
  /// **'New offer received'**
  String get newOfferNotice;

  /// No description provided for @offerExpiryNotice.
  ///
  /// In en, this message translates to:
  /// **'Offer expiry reminder'**
  String get offerExpiryNotice;

  /// No description provided for @workStartNotice.
  ///
  /// In en, this message translates to:
  /// **'Work start reminder'**
  String get workStartNotice;

  /// No description provided for @jobStatusNotice.
  ///
  /// In en, this message translates to:
  /// **'Job status updated'**
  String get jobStatusNotice;

  /// No description provided for @billingNotice.
  ///
  /// In en, this message translates to:
  /// **'Billing update'**
  String get billingNotice;

  /// No description provided for @complaintNotice.
  ///
  /// In en, this message translates to:
  /// **'Complaint update'**
  String get complaintNotice;

  /// No description provided for @adminNotice.
  ///
  /// In en, this message translates to:
  /// **'Admin message'**
  String get adminNotice;

  /// No description provided for @packageNotice.
  ///
  /// In en, this message translates to:
  /// **'Package approval update'**
  String get packageNotice;

  /// No description provided for @reviewRequestedNotice.
  ///
  /// In en, this message translates to:
  /// **'Review requested'**
  String get reviewRequestedNotice;

  /// No description provided for @reviewResponseNotice.
  ///
  /// In en, this message translates to:
  /// **'Review response received'**
  String get reviewResponseNotice;

  /// No description provided for @reviewUpdatedNotice.
  ///
  /// In en, this message translates to:
  /// **'Review request updated'**
  String get reviewUpdatedNotice;

  /// No description provided for @newMessageNotice.
  ///
  /// In en, this message translates to:
  /// **'New message'**
  String get newMessageNotice;

  /// No description provided for @tapToRead.
  ///
  /// In en, this message translates to:
  /// **'Tap to read'**
  String get tapToRead;

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @yesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get yesterday;

  /// No description provided for @photo.
  ///
  /// In en, this message translates to:
  /// **'Photo'**
  String get photo;

  /// No description provided for @video.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get video;

  /// No description provided for @link.
  ///
  /// In en, this message translates to:
  /// **'Link'**
  String get link;

  /// No description provided for @nearest.
  ///
  /// In en, this message translates to:
  /// **'Nearest'**
  String get nearest;

  /// No description provided for @highestPay.
  ///
  /// In en, this message translates to:
  /// **'Highest pay'**
  String get highestPay;

  /// No description provided for @newest.
  ///
  /// In en, this message translates to:
  /// **'Newest'**
  String get newest;

  /// No description provided for @filled.
  ///
  /// In en, this message translates to:
  /// **'Filled'**
  String get filled;

  /// No description provided for @inNegotiation.
  ///
  /// In en, this message translates to:
  /// **'In negotiation'**
  String get inNegotiation;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'pl', 'ru', 'uk'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'pl':
      return AppLocalizationsPl();
    case 'ru':
      return AppLocalizationsRu();
    case 'uk':
      return AppLocalizationsUk();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
