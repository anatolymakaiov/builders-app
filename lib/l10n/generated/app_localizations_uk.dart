// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Ukrainian (`uk`).
class AppLocalizationsUk extends AppLocalizations {
  AppLocalizationsUk([String locale = 'uk']) : super(locale);

  @override
  String get servicesNoActiveSubscription => 'Немає активної підписки';

  @override
  String get servicesDirectoryListing => 'Розміщення в каталозі';

  @override
  String get servicesCustomerReviews => 'Відгуки клієнтів';

  @override
  String get servicesBillingMonth => 'місяць';

  @override
  String get servicesStoreCheckoutUnavailable =>
      'Оформлення підписки тут недоступне. Чинними підписками можна керувати.';

  @override
  String get servicesConfirmSubscription => 'Підтвердьте підписку';

  @override
  String get servicesStartFreeTrial => 'Почати пробний період';

  @override
  String get servicesSubscribe => 'Підписатися';

  @override
  String get servicesContinueGoCardless => 'Перейти до GoCardless';

  @override
  String get servicesDueToday => 'До сплати сьогодні';

  @override
  String get servicesTrialDuration => 'Пробний період: один календарний місяць';

  @override
  String get servicesEstimatedFirstPayment => 'Орієнтовна дата першого платежу';

  @override
  String get servicesPaymentDatePending =>
      'Підтверджується після налаштування Direct Debit';

  @override
  String get servicesDirectDebit => 'Спосіб оплати: Direct Debit';

  @override
  String get servicesMonthlyRenewal => 'Автоматичне щомісячне поновлення';

  @override
  String get servicesCheckoutRedirect =>
      'Ви перейдете до GoCardless для безпечного введення банківських реквізитів і налаштування Direct Debit.';

  @override
  String get servicesCheckoutUnavailable =>
      'Оформлення підписки зараз недоступне для цього акаунта.';

  @override
  String get servicesSubscriptionStarted => 'Дата початку підписки';

  @override
  String get servicesNextPaymentAmount => 'Сума наступного платежу';

  @override
  String get servicesAutoRenew => 'Автопоновлення';

  @override
  String get servicesSaveChanges => 'Зберегти зміни';

  @override
  String get servicesContactAddress => 'Робоча / контактна адреса';

  @override
  String get servicesProvided => 'Послуги, що надаються';

  @override
  String get servicesProfessionalHeading => 'Професійна інформація';

  @override
  String get servicesPublishAddress => 'Публікувати повну адресу компанії';

  @override
  String get servicesProfileStatus => 'Статус профілю';

  @override
  String get servicesActivationHint =>
      'Заповніть профіль і активуйте тариф для автоматичної публікації в каталозі.';

  @override
  String get servicesSearchOnly => 'Пошук послуг';

  @override
  String get servicesMatchAny => 'Будь-яка з вибраних послуг';

  @override
  String get servicesTrialActive => 'Пробний період активний';

  @override
  String get servicesTrialEnds => 'Пробний період до';

  @override
  String get servicesStartTrial => 'Почати безкоштовний місяць';

  @override
  String get servicesTrialConsent =>
      'Один безкоштовний календарний місяць без списань. Платне продовження потребує окремо підтвердженої підписки.';

  @override
  String get servicesSandboxTrialConsent =>
      'Безкоштовний календарний місяць починається після налаштування Direct Debit. Якщо не скасувати підписку, після пробного періоду буде заплановано вибраний щомісячний платіж.';

  @override
  String get servicesNativeBillingInfo =>
      'Ця збірка зберігає обраний тариф і синхронізує статус підписки. Оформлення підписки в ній недоступне.';

  @override
  String get servicesPlanSaved => 'Тариф збережено. Підписку ще не активовано.';

  @override
  String get servicesOwnerPrivate => 'Приватно — видно лише вам';

  @override
  String get servicesPublicationIncomplete => 'Профіль не заповнений';

  @override
  String get servicesPublicationInactive => 'Профіль неактивний';

  @override
  String get servicesPublicationPaymentPending =>
      'Очікується активація підписки або оплата';

  @override
  String get servicesPublicationHidden => 'Ви приховали профіль';

  @override
  String get servicesPublicationChanges => 'Потрібні зміни';

  @override
  String get servicesPublicationActive => 'Профіль активний — опубліковано';

  @override
  String get servicesPublicationExpired => 'Термін підписки минув';

  @override
  String get servicesPublicationSuspended => 'Профіль призупинено';

  @override
  String get servicesPublicationNeedsPlan =>
      'Для публікації в каталозі потрібен активний тариф.';

  @override
  String get servicesGoBilling => 'Перейти до підписки';

  @override
  String get servicesBillingRefresh => 'Оновити статус підписки';

  @override
  String get servicesRequestChanges => 'Запросити зміни';

  @override
  String get servicesPerformance => 'Статистика';

  @override
  String get serviceChatLabel => 'Листування щодо послуги';

  @override
  String get serviceChatRequests => 'Запити';

  @override
  String get serviceChatClients => 'Клієнти';

  @override
  String get serviceChatSearch => 'Пошук за іменем або послугою';

  @override
  String get serviceChatArchive => 'Архів';

  @override
  String get serviceChatBackToInbox => 'Повернутися до листувань';

  @override
  String get serviceChatRestore => 'Відновити з архіву';

  @override
  String get serviceChatMoveRequest => 'Перемістити до запитів';

  @override
  String get serviceChatMoveClient => 'Прийняти';

  @override
  String get serviceChatUnread => 'Позначити як непрочитане';

  @override
  String get serviceChatRead => 'Прочитано';

  @override
  String get serviceChatBlock => 'Заблокувати листування';

  @override
  String get serviceChatBlocked =>
      'Нові повідомлення заблоковано. Історія листування доступна.';

  @override
  String get serviceChatBlockConfirm =>
      'Заблокувати нові повідомлення? Історія листування залишиться доступною.';

  @override
  String get serviceChatReport => 'Поскаржитися на листування';

  @override
  String get serviceChatReportReason => 'Причина (необов\'язково)';

  @override
  String get serviceChatOlder => 'Завантажити попередні повідомлення';

  @override
  String get serviceChatError => 'Не вдалося виконати дію. Спробуйте ще раз.';

  @override
  String get serviceChatFileLimit => 'До 4 файлів загальним розміром до 8 МБ.';

  @override
  String get serviceChatEnquiriesStat => 'Нові запити';

  @override
  String get serviceChatConversationsStat =>
      'Листування, розпочаті замовниками';

  @override
  String get serviceChatClientsStat => 'Листування з клієнтами';

  @override
  String get servicesDiscardEdits => 'Скасувати незбережені зміни профілю?';

  @override
  String get servicesVatNumber => 'Реєстраційний номер ПДВ';

  @override
  String get servicesMembership => 'Членство у професійній організації';

  @override
  String get servicesRegistrationAuthority => 'Реєстраційний орган';

  @override
  String get servicesLicenceNumber => 'Номер ліцензії';

  @override
  String get servicesInsurance => 'Професійне страхування';

  @override
  String get servicesPublishProfessional =>
      'Подати додатковий опис на модерацію для публікації';

  @override
  String get servicesAddDocument => 'Додати професійний документ';

  @override
  String get servicesPrivateDocuments =>
      'Оригінали залишаються приватними. Публікуються лише схвалені відомості.';

  @override
  String get servicesDocumentName => 'Назва документа';

  @override
  String get servicesDocumentIssuer =>
      'Організація, що видала документ (необов\'язково)';

  @override
  String get servicesDocumentNumber =>
      'Реєстраційний номер (приватно, необов\'язково)';

  @override
  String get servicesDocumentIssued => 'Дата видачі (необов\'язково)';

  @override
  String get servicesDocumentExpires => 'Термін дії (необов\'язково)';

  @override
  String get servicesDocumentFile => 'Вибрати PDF або зображення (до 3 МБ)';

  @override
  String get servicesDocumentPublishSummary =>
      'Запросити публікацію відомостей';

  @override
  String get servicesDocumentPrivate => 'Приватний';

  @override
  String get servicesDocumentPending => 'На модерації';

  @override
  String get servicesDocumentPublished => 'Відомості опубліковано';

  @override
  String get servicesDocumentRejected => 'Відхилено';

  @override
  String get servicesDocumentPreview => 'Перегляд';

  @override
  String get servicesDocumentApprove => 'Схвалити відомості';

  @override
  String get servicesDocumentReject => 'Відхилити відомості';

  @override
  String get servicesDocumentError =>
      'Не вдалося обробити документ. Перевірте формат і розмір (3 МБ) та повторіть.';

  @override
  String get servicesDocumentsHeading => 'Професійні документи';

  @override
  String get servicesDocumentSelfReported =>
      'Зазначено виконавцем, незалежно не перевірено';

  @override
  String get servicesCategoryHeading => 'Категорії послуг';

  @override
  String get servicesMatchingProviders => 'Відповідні надавачі';

  @override
  String get servicesAdvancedSearch => 'Розширений пошук';

  @override
  String get servicesUseAdvancedSearch => 'Відкрити розширений пошук';

  @override
  String get servicesMobileNoProviders => 'Відповідних надавачів не знайдено.';

  @override
  String get servicesSortDistance => 'Відстань';

  @override
  String get servicesSortRating => 'Рейтинг';

  @override
  String get serviceAdminManagement => 'Керування послугами';

  @override
  String get serviceAdminOverview => 'Огляд послуг';

  @override
  String get serviceAdminProviders => 'Надавачі послуг';

  @override
  String get serviceAdminCategories => 'Категорії';

  @override
  String get serviceAdminCatalogue => 'Каталог послуг';

  @override
  String get serviceAdminRequests => 'Запити послуг';

  @override
  String get serviceAdminReviews => 'Відгуки й модерація';

  @override
  String get serviceAdminPlans => 'Тарифи підписки';

  @override
  String get serviceAdminPlanFeatures => 'Можливості для нових підписок';

  @override
  String get serviceAdminSubscriptions => 'Підписки';

  @override
  String get serviceAdminFeatured => 'Просувані профілі';

  @override
  String get serviceAdminReports => 'Скарги та звернення';

  @override
  String get serviceAdminProviderCount => 'Зареєстровані надавачі';

  @override
  String get serviceAdminPublishedCount => 'Опубліковані профілі';

  @override
  String get serviceAdminSubscriptionCount => 'Активні тестові підписки';

  @override
  String get serviceAdminSuspendedCount => 'Призупинені профілі';

  @override
  String get serviceAdminRequestCount => 'Відкриті запити послуг';

  @override
  String get serviceAdminReviewCount => 'Відгуки на модерації';

  @override
  String get serviceAdminCatalogueCount => 'Активні записи каталогу';

  @override
  String get serviceAdminReportCount => 'Відкриті скарги на надавачів';

  @override
  String get serviceAdminAll => 'Усі статуси';

  @override
  String get serviceAdminPending => 'На розгляді';

  @override
  String get serviceAdminApproved => 'Схвалено';

  @override
  String get serviceAdminMerged => 'Об’єднано';

  @override
  String get serviceAdminClarification => 'Запитано уточнення';

  @override
  String get serviceAdminReply => 'Відповідь на запит';

  @override
  String get serviceAdminDraft => 'Чернетка';

  @override
  String get serviceAdminActive => 'Активно';

  @override
  String get serviceAdminInactive => 'Неактивно';

  @override
  String get serviceAdminResolved => 'Вирішено';

  @override
  String get serviceAdminDismissed => 'Закрито без заходів';

  @override
  String get serviceAdminEmpty => 'Немає записів за цими параметрами.';

  @override
  String get serviceAdminSearchProvider => 'Ім’я або UID надавача';

  @override
  String get serviceAdminSuspendListing => 'Приховати профіль';

  @override
  String get serviceAdminRestoreListing => 'Відновити профіль';

  @override
  String get serviceAdminPauseSponsored => 'Призупинити просування';

  @override
  String get serviceAdminRestoreSponsored => 'Відновити просування';

  @override
  String get serviceAdminAuthorize => 'Дозволити регульовану послугу';

  @override
  String get serviceAdminRevoke => 'Відкликати дозвіл';

  @override
  String get serviceAdminResolve => 'Вирішити скаргу';

  @override
  String get serviceAdminManageGrant => 'Керування доступом';

  @override
  String get serviceAdminRecordId => 'Сталий ID';

  @override
  String get serviceAdminParent => 'ID батьківської категорії';

  @override
  String get serviceAdminRoot => 'ID основної категорії';

  @override
  String get serviceAdminType => 'Тип запису';

  @override
  String get serviceAdminOrder => 'Порядок показу';

  @override
  String get serviceAdminIcon => 'Значок категорії';

  @override
  String get serviceAdminAliases => 'Синоніми (по одному на рядок)';

  @override
  String get serviceAdminCodeSystem => 'Система кодів кваліфікації';

  @override
  String get serviceAdminLevel => 'Рівень кваліфікації';

  @override
  String get serviceAdminAwarder => 'Організація, що видала кваліфікацію';

  @override
  String get serviceAdminChecked => 'Дата перевірки джерела (РРРР-ММ-ДД)';

  @override
  String get serviceAdminPolicy => 'Правило для професійної діяльності';

  @override
  String get serviceAdminActivityDependent => 'Залежить від виду діяльності';

  @override
  String get serviceAdminAdministrative => 'Лише адміністративна допомога';

  @override
  String get serviceAdminRequired => 'Потрібен дозвіл';

  @override
  String get serviceAdminReplacement => 'ID послуги-замінника';

  @override
  String get serviceAdminNewCategory => 'Нова категорія';

  @override
  String get serviceAdminNewSubcategory => 'Нова підкатегорія';

  @override
  String get serviceAdminNewService => 'Нова послуга';

  @override
  String get serviceAdminMerge => 'Об’єднати з наявним записом';

  @override
  String get serviceAdminReviewReports => 'Скарги на відгуки';

  @override
  String get serviceAdminComplaints => 'Скарги на надавачів';

  @override
  String get serviceAdminPhotos => 'Перевірити фотографії';

  @override
  String get serviceAdminPublishMedia => 'Опублікувати вибрані фото';

  @override
  String get serviceAdminEligible => 'Право на публікацію чинне';

  @override
  String get serviceAdminNotEligible => 'Немає чинного права на публікацію';

  @override
  String get serviceAdminReported => 'Надійшла скарга';

  @override
  String get serviceAdminCategory => 'Категорія';

  @override
  String get serviceAdminSubcategory => 'Підкатегорія';

  @override
  String get serviceAdminCourse => 'Курс';

  @override
  String get serviceAdminQualification => 'Кваліфікація';

  @override
  String get serviceAdminAssessment => 'Оцінювання';

  @override
  String get serviceAdminTest => 'Тест';

  @override
  String get serviceAdminCardApplication => 'Допомога з отриманням картки';

  @override
  String get serviceAdminCardRenewal => 'Допомога з подовженням картки';

  @override
  String get serviceAdminFolder => 'Папка';

  @override
  String get serviceAdminAccounting => 'Бухгалтерія';

  @override
  String get serviceAdminLegal => 'Право';

  @override
  String get serviceAdminTraining => 'Навчання';

  @override
  String get serviceAdminConstruction => 'Будівництво';

  @override
  String get serviceAdminBusiness => 'Бізнес';

  @override
  String get serviceAdminSafety => 'Безпека';

  @override
  String get serviceBillingCancelled => 'Скасовано';

  @override
  String get serviceBillingSandbox =>
      'GoCardless Sandbox · внутрішнє тестування · без реальних списань';

  @override
  String get servicesAwaitingMandate =>
      'Очікуємо підтвердження Direct Debit. Повторно вводити дані не потрібно.';

  @override
  String get servicesAwaitingPayment =>
      'Очікуємо підтвердження першого платежу.';

  @override
  String get serviceBillingIntro =>
      'Для завершення профілю оплата не потрібна.';

  @override
  String get serviceBillingBasic => 'Basic';

  @override
  String get serviceBillingProfessional => 'Professional';

  @override
  String get serviceBillingFeatured => 'Featured';

  @override
  String get serviceBillingMonthly => 'на місяць';

  @override
  String get serviceBillingNone => 'Немає підписки';

  @override
  String get serviceBillingCurrent => 'Поточний тариф';

  @override
  String get serviceBillingNext => 'Наступний тариф';

  @override
  String get serviceBillingRenewal => 'Наступне заплановане списання';

  @override
  String get serviceBillingUntil => 'Доступ до';

  @override
  String get serviceBillingEffective => 'Дата набуття чинності';

  @override
  String get serviceBillingListing => 'Розміщення в каталозі та відгуки';

  @override
  String get serviceBillingGallery => 'Розширений профіль і галерея';

  @override
  String get serviceBillingSponsored =>
      'Пріоритет у відповідній видачі з позначкою «Реклама»';

  @override
  String get serviceBillingStart => 'Налаштувати Direct Debit';

  @override
  String get serviceBillingResume => 'Продовжити оформлення';

  @override
  String get serviceBillingOpen => 'Відкрити GoCardless';

  @override
  String get serviceBillingChange => 'Змінити тариф на наступний період';

  @override
  String get serviceBillingTerms =>
      'Погоджуюся на щомісячне поновлення. Використовуйте лише тестові банківські дані.';

  @override
  String get billingUpgrade => 'Підвищити тариф';

  @override
  String get billingDowngrade => 'Знизити тариф';

  @override
  String get billingUndo => 'Скасувати зміну тарифу';

  @override
  String get billingReactivate => 'Поновити підписку';

  @override
  String get billingDifference => 'Доплата';

  @override
  String get serviceBillingCancel => 'Скасувати підписку';

  @override
  String get serviceBillingChangeNote =>
      'Під час пробного місяця тариф змінюється відразу без зміни строку. Платне підвищення діє після підтвердження доплати, зниження з дати поновлення.';

  @override
  String get serviceBillingCancelNote =>
      'Оплачений доступ збережеться до кінця періоду. Уже надісланий у банк платіж може пройти.';

  @override
  String get serviceBillingSync => 'Перевірити стан оплати';

  @override
  String get serviceBillingHistory => 'Історія платежів';

  @override
  String get serviceBillingGrant => 'Тимчасовий доступ';

  @override
  String get serviceBillingExpired => 'Строк минув';

  @override
  String get serviceBillingPastDue => 'Платіж прострочено';

  @override
  String get serviceBillingSuspended => 'Призупинено';

  @override
  String get serviceBillingSettled => 'Підтверджено';

  @override
  String get serviceBillingFailed => 'Не пройшов або повернений';

  @override
  String get serviceBillingAdmin => 'Керування тарифами Services';

  @override
  String get serviceBillingPrice => 'Опублікувати ціну для нових підписок';

  @override
  String get serviceBillingPence => 'Сума в пенсах (GBP)';

  @override
  String get serviceBillingProviderId => 'UID постачальника';

  @override
  String get serviceBillingComplimentary => 'Безоплатний';

  @override
  String get serviceBillingPromotion => 'Промо';

  @override
  String get serviceBillingTesting => 'Тестовий доступ';

  @override
  String get serviceBillingGrantAction => 'Надати доступ';

  @override
  String get serviceBillingRevoke => 'Відкликати доступ';

  @override
  String get serviceBillingSuspend => 'Призупинити права';

  @override
  String get serviceBillingRestore => 'Відновити права';

  @override
  String get serviceBillingStartDate => 'Початок (UTC, YYYY-MM-DD)';

  @override
  String get serviceBillingEndDate => 'Завершення (UTC, YYYY-MM-DD)';

  @override
  String get serviceBillingError =>
      'Не вдалося оновити підписку. Оновіть та спробуйте ще раз.';

  @override
  String get serviceBillingUnavailable =>
      'Підготовка профілю безкоштовна. Вибір бажаного тарифу не активує підписку.';

  @override
  String get serviceBillingChangeBlocked =>
      'Найближчий платіж уже створено, він надто близько або підписка змінилася. Оновіть дані.';

  @override
  String get serviceReviewWrite => 'Написати відгук';

  @override
  String get serviceReviewEdit => 'Редагувати свій відгук';

  @override
  String get serviceReviewService => 'Отримана послуга';

  @override
  String get serviceReviewRating => 'Оцінка';

  @override
  String get serviceReviewDuplicate =>
      'Для цього постачальника вже є відгук від цього акаунта або з таким текстом.';

  @override
  String get serviceReviewRestricted =>
      'Відгуки доступні клієнтам опублікованого профілю. Не можна оцінювати власний або пов’язаний акаунт.';

  @override
  String get serviceReviewInvalid =>
      'Перевірте доступність послуги, оцінку й текст відгуку (15–1200 символів).';

  @override
  String get serviceReviewConflict => 'Відгук змінено. Оновіть сторінку.';

  @override
  String get serviceReviewQuota => 'Досягнуто денного ліміту відгуків.';

  @override
  String get serviceReviewText => 'Текст відгуку';

  @override
  String get serviceReviewConfirm =>
      'Я отримав цю послугу й описую власний досвід.';

  @override
  String get serviceReviewIncentive =>
      'Мені не платили й не пропонували винагороду за відгук.';

  @override
  String get serviceReviewPolicy =>
      'Публікуються лише відгуки про реальний досвід. Підроблені відгуки, відгуки за винагороду й особисті дані заборонені. STROYKA не підтверджувала угоду. Правила однакові для позитивних і негативних відгуків.';

  @override
  String get serviceReviewPrivacy =>
      'Не вказуйте адреси, дані рахунків і конфіденційні документи.';

  @override
  String get serviceReviewRespond => 'Відповісти на відгук';

  @override
  String get serviceReviewResponse => 'Відповідь постачальника';

  @override
  String get serviceReviewClarify => 'Запитано уточнення';

  @override
  String get serviceReviewClarifyAction => 'Запитати уточнення';

  @override
  String get serviceReviewRemoved => 'Знято з публікації';

  @override
  String get serviceReviewReviewReport => 'Поскаржитися на відгук';

  @override
  String get serviceReviewResponseReport => 'Поскаржитися на відповідь';

  @override
  String get serviceReviewFake => 'Підозра на підробку';

  @override
  String get serviceReviewReward => 'Матеріал за винагороду';

  @override
  String get serviceReviewPrivate => 'Особисті дані';

  @override
  String get serviceReviewAbuse => 'Образи або неприйнятний матеріал';

  @override
  String get serviceReviewUnrelated => 'Не стосується послуги';

  @override
  String get serviceReviewOther => 'Інше порушення правил';

  @override
  String get serviceReviewModeration => 'Модерація відгуків про послуги';

  @override
  String get serviceReviewEmptyQueue => 'Немає справ на модерації';

  @override
  String get serviceReviewDismiss => 'Відхилити скаргу';

  @override
  String get serviceReviewStale =>
      'Версія, на яку поскаржилися, більше не видима.';

  @override
  String get serviceReviewSent => 'Відгук надіслано надавачу послуг';

  @override
  String get serviceReviewSubmitted => 'Надіслано на модерацію';

  @override
  String get serviceReviewReviewError =>
      'Не вдалося виконати дію з відгуком. Перевірте обліковий запис і спробуйте знову.';

  @override
  String get serviceReviewStats => 'Статистика профілю';

  @override
  String get serviceReviewWeek => 'Останні 7 днів';

  @override
  String get serviceReviewMonth => 'Останні 30 днів';

  @override
  String get serviceReviewAllTime => 'За весь час';

  @override
  String get serviceReviewViews => 'Перегляди профілю';

  @override
  String get serviceReviewCalls => 'Натискання «Зателефонувати»';

  @override
  String get serviceReviewEmails => 'Натискання посилання email';

  @override
  String get serviceReviewWebsites => 'Натискання посилання на сайт';

  @override
  String get serviceReviewStatsNote =>
      'Натискання не означають здійснені дзвінки, доставлені листи чи продажі.';

  @override
  String get serviceReviewContinueReview => 'Відкрити відгук';

  @override
  String get serviceReviewRelated =>
      'Не можна залишити відгук про надавача послуг, пов’язаного з вашим обліковим записом.';

  @override
  String get serviceReviewSecureEmail =>
      'Підтвердьте email для входу, щоб надіслати відгук.';

  @override
  String get serviceReviewPublish => 'Опублікувати';

  @override
  String get serviceReviewReject => 'Відхилити';

  @override
  String get serviceReviewReason => 'Причина';

  @override
  String get serviceReviewCustomer => 'Відгук клієнта';

  @override
  String get servicesDirectory => 'Послуги';

  @override
  String get servicesDirectorySearch =>
      'Пошук за послугами, кодами або постачальниками';

  @override
  String get servicesDirectoryLocal => 'Очно';

  @override
  String get servicesDirectoryOnline => 'Онлайн по всій Великій Британії';

  @override
  String get servicesDirectoryLocation => 'Місто, населений пункт або індекс';

  @override
  String get servicesDirectoryFindPlace => 'Знайти місце';

  @override
  String get servicesDirectoryChoosePlace => 'Виберіть місце';

  @override
  String get servicesDirectoryCurrent => 'Моє місцезнаходження';

  @override
  String get servicesDirectoryCurrentDenied =>
      'Геопозиція недоступна. Введіть місто або індекс.';

  @override
  String get servicesDirectoryNoPlace =>
      'Місце не знайдено. Спробуйте найближче місто або індекс.';

  @override
  String get servicesDirectoryLocationFailed =>
      'Не вдалося знайти це місце. Спробуйте ще раз.';

  @override
  String get servicesDirectoryRadius => 'Радіус';

  @override
  String get servicesDirectoryMiles => 'миль';

  @override
  String get servicesDirectoryDistance => 'Приблизна відстань по прямій';

  @override
  String get servicesDirectoryFind => 'Знайти постачальників';

  @override
  String get servicesDirectoryClasses => 'Категорії послуг';

  @override
  String get servicesDirectoryAll => 'Усі послуги';

  @override
  String get servicesDirectoryLanguage => 'Мова спілкування';

  @override
  String get servicesDirectoryNoResults => 'Немає відповідних постачальників';

  @override
  String get servicesDirectoryRefine =>
      'Забагато результатів. Виберіть послугу, зменште радіус або уточніть запит.';

  @override
  String get servicesDirectoryError =>
      'Не вдалося завантажити послуги. Спробуйте ще раз.';

  @override
  String get servicesDirectorySponsored => 'Реклама';

  @override
  String get servicesDirectoryCall => 'Зателефонувати';

  @override
  String get servicesDirectoryEmail => 'Написати на email';

  @override
  String get servicesDirectoryWebsite => 'Відкрити сайт';

  @override
  String get servicesDirectoryContactError => 'Не вдалося відкрити контакт.';

  @override
  String get servicesDirectoryReport => 'Поскаржитися на постачальника';

  @override
  String get servicesDirectoryMisleading => 'Оманлива інформація';

  @override
  String get servicesDirectoryContacts => 'Некоректні контакти';

  @override
  String get servicesDirectoryContent => 'Неприйнятний вміст';

  @override
  String get servicesDirectoryClaims => 'Неправдиві відомості про послуги';

  @override
  String get servicesDirectoryFraud => 'Підозра на шахрайство';

  @override
  String get servicesDirectoryNote => 'Подробиці (необов’язково)';

  @override
  String get servicesDirectorySend => 'Надіслати скаргу';

  @override
  String get servicesDirectoryReported => 'Скаргу надіслано';

  @override
  String get servicesDirectoryReportFailed => 'Не вдалося надіслати скаргу.';

  @override
  String get servicesCompanyLookup => 'Пошук у реєстрі Companies House';

  @override
  String get servicesHome => 'Головна';

  @override
  String get servicesReviews => 'Відгуки';

  @override
  String get servicesSignOut => 'Вийти';

  @override
  String get servicesDelivery => 'Формат надання послуг';

  @override
  String get servicesViewPublic => 'Відкрити публічний профіль';

  @override
  String get servicesRemove => 'Видалити послугу';

  @override
  String get servicesClear => 'Очистити пошук';

  @override
  String get servicesCredentials =>
      'Введіть дійсну електронну адресу й пароль від шести символів.';

  @override
  String get servicesSeparateAccount =>
      'Для послуг потрібен окремий обліковий запис.';

  @override
  String get servicesCouldNotSave => 'Не вдалося зберегти. Спробуйте ще раз.';

  @override
  String get servicesProviderType => 'Тип надавача';

  @override
  String get servicesIndividual => 'Приватний фахівець';

  @override
  String get servicesAdviser => 'Незалежний консультант';

  @override
  String get servicesAssistant => 'Адміністративний помічник';

  @override
  String get servicesSelfEmployed => 'Самозайнята особа';

  @override
  String get servicesSoleTrader => 'Фізична особа-підприємець';

  @override
  String get servicesCompany => 'Компанія з обмеженою відповідальністю';

  @override
  String get servicesTraining => 'Навчальна організація';

  @override
  String get servicesOther => 'Інша форма';

  @override
  String get servicesSelect => 'Виберіть послуги';

  @override
  String get servicesSearch => 'Пошук послуг, назв або кодів';

  @override
  String get servicesSelected => 'Вибрані послуги';

  @override
  String get servicesKeepSelecting => 'Продовжити вибір';

  @override
  String get servicesMissing => 'Не знайшли потрібну послугу?';

  @override
  String get servicesCode => 'Код кваліфікації (необов’язково)';

  @override
  String get servicesSource => 'Посилання на офіційне джерело (необов’язково)';

  @override
  String get servicesExplanation => 'Пояснення (необов’язково)';

  @override
  String get servicesServiceName => 'Назва послуги';

  @override
  String get servicesSuggestCategory => 'Запропонована категорія';

  @override
  String get servicesPublicName => 'Ім’я або назва компанії';

  @override
  String get servicesProfessional => 'Професійна інформація (необов’язково)';

  @override
  String get servicesCompanyNumber => 'Номер Companies House (необов’язково)';

  @override
  String get servicesLanguages => 'Мови спілкування';

  @override
  String get servicesOnline => 'Послуги онлайн';

  @override
  String get servicesInPerson => 'Послуги наживо';

  @override
  String get servicesPrivateAddress => 'Приватна адреса (необов’язково)';

  @override
  String get servicesPrivatePostcode =>
      'Приватний поштовий індекс (необов’язково)';

  @override
  String get servicesBusinessEmail => 'Робоча електронна адреса';

  @override
  String get servicesWebsite => 'Сайт';

  @override
  String get servicesTelephone => 'Телефон';

  @override
  String get servicesShowTelephone => 'Показувати телефон публічно';

  @override
  String get servicesShowEmail => 'Показувати робочу адресу публічно';

  @override
  String get servicesShowWebsite => 'Показувати сайт публічно';

  @override
  String get servicesReview => 'Перевірте публічний профіль';

  @override
  String get servicesSubscription => 'Підписка';

  @override
  String get servicesNoPayment =>
      'Налаштування оплати ще недоступне. Платіж не списується, підписка не активується.';

  @override
  String get servicesDashboard => 'Кабінет надавача';

  @override
  String get servicesReviewsEmpty => 'Поки немає відгуків про послуги.';

  @override
  String get servicesManageServices => 'Керування послугами';

  @override
  String get servicesEditContacts => 'Редагувати контакти';

  @override
  String get servicesEditLocation => 'Редагувати місцезнаходження';

  @override
  String get servicesVisibility => 'Видимість профілю';

  @override
  String get servicesShowListing => 'Показати профіль';

  @override
  String get servicesHide => 'Приховати профіль';

  @override
  String get servicesHidden => 'Не опубліковано';

  @override
  String get servicesPublished => 'Опубліковано';

  @override
  String get servicesGallery => 'Фотографії послуг';

  @override
  String get servicesLogo => 'Додати або замінити логотип';

  @override
  String get servicesCover => 'Додати або замінити обкладинку';

  @override
  String get servicesAddPhoto => 'Додати фото';

  @override
  String get servicesPhotoFailed => 'Не вдалося зберегти фото.';

  @override
  String get servicesNoMatches => 'Відповідних послуг немає.';

  @override
  String get servicesMore => 'Завантажити ще';

  @override
  String get servicesRequired => 'Заповніть указані поля.';

  @override
  String get servicesPublicContacts => 'Публічні контакти';

  @override
  String get servicesEnablePublicContact =>
      'Щоб подати профіль на розгляд, увімкніть публічний показ хоча б одного дійсного контакту: телефону, робочої пошти або сайту з HTTPS.';

  @override
  String get servicesInvalidPublicContact => 'Виправте публічний контакт';

  @override
  String get servicesProposalSubmitted => 'Запит надіслано на розгляд.';

  @override
  String get servicesProposalSendFailed =>
      'Не вдалося надіслати запит. Перевірте з’єднання та спробуйте ще раз.';

  @override
  String get servicesVerify =>
      'Підтвердьте адресу для входу перед поданням профілю до публічного каталогу.';

  @override
  String get servicesTermsTitle => 'Умови використання';

  @override
  String get servicesAcceptTerms => 'Я приймаю умови використання.';

  @override
  String get servicesSelectPlan => 'Вибрати тариф';

  @override
  String get servicesPreferredPlan => 'Бажаний тариф';

  @override
  String get servicesSendVerification => 'Надіслати лист для підтвердження';

  @override
  String get servicesVerificationSent => 'Лист для підтвердження надіслано.';

  @override
  String get servicesDraftSaved => 'Чернетку збережено';

  @override
  String get servicesDraftConflict =>
      'Профіль змінено в іншому місці. Оновіть дані перед збереженням.';

  @override
  String get servicesContinueAccount => 'Продовжити реєстрацію послуг';

  @override
  String get servicesPrivatePhotos =>
      'Збережені фото видно в опублікованому профілі, якщо тариф включає галерею. Не додавайте сюди особисті документи.';

  @override
  String get serviceCatalogue => 'Каталог послуг';

  @override
  String get serviceCatalogueProposal => 'Запропонувати послугу';

  @override
  String get serviceCataloguePending => 'На розгляді';

  @override
  String get serviceCatalogueApproved => 'Схвалено';

  @override
  String get serviceCatalogueMerged => 'Об’єднано';

  @override
  String get serviceCatalogueRejected => 'Відхилено';

  @override
  String get serviceProviderRole => 'Надавач послуг';

  @override
  String get serviceProviderUnavailable =>
      'Розділ послуг поки недоступний для цього облікового запису.';

  @override
  String get vacancyAiFill => 'Заповнити з ШІ';

  @override
  String get vacancyAiAdd => 'Уточнити з ШІ';

  @override
  String get vacancyAiPrompt => 'Опишіть вакансію своїми словами.';

  @override
  String get vacancyAiStart => 'Почати запис';

  @override
  String get vacancyAiStop => 'Зупинити запис';

  @override
  String get vacancyAiCancel => 'Скасувати';

  @override
  String get vacancyAiRetry => 'Повторити заповнення';

  @override
  String get vacancyAiRecording => 'Триває запис…';

  @override
  String vacancyAiRecordingLimit(String time) {
    return 'Максимальна тривалість запису: $time';
  }

  @override
  String get vacancyAiTranscribing => 'Розпізнаємо мовлення…';

  @override
  String get vacancyAiProcessing => 'Обробляємо вакансію…';

  @override
  String get vacancyAiMicDenied =>
      'Дозвольте доступ до мікрофона в налаштуваннях пристрою.';

  @override
  String get vacancyAiTooShort => 'Запис закороткий. Спробуйте ще раз.';

  @override
  String get vacancyAiInvalidRecording =>
      'Не вдалося прочитати запис. Запишіть ще раз.';

  @override
  String get vacancyAiNoSpeech => 'Мовлення не розпізнано. Запишіть ще раз.';

  @override
  String get vacancyAiConnection =>
      'Не вдалося підключитися. Перевірте інтернет і спробуйте ще раз.';

  @override
  String get vacancyAiLimit =>
      'Ліміт використання ШІ вичерпано. Форму можна заповнити вручну.';

  @override
  String get vacancyAiUnavailable =>
      'Зараз заповнення з ШІ недоступне для цього облікового запису.';

  @override
  String get vacancyAiTranscriptionFailed =>
      'Не вдалося розпізнати мовлення. Спробуйте записати ще раз.';

  @override
  String get vacancyAiExtractionFailed =>
      'Не вдалося заповнити форму за записом. Введені дані не змінено.';

  @override
  String get vacancyAiReview => 'Перевірте зміни';

  @override
  String get vacancyAiApply => 'Застосувати зміни';

  @override
  String vacancyAiCheck(String fields) {
    return 'Перевірте: $fields';
  }

  @override
  String vacancyAiMissing(String fields) {
    return 'Не заповнено або потребує уточнення: $fields';
  }

  @override
  String vacancyAiBefore(String value) {
    return 'Було: $value';
  }

  @override
  String get vacancyAiEmptyValue => 'Не вказано';

  @override
  String get vacancyAiNoChanges => 'Немає змін для застосування.';

  @override
  String get vacancyAiChooseSite => 'Виберіть потрібний об’єкт';

  @override
  String vacancyAiLinkedSite(String name) {
    return 'Прив’язати до об’єкта: $name';
  }

  @override
  String get vacancyAiUnlinkedSite =>
      'Вакансію буде відв’язано від попереднього об’єкта.';

  @override
  String get vacancyAiAddressLine2 => 'Рядок адреси 2';

  @override
  String get vacancyAiAddressLine3 => 'Рядок адреси 3';

  @override
  String get vacancyAiCounty => 'Графство';

  @override
  String get vacancyAiSchedule => 'Графік роботи';

  @override
  String get vacancyAiDetails => 'Дані вакансії';

  @override
  String get chooseLanguage => 'Мова застосунку';

  @override
  String get languageNotSaved => 'Не вдалося зберегти мову.';

  @override
  String get appLanguage => 'Мова застосунку';

  @override
  String get jobs => 'Вакансії';

  @override
  String get map => 'Мапа';

  @override
  String get applications => 'Заявки';

  @override
  String get chat => 'Чати';

  @override
  String get profile => 'Профіль';

  @override
  String get calendar => 'Календар';

  @override
  String get notifications => 'Сповіщення';

  @override
  String get opportunities => 'Запрошення';

  @override
  String get profileMyAccount => 'Профіль і акаунт';

  @override
  String get admin => 'Адміністратор';

  @override
  String get info => 'Інформація';

  @override
  String get contacts => 'Контакти';

  @override
  String get photos => 'Фото';

  @override
  String get vacancies => 'Вакансії';

  @override
  String get teams => 'Бригади';

  @override
  String get team => 'Бригада';

  @override
  String get single => 'Особисті';

  @override
  String get worker => 'Працівник';

  @override
  String get employer => 'Роботодавець';

  @override
  String get company => 'Компанія';

  @override
  String get workerProfile => 'Профіль працівника';

  @override
  String get companyProfile => 'Профіль компанії';

  @override
  String get billing => 'Оплата';

  @override
  String get search => 'Пошук';

  @override
  String get filter => 'Фільтр';

  @override
  String get filters => 'Фільтри';

  @override
  String get sort => 'Сортування';

  @override
  String get back => 'Назад';

  @override
  String get next => 'Далі';

  @override
  String get previous => 'Назад';

  @override
  String get close => 'Закрити';

  @override
  String get cancel => 'Скасувати';

  @override
  String get save => 'Зберегти';

  @override
  String get done => 'Готово';

  @override
  String get delete => 'Видалити';

  @override
  String get add => 'Додати';

  @override
  String get create => 'Створити';

  @override
  String get edit => 'Редагувати';

  @override
  String get yes => 'Так';

  @override
  String get skip => 'Пропустити';

  @override
  String get continueAction => 'Продовжити';

  @override
  String get send => 'Надіслати';

  @override
  String get retry => 'Повторити';

  @override
  String get tryAgain => 'Спробувати ще раз';

  @override
  String get refresh => 'Оновити';

  @override
  String get refreshStatus => 'Оновити статус';

  @override
  String get open => 'Відкрити';

  @override
  String get openProfile => 'Відкрити профіль';

  @override
  String get actions => 'Дії';

  @override
  String get menu => 'Меню';

  @override
  String get noActionsAvailable => 'Немає доступних дій';

  @override
  String get reset => 'Скинути';

  @override
  String get loading => 'Завантаження…';

  @override
  String get email => 'Ел. пошта';

  @override
  String get emailAddress => 'Адреса ел. пошти';

  @override
  String get phone => 'Телефон';

  @override
  String get phoneNumber => 'Номер телефону';

  @override
  String get contactPhone => 'Контактний телефон';

  @override
  String get contactEmail => 'Контактна пошта';

  @override
  String get password => 'Пароль';

  @override
  String get accountType => 'Тип акаунта';

  @override
  String get name => 'Ім’я';

  @override
  String get fullName => 'Ім’я та прізвище';

  @override
  String get firstName => 'Ім’я';

  @override
  String get lastName => 'Прізвище';

  @override
  String get companyName => 'Назва компанії';

  @override
  String get nickname => 'Псевдонім';

  @override
  String get website => 'Сайт';

  @override
  String get postcode => 'Поштовий індекс';

  @override
  String get addressLine1 => 'Адреса, рядок 1';

  @override
  String get addressLine2 => 'Адреса, рядок 2';

  @override
  String get addressLine3 => 'Адреса, рядок 3';

  @override
  String get townCity => 'Місто';

  @override
  String get county => 'Графство';

  @override
  String get country => 'Країна';

  @override
  String get about => 'Про себе';

  @override
  String get signIn => 'Увійти';

  @override
  String get signUp => 'Зареєструватися';

  @override
  String get enter => 'Увійти';

  @override
  String get registration => 'Реєстрація';

  @override
  String get registerWithEmail => 'Реєстрація через пошту';

  @override
  String get signInWithEmail => 'Вхід через пошту';

  @override
  String get signInEmailPassword => 'Увійти з поштою та паролем';

  @override
  String get forgotPassword => 'Забули пароль?';

  @override
  String get passwordRecovery => 'Відновлення пароля';

  @override
  String get restoreAccess => 'Відновити доступ';

  @override
  String get backToSignIn => 'Повернутися до входу';

  @override
  String get createYourAccount => 'Створіть акаунт';

  @override
  String get createAccount => 'Створити акаунт';

  @override
  String get createNewAccount => 'Створити новий акаунт';

  @override
  String get loginExisting => 'Увійти в наявний акаунт';

  @override
  String get addAnotherAccount => 'Додати акаунт';

  @override
  String get logInAndLink => 'Увійти й прив’язати';

  @override
  String get accountLinkPrompt =>
      'Увійдіть у наявний акаунт STROYKA або створіть новий.';

  @override
  String get cancelRegistration => 'Скасувати реєстрацію';

  @override
  String get cancelRegistrationQuestion => 'Скасувати реєстрацію?';

  @override
  String get leaveRegistration => 'Перервати реєстрацію?';

  @override
  String get keepRegistering => 'Продовжити реєстрацію';

  @override
  String get discardRegistration => 'Видалити чернетку реєстрації';

  @override
  String get stay => 'Залишитися';

  @override
  String get useLogin => 'Перейти до входу';

  @override
  String get verifyEmail => 'Підтвердити пошту';

  @override
  String get verifyYourEmail => 'Підтвердьте пошту';

  @override
  String get verifyPhone => 'Підтвердити телефон';

  @override
  String get verifyYourPhone => 'Підтвердьте номер телефону';

  @override
  String get checkEmail => 'Перевірте пошту';

  @override
  String get changeEmail => 'Змінити пошту';

  @override
  String get changePhone => 'Змінити номер телефону';

  @override
  String get sendVerificationLink => 'Надіслати посилання для підтвердження';

  @override
  String get sendSms => 'Надіслати SMS';

  @override
  String get sendSmsCode => 'Надіслати код у SMS';

  @override
  String get smsIntro => 'Ми надішлемо код підтвердження в SMS.';

  @override
  String get verificationCode => '6-значний код підтвердження';

  @override
  String get verificationRequired => 'Потрібне підтвердження';

  @override
  String get verification => 'Підтвердження';

  @override
  String get verify => 'Підтвердити';

  @override
  String get profileReady => 'Ваш профіль готовий';

  @override
  String get registrationCompleted => 'Реєстрацію завершено';

  @override
  String get couldNotSaveProfile => 'Не вдалося зберегти профіль';

  @override
  String get profileSaved => 'Профіль збережено';

  @override
  String get saveProfile => 'Зберегти профіль';

  @override
  String get authenticationMethod => 'Спосіб входу';

  @override
  String get authenticationMethods => 'Способи входу';

  @override
  String get passwordLogin => 'Вхід за паролем';

  @override
  String get biometricLogin => 'Вхід за біометрією';

  @override
  String get simpleEnter => 'Швидкий вхід';

  @override
  String get biometricUnavailable => 'Вхід за біометрією недоступний';

  @override
  String get biometricNotSetUp => 'Вхід за біометрією не налаштовано.';

  @override
  String get biometricUsePassword =>
      'Не вдалося увійти за біометрією. Спробуйте увійти з паролем.';

  @override
  String get restoreSessionError =>
      'Не вдалося відновити сеанс. Увійдіть з поштою та паролем.';

  @override
  String get signInAgainVerifyPhone =>
      'Увійдіть знову, щоб підтвердити номер телефону.';

  @override
  String get accountLoadError => 'Не вдалося завантажити акаунт. Повторити';

  @override
  String get accountsLoadError => 'Не вдалося завантажити акаунти. Повторити';

  @override
  String get openVerificationEmail =>
      'Відкрийте посилання з листа. Перевірте вхідні та папку «Спам», а потім поверніться сюди.';

  @override
  String get openFirebaseVerification =>
      'Відкрийте посилання підтвердження від Firebase, поверніться в застосунок і натисніть «Оновити».';

  @override
  String get smsUnavailable => 'Підтвердження через SMS поки недоступне.';

  @override
  String get legalConsent => 'Згода з умовами';

  @override
  String get legalAgeIntro =>
      'Підтвердьте, що вам виповнилося 18 років і ви погоджуєтеся з обов’язковими документами платформи.';

  @override
  String get legalAgeConfirm =>
      'Підтверджую, що мені виповнилося 18 років і я погоджуюся з обов’язковими документами.';

  @override
  String get versionLabel => 'Версія';

  @override
  String get effective => 'Чинний з';

  @override
  String get reviewRegistration => 'Перевірте реєстраційні дані';

  @override
  String get backToDetails => 'Назад до даних';

  @override
  String get addProfileDetails => 'Доповніть профіль';

  @override
  String get optionalProfileDetails =>
      'Ці дані необов’язкові. Їх можна додати пізніше.';

  @override
  String get experience => 'Досвід';

  @override
  String get years => 'Років';

  @override
  String get months => 'Місяців';

  @override
  String get experienceYears => 'Стаж, років';

  @override
  String get experienceDetails => 'Докладніше про досвід';

  @override
  String get certificates => 'Сертифікати';

  @override
  String get certifications => 'Сертифікація';

  @override
  String get qualifications => 'Кваліфікація';

  @override
  String get permitsLicences => 'Дозволи й ліцензії';

  @override
  String get educationOptional => 'Освіта (необов’язково)';

  @override
  String get previousWork => 'Попередні роботи';

  @override
  String get references => 'Рекомендації';

  @override
  String get referencesOptional => 'Рекомендації (необов’язково)';

  @override
  String get addReference => 'Додати рекомендацію';

  @override
  String get refereeName => 'Ім’я того, хто рекомендує';

  @override
  String get companyRole => 'Компанія / посада';

  @override
  String get contactPerson => 'Контактна особа';

  @override
  String get mainPhone => 'Основний телефон';

  @override
  String get additionalPhones => 'Додаткові телефони';

  @override
  String get addPhone => 'Додати телефон';

  @override
  String get companyPostcode => 'Поштовий індекс компанії';

  @override
  String get companyAddressLine1 => 'Адреса компанії, рядок 1';

  @override
  String get ourGoals => 'Наші цілі й завдання';

  @override
  String get ourAdvantages => 'Наші переваги';

  @override
  String get ourClients => 'Наші клієнти';

  @override
  String get whoWeAre => 'Про компанію';

  @override
  String get ourHistory => 'Наша історія';

  @override
  String get aboutCompany => 'Про компанію';

  @override
  String get profileHeaderBackground => 'Тло профілю';

  @override
  String get chooseBackground => 'Вибрати тло';

  @override
  String get chooseAvatar => 'Вибрати аватар';

  @override
  String get positionAvatar => 'Розташуйте аватар';

  @override
  String get useAvatar => 'Використати аватар';

  @override
  String get dragPinch =>
      'Перетягніть фото. Масштаб змінюється двома пальцями.';

  @override
  String get workGallery => 'Галерея робіт';

  @override
  String get myWorkGallery => 'Моя галерея робіт';

  @override
  String get noWorkPhotos => 'Поки немає фото робіт';

  @override
  String get noCompanyPhotos => 'Поки немає фото компанії';

  @override
  String get removePhoto => 'Видалити фото';

  @override
  String get support => 'Підтримка';

  @override
  String get settings => 'Налаштування';

  @override
  String get myAccount => 'Мій акаунт';

  @override
  String get aboutApp => 'Про застосунок';

  @override
  String get logout => 'Вийти';

  @override
  String get deleteAccount => 'Видалити акаунт';

  @override
  String get editProfile => 'Редагувати профіль';

  @override
  String get inboxAdmin => 'Повідомлення адміністратора';

  @override
  String get viewAdminMessage => 'Відкрити повідомлення адміністратора';

  @override
  String get subscriptions => 'Підписки';

  @override
  String get jobSubscription => 'Підписка на вакансії';

  @override
  String get apply => 'Подати заявку';

  @override
  String get applied => 'Заявку подано';

  @override
  String get notApplied => 'Немає заявки';

  @override
  String get pending => 'На розгляді';

  @override
  String get review => 'Розгляд';

  @override
  String get accepted => 'Прийнято';

  @override
  String get rejected => 'Відхилено';

  @override
  String get left => 'Залишилося';

  @override
  String get withdrawn => 'Відкликано';

  @override
  String get offer => 'Пропозиція роботи';

  @override
  String get offers => 'Пропозиції';

  @override
  String get makeOffer => 'Запропонувати роботу';

  @override
  String get sendOffer => 'Надіслати пропозицію';

  @override
  String get offerSent => 'Пропозицію надіслано';

  @override
  String get offerAccepted => 'Пропозицію прийнято';

  @override
  String get offerRejected => 'Пропозицію відхилено';

  @override
  String get offerWithdrawn => 'Пропозицію відкликано';

  @override
  String get acceptOffer => 'Прийняти пропозицію';

  @override
  String get rejectOffer => 'Відхилити пропозицію';

  @override
  String get withdrawOffer => 'Відкликати пропозицію';

  @override
  String get reject => 'Відхилити';

  @override
  String get offerDetails => 'Умови пропозиції';

  @override
  String get yourOffer => 'Ваша пропозиція';

  @override
  String get offerDetailsOptional => 'Умови пропозиції (необов’язково)';

  @override
  String get noOfferDetails => 'Умови пропозиції не вказано';

  @override
  String get offerReviewPrompt =>
      'Перевірте пропозицію перед надсиланням. Обов’язкова лише дата початку.';

  @override
  String offerRecipient(String value) {
    return 'Кому: $value';
  }

  @override
  String labelValue(String label, String value) {
    return '$label: $value';
  }

  @override
  String get startDateRequired => 'Дата початку (обов’язково)';

  @override
  String get selectStartDate => 'Виберіть дату початку.';

  @override
  String get futureStartDate => 'Виберіть сьогоднішню або майбутню дату.';

  @override
  String get invalidRate => 'Вкажіть ставку або ціну більше нуля.';

  @override
  String get chooseDeadline => 'Вкажіть дату й час завершення дії пропозиції.';

  @override
  String get futureDeadline =>
      'Строк дії пропозиції має завершуватись у майбутньому.';

  @override
  String get workEndAfterStart =>
      'Час завершення має бути після початку роботи.';

  @override
  String get couldNotAcceptOffer => 'Не вдалося прийняти пропозицію';

  @override
  String get couldNotRejectOffer => 'Не вдалося відхилити пропозицію';

  @override
  String get couldNotSendOffer => 'Не вдалося надіслати пропозицію';

  @override
  String get trade => 'Професія';

  @override
  String get tradeRole => 'Професія / посада';

  @override
  String get primaryTrade => 'Основна професія';

  @override
  String get addTrade => 'Додати професію';

  @override
  String get searchTrades => 'Пошук будівельних професій';

  @override
  String get workFormat => 'Формат роботи';

  @override
  String get workFormatsHint => 'Погодинна оплата, за проєкт, договірна';

  @override
  String get daywork => 'Погодинна оплата';

  @override
  String get price => 'Ціна за проєкт';

  @override
  String get negotiable => 'Договірна';

  @override
  String get notSpecified => 'Не вказано';

  @override
  String get priceGbp => 'Ціна за проєкт (£)';

  @override
  String get rateGbp => 'Ставка (£)';

  @override
  String get projectPrice => 'Загальна ціна за проєкт';

  @override
  String get hourlyRate => 'Погодинна ставка';

  @override
  String get rateAmount => 'Розмір ставки';

  @override
  String get ratePrice => 'Ставка / ціна';

  @override
  String get workPeriod => 'Період роботи';

  @override
  String get hoursPerWeek => 'Годин на тиждень';

  @override
  String get workSchedule => 'Графік роботи';

  @override
  String get schedule => 'Графік';

  @override
  String get workStarts => 'Початок роботи';

  @override
  String get workEnds => 'Кінець роботи';

  @override
  String get selectTime => 'Вибрати час';

  @override
  String get clearWorkStart => 'Видалити час початку';

  @override
  String get clearWorkEnd => 'Видалити час завершення';

  @override
  String get sitePostcode => 'Поштовий індекс об’єкта';

  @override
  String get siteAddressLine1 => 'Адреса об’єкта, рядок 1';

  @override
  String get siteAddress => 'Адреса об’єкта';

  @override
  String get firstDay => 'Що потрібно в перший день';

  @override
  String get offerRequirementsHint =>
      'Документи, сертифікати, інструменти, ЗІЗ тощо.';

  @override
  String get offerDescription => 'Опис пропозиції';

  @override
  String get offerDescriptionHint => 'Додаткові умови, примітки чи очікування';

  @override
  String get offerValidUntil => 'Пропозиція дійсна до';

  @override
  String get validUntil => 'Дійсне до';

  @override
  String get clearDeadline => 'Прибрати строк дії';

  @override
  String get durationExample => '2 тижні, 3 місяці, без строку';

  @override
  String get scheduleExample => '7:00–17:00, перерва 1 година';

  @override
  String get startDate => 'Дата початку';

  @override
  String get endDate => 'Дата завершення';

  @override
  String get date => 'Дата';

  @override
  String get time => 'Час';

  @override
  String get start => 'Початок';

  @override
  String get end => 'Завершення';

  @override
  String get workingHours => 'Робочі години';

  @override
  String get toolsEquipment => 'Інструменти й обладнання';

  @override
  String get ppe => 'ЗІЗ';

  @override
  String get licences => 'Ліцензії';

  @override
  String get permits => 'Дозволи';

  @override
  String get induction => 'Вступний інструктаж';

  @override
  String get inductionTime => 'Час інструктажу';

  @override
  String get recipient => 'Одержувач';

  @override
  String get vacancy => 'Вакансія';

  @override
  String get location => 'Місце';

  @override
  String get site => 'Об’єкт';

  @override
  String get siteLocation => 'Об’єкт / місце';

  @override
  String get description => 'Опис';

  @override
  String get jobDescription => 'Опис вакансії';

  @override
  String get responsibilities => 'Обов’язки';

  @override
  String get candidateRequirements => 'Вимоги до кандидата';

  @override
  String get requirements => 'Вимоги';

  @override
  String get requiredDocuments => 'Обов’язкові документи й сертифікати';

  @override
  String get additionalInformation => 'Додаткова інформація';

  @override
  String get durationField => 'Тривалість (наприклад, 2 тижні)';

  @override
  String get expectedStartDate => 'Очікувана дата початку';

  @override
  String get expectedStartHelp =>
      'Вкажіть очікувану або приблизну дату початку робіт.';

  @override
  String get workersNeeded => 'Кількість працівників';

  @override
  String get withdrawApplication => 'Відкликати заявку';

  @override
  String get reopenApplication => 'Відновити заявку';

  @override
  String get couldNotUpdateApplication => 'Не вдалося оновити заявку';

  @override
  String get couldNotSendApplication => 'Не вдалося надіслати заявку';

  @override
  String get applicationSent => 'Заявку надіслано';

  @override
  String get teamApplicationSent => 'Заявку бригади надіслано';

  @override
  String get applicationWithdrawn => 'Заявку відкликано';

  @override
  String get couldNotWithdrawApplication => 'Не вдалося відкликати заявку';

  @override
  String get applicationNotFound => 'Заявку не знайдено';

  @override
  String get applyForJob => 'Подати заявку на вакансію';

  @override
  String get applyAsWorker => 'Подати особисту заявку';

  @override
  String get applyAsTeam => 'Подати заявку від бригади';

  @override
  String get application => 'Заявка';

  @override
  String get applicants => 'Кандидати';

  @override
  String get hiredWorkers => 'Найняті працівники';

  @override
  String get workerHired => 'Працівника найнято';

  @override
  String get filterApplications => 'Фільтр заявок';

  @override
  String get sortApplications => 'Сортування заявок';

  @override
  String get status => 'Статус';

  @override
  String get clearFilters => 'Скинути фільтри';

  @override
  String get oldestFirst => 'Спочатку старі';

  @override
  String get newestFirst => 'Спочатку нові';

  @override
  String get showOnMap => 'Показати на мапі';

  @override
  String get showLocationOnMap => 'Показати місце на мапі';

  @override
  String get viewVacancy => 'Відкрити вакансію';

  @override
  String get notInterested => 'Не цікавить';

  @override
  String get searchJobs => 'Пошук вакансій';

  @override
  String get searchMapJobs => 'Пошук вакансій на мапі';

  @override
  String get searchArea => 'Шукати в цій області';

  @override
  String get yourLocation => 'Ваше місцезнаходження';

  @override
  String get jobsMap => 'Мапа вакансій';

  @override
  String get job => 'Вакансія';

  @override
  String get savedJobs => 'Збережені вакансії';

  @override
  String get saveJob => 'Зберегти вакансію';

  @override
  String get removeSaved => 'Прибрати зі збережених';

  @override
  String get showSaved => 'Показати збережені вакансії';

  @override
  String get showAllJobs => 'Показати всі вакансії';

  @override
  String get allJobs => 'Усі вакансії';

  @override
  String get myJobs => 'Мої вакансії';

  @override
  String get marketJobs => 'Вакансії ринку';

  @override
  String get postJob => 'Створити вакансію';

  @override
  String get editJob => 'Редагувати вакансію';

  @override
  String get deleteJob => 'Видалити вакансію';

  @override
  String get deleteVacancy => 'Видалити вакансію';

  @override
  String get confirmDeleteJob => 'Видалити цю вакансію?';

  @override
  String get completeJob => 'Завершити роботу';

  @override
  String get makeActive => 'Активувати';

  @override
  String get makeInactive => 'Деактивувати';

  @override
  String get subscribeJobs => 'Підписатися на вакансії';

  @override
  String get jobsRefreshError =>
      'Не вдалося оновити вакансії. Показано поточні результати.';

  @override
  String get vacanciesRefreshError =>
      'Не вдалося оновити вакансії. Показано поточні результати.';

  @override
  String get jobsLoadError => 'Не вдалося завантажити вакансії. Повторити';

  @override
  String get applicationsLoadError =>
      'Не вдалося завантажити заявки. Повторити';

  @override
  String get noMatchingJobs => 'Відповідних вакансій не знайдено.';

  @override
  String get expandLocation => 'Розширити область пошуку';

  @override
  String get changeTrade => 'Змінити професію';

  @override
  String get removeDatePreference => 'Прибрати обмеження за датою';

  @override
  String get clearSearchFilters => 'Скинути фільтри пошуку';

  @override
  String get couldNotSaveJob => 'Не вдалося зберегти вакансію';

  @override
  String get vacancyReview => 'Вакансію надіслано на перевірку';

  @override
  String get vacancyEditReview => 'Зміни надіслано на перевірку';

  @override
  String get vacancyUnavailable => 'Ця вакансія більше недоступна';

  @override
  String get searchRoleCompany => 'Пошук професії чи компанії';

  @override
  String get enterRoleCompany => 'Введіть професію або назву компанії';

  @override
  String get distance => 'Відстань';

  @override
  String get distanceFromCity => 'Відстань від міста';

  @override
  String get distancePostcodeHelp =>
      'Відстань обчислюється від цього поштового індексу.';

  @override
  String get cities => 'Міста';

  @override
  String get salaryPay => 'Оплата';

  @override
  String get payRange => 'Виберіть діапазон погодинної оплати';

  @override
  String get employmentType => 'Тип зайнятості';

  @override
  String get searchPostcode => 'Знайти за індексом';

  @override
  String get enterAddressManually => 'Ввести адресу вручну';

  @override
  String get availableFrom => 'Доступний з';

  @override
  String availableFromDate(String value) {
    return 'Доступний з $value';
  }

  @override
  String get availableNow => 'Доступний зараз';

  @override
  String get busy => 'Зайнятий';

  @override
  String get notLooking => 'Не шукає роботу';

  @override
  String get editAvailability => 'Змінити доступність';

  @override
  String get workAvailability => 'Готовність до роботи';

  @override
  String get clearAvailabilityDate => 'Видалити дату доступності';

  @override
  String get couldNotUpdateAvailability => 'Не вдалося оновити доступність.';

  @override
  String get allowInvites =>
      'Дозволити перевіреним роботодавцям надсилати відповідні запрошення через STROYKA';

  @override
  String get invitePrivacy =>
      'Запрошення залишаються в STROYKA. Телефон, пошту й точну адресу не передаємо.';

  @override
  String get currentNextWork => 'Поточна й майбутня робота';

  @override
  String get message => 'Повідомлення';

  @override
  String get messages => 'Повідомлення';

  @override
  String get myChats => 'Мої чати';

  @override
  String get newMessage => 'Нове повідомлення';

  @override
  String get recentChat => 'Нещодавній чат';

  @override
  String get searchChatTargets => 'Пошук користувачів, бригад чи чатів';

  @override
  String get searchUsersTeams => 'Пошук користувачів або бригад';

  @override
  String get searchChats => 'Пошук чатів';

  @override
  String get closeSearch => 'Закрити пошук';

  @override
  String get reply => 'Відповісти';

  @override
  String get copy => 'Копіювати';

  @override
  String get forward => 'Переслати';

  @override
  String get deleteForMe => 'Видалити у себе';

  @override
  String get deleteForEveryone => 'Видалити для всіх';

  @override
  String get deleteItem => 'Видалити елемент';

  @override
  String get deleteItemConfirm => 'Видалити цей елемент?';

  @override
  String get editMessage => 'Редагувати повідомлення';

  @override
  String get messageDeleted => 'Повідомлення видалено';

  @override
  String get edited => 'відредаговано';

  @override
  String get typeMessage => 'Введіть повідомлення';

  @override
  String get cancelReply => 'Скасувати відповідь';

  @override
  String get videos => 'Відео';

  @override
  String get files => 'Файли';

  @override
  String get attachFiles => 'Додати файли';

  @override
  String get voiceMessage => 'Голосове повідомлення';

  @override
  String get chatLoadError => 'Не вдалося завантажити чат.';

  @override
  String get couldNotOpenChat => 'Не вдалося відкрити чат';

  @override
  String get noChats => 'Поки немає чатів';

  @override
  String get chatUnavailable => 'Цей чат більше недоступний';

  @override
  String get typing => 'друкує…';

  @override
  String get call => 'Зателефонувати';

  @override
  String get callWorker => 'Зателефонувати працівнику';

  @override
  String get callTeam => 'Зателефонувати бригаді';

  @override
  String get messageWorker => 'Написати працівнику';

  @override
  String get messageEmployer => 'Написати роботодавцю';

  @override
  String get messageTeam => 'Написати бригаді';

  @override
  String get messageCompany => 'Написати компанії';

  @override
  String get messageToWorker => 'Повідомлення працівнику';

  @override
  String get messageToEmployer => 'Повідомлення роботодавцю';

  @override
  String get messageNegotiation => 'Написати / Обговорити';

  @override
  String get reportChat => 'Поскаржитися на чат';

  @override
  String get reportWorker => 'Поскаржитися на працівника';

  @override
  String get reportCompany => 'Поскаржитися на компанію';

  @override
  String get reportJob => 'Поскаржитися на вакансію';

  @override
  String get previousImage => 'Попереднє фото';

  @override
  String get nextImage => 'Наступне фото';

  @override
  String get addPhoto => 'Додати фото';

  @override
  String get event => 'Подія';

  @override
  String get reminder => 'Нагадування';

  @override
  String get title => 'Назва';

  @override
  String get alert => 'Сповіщення';

  @override
  String get notesOptional => 'Нотатки (необов’язково)';

  @override
  String get optionalNote => 'Необов’язкова нотатка';

  @override
  String get type => 'Тип';

  @override
  String get addToCalendar => 'Додати до календаря';

  @override
  String get addToPhoneCalendar => 'Додати до календаря телефона';

  @override
  String get calendarLoadError => 'Не вдалося завантажити календар. Повторити';

  @override
  String get previousMonth => 'Попередній місяць';

  @override
  String get nextMonth => 'Наступний місяць';

  @override
  String get searchCalendar => 'Пошук у календарі';

  @override
  String get searchEventTitles => 'Пошук за назвою події';

  @override
  String get createCalendarEntry => 'Створити запис у календарі';

  @override
  String get couldNotSaveCalendar =>
      'Не вдалося зберегти запис. Спробуйте ще раз.';

  @override
  String get couldNotUpdateCalendar => 'Не вдалося оновити запис.';

  @override
  String get couldNotOpenCalendar =>
      'Не вдалося відкрити календар. Спробуйте ще раз.';

  @override
  String get noEventsToday => 'На цей день немає подій';

  @override
  String get searchResults => 'Результати пошуку';

  @override
  String get hourAccessibility => 'Години, 24-годинний формат';

  @override
  String get minuteAccessibility => 'Хвилини, крок 5 хвилин';

  @override
  String get checkingAvailability => 'Перевіряємо доступність…';

  @override
  String get addUnavailablePeriod => 'Додати період недоступності';

  @override
  String get couldNotLoadPeriods => 'Не вдалося завантажити періоди.';

  @override
  String get noUnavailablePeriods => 'Немає періодів недоступності';

  @override
  String get editPeriod => 'Редагувати період';

  @override
  String get deletePeriod => 'Видалити період';

  @override
  String get deleteUnavailablePeriod => 'Видалити період недоступності?';

  @override
  String get findJobs => 'Знайти вакансії';

  @override
  String get sendRequest => 'Надіслати запит';

  @override
  String get closeVoiceSearch => 'Закрити голосовий пошук';

  @override
  String get voiceCorrect => 'Усе правильно?';

  @override
  String get voiceFindJobs => 'Так, знайти вакансії';

  @override
  String get change => 'Змінити';

  @override
  String get voiceSessionEnded =>
      'Голосовий сеанс завершено. Закрийте й відкрийте пошук знову.';

  @override
  String get voiceRecording => 'Триває запис. Відпустіть для пошуку';

  @override
  String get holdMicrophone => 'Утримуйте мікрофон і говоріть';

  @override
  String get cancelRecording => 'Скасувати запис';

  @override
  String get voiceLimitReached =>
      'Ліміт голосового пошуку вичерпано. Скористайтеся звичайним пошуком.';

  @override
  String get voicePrivacy =>
      'Мовлення використовується лише для розуміння запиту й не зберігається.';

  @override
  String get normalSearch => 'Перейти до звичайного пошуку';

  @override
  String get dictationHelp =>
      'Утримуйте мікрофон, а потім відпустіть, щоб вставити текст. Його можна відредагувати.';

  @override
  String get dictationRecording =>
      'Триває запис. Відпустіть, щоб вставити текст';

  @override
  String get holdDictation => 'Утримуйте мікрофон для диктування';

  @override
  String get createTeam => 'Створити бригаду';

  @override
  String get teamCreated => 'Бригаду створено';

  @override
  String get teamName => 'Назва бригади';

  @override
  String get teamDescription => 'Опис бригади';

  @override
  String get teamContacts => 'Контакти бригади';

  @override
  String get workerTeams => 'Бригади працівника';

  @override
  String get noWorkerTeams => 'Поки немає бригад';

  @override
  String get noTeamDescription => 'Поки немає опису бригади';

  @override
  String get noTeamPortfolio => 'Поки немає портфоліо бригади';

  @override
  String get noMembers => 'Поки немає учасників';

  @override
  String get noContacts => 'Поки немає контактів';

  @override
  String get noContactDetails => 'Немає контактних даних';

  @override
  String get teamLeaderContact => 'Контакти бригадира';

  @override
  String get teamMemberAdded => 'Учасника додано';

  @override
  String get couldNotAddTeamMember => 'Не вдалося додати учасника';

  @override
  String get removeFromTeam => 'Видалити з бригади';

  @override
  String get removeWorkerConfirm => 'Видалити цього працівника з бригади?';

  @override
  String get workerRemoved => 'Працівника видалено з бригади';

  @override
  String get couldNotRemoveWorker => 'Не вдалося видалити працівника з бригади';

  @override
  String get leaveTeam => 'Вийти з бригади';

  @override
  String get leaveTeamConfirm => 'Вийти з цієї бригади?';

  @override
  String get leave => 'Вийти';

  @override
  String get deleteTeam => 'Видалити бригаду';

  @override
  String get deleteTeamConfirm =>
      'Видалити бригаду назавжди? Цю дію не можна скасувати. Наявні заявки й чати залишаться.';

  @override
  String get memberActions => 'Дії учасника';

  @override
  String get addMember => 'Додати учасника';

  @override
  String get addTeamMember => 'Додати учасника бригади';

  @override
  String get backToTeam => 'Назад до бригади';

  @override
  String get nicknameOrPhone => 'Псевдонім або телефон';

  @override
  String get workerNicknameOrPhone => 'Псевдонім або номер працівника';

  @override
  String get positionTeamAvatar => 'Розташуйте аватар бригади';

  @override
  String get editDescription => 'Редагувати опис';

  @override
  String get couldNotCreateTeam => 'Не вдалося створити бригаду';

  @override
  String get reviewWorker => 'Оцінити працівника';

  @override
  String get rateWorker => 'Оцініть працівника';

  @override
  String get leaveReview => 'Залишити відгук';

  @override
  String get submitReview => 'Надіслати відгук';

  @override
  String get writtenReview => 'Текст відгуку';

  @override
  String get requestReview => 'Попросити відгук';

  @override
  String get viewReviews => 'Переглянути відгуки';

  @override
  String get closeReviews => 'Закрити відгуки';

  @override
  String get couldNotLoadReviews => 'Не вдалося завантажити відгуки';

  @override
  String get couldNotLoadReviewRequests =>
      'Не вдалося завантажити запити на відгуки. Повторити';

  @override
  String get noEligibleReview =>
      'Немає відповідних прийнятих або завершених робіт.';

  @override
  String get chooseReviewCompany =>
      'Виберіть компанію, з якою у вас була підтверджена робота.';

  @override
  String get employerReview => 'Відгук роботодавця';

  @override
  String get reviewHint => 'Якість роботи, надійність і спілкування';

  @override
  String get reviewPrivacy =>
      'Відгук прихований, доки ви не опублікуєте його у профілі.';

  @override
  String get decline => 'Відхилити';

  @override
  String get publishReview => 'Опублікувати в моєму профілі';

  @override
  String get billingRequired => 'Потрібно налаштувати оплату';

  @override
  String get openBilling => 'Відкрити оплату';

  @override
  String get billingEmail => 'Пошта для рахунків';

  @override
  String get companyBillingEmail => 'Пошта компанії для рахунків *';

  @override
  String get billingEmailHelp =>
      'На цю адресу надходитимуть сповіщення про оплату й Direct Debit.';

  @override
  String get billingEmailStatus => 'Статус пошти для рахунків';

  @override
  String get billingStatus => 'Статус оплати';

  @override
  String get paymentStatus => 'Статус платежу';

  @override
  String get subscriptionStatus => 'Статус підписки';

  @override
  String get nextBillingDate => 'Наступна дата оплати';

  @override
  String get trialActive => 'Пробний період активний';

  @override
  String get trialStatus => 'Статус пробного періоду';

  @override
  String get trialEndDate => 'Завершення пробного періоду';

  @override
  String get trialDaysLeft => 'Днів пробного періоду залишилося';

  @override
  String get currentPlan => 'Поточний тариф';

  @override
  String get pendingPlan => 'Очікуваний тариф';

  @override
  String get vacancySlotLimit => 'Ліміт вакансій';

  @override
  String get usedSlots => 'Використано місць';

  @override
  String get availableSlots => 'Доступно місць';

  @override
  String get setupDirectDebit => 'Підключити Direct Debit';

  @override
  String get replaceDirectDebit => 'Замінити Direct Debit';

  @override
  String get cancelDirectDebit => 'Скасувати Direct Debit';

  @override
  String get cancelDirectDebitQuestion => 'Скасувати Direct Debit?';

  @override
  String get cancelSubscription => 'Скасувати підписку?';

  @override
  String get billingRecovery =>
      'До відновлення Direct Debit публікацію нових вакансій призупинено. Активні вакансії залишаться видимими протягом 3 днів.';

  @override
  String get notification => 'Сповіщення';

  @override
  String get collapse => 'Згорнути';

  @override
  String get allNotifications => 'Усі сповіщення';

  @override
  String get notificationControls =>
      'Виберіть сповіщення, звуки й лічильники для цього акаунта.';

  @override
  String get pushMaster => 'Вмикає або вимикає всі push-сповіщення.';

  @override
  String get jobAlerts => 'Сповіщення про вакансії';

  @override
  String get jobAlertsInfo => 'Нові відповідні вакансії й оновлення.';

  @override
  String get applicationUpdates => 'Оновлення заявок';

  @override
  String get applicationUpdatesInfo => 'Зміни статусу та рішення щодо заявок.';

  @override
  String get offersAlertsInfo => 'Нові, прийняті й відхилені пропозиції.';

  @override
  String get messagesChats => 'Повідомлення й чати';

  @override
  String get messagesChatsInfo => 'Сповіщення про непрочитані повідомлення.';

  @override
  String get adminMessages => 'Повідомлення адміністратора';

  @override
  String get adminMessagesInfo =>
      'Повідомлення адміністратора й офіційні сповіщення.';

  @override
  String get billingNotifications => 'Сповіщення про оплату';

  @override
  String get billingNotificationsInfo =>
      'Рахунки, нагадування про оплату й зміни тарифу.';

  @override
  String get supportReplies => 'Відповіді підтримки';

  @override
  String get supportRepliesInfo => 'Відповіді й оновлення щодо звернень.';

  @override
  String get policyUpdates => 'Оновлення правил і документів';

  @override
  String get policyUpdatesInfo => 'Оновлення обов’язкових документів і правил.';

  @override
  String get sound => 'Звук';

  @override
  String get soundInfo => 'Звук для підтримуваних push-сповіщень.';

  @override
  String get badgeCounts => 'Лічильник на значку';

  @override
  String get badgeCountsInfo =>
      'Показувати кількість непрочитаних на значку застосунку, якщо підтримується.';

  @override
  String get deleteSubscription => 'Видалити підписку';

  @override
  String get deleteSubscriptionQuestion => 'Видалити підписку?';

  @override
  String get subscriptionStops =>
      'Сповіщення про відповідні вакансії за цією підпискою припиняться.';

  @override
  String get incoming => 'Вхідні';

  @override
  String get adminMail => 'Пошта адміністратора';

  @override
  String get mailActions => 'Дії з повідомленням';

  @override
  String get replyToAdmin => 'Відповісти адміністратору';

  @override
  String get writeReply => 'Напишіть відповідь';

  @override
  String get hold => 'Призупинити';

  @override
  String get holdWorker => 'Призупинити профіль працівника';

  @override
  String get holdEmployer => 'Призупинити профіль роботодавця';

  @override
  String get holdProfileReason =>
      'Вкажіть причину тимчасового блокування профілю';

  @override
  String get holdVacancyReason =>
      'Вкажіть причину тимчасового блокування вакансії';

  @override
  String get profileSuspended => 'Профіль тимчасово заблоковано';

  @override
  String get vacancySuspended => 'Вакансію тимчасово заблоковано';

  @override
  String get holdVacancy => 'Призупинити вакансію';

  @override
  String get restoreVacancy => 'Відновити вакансію';

  @override
  String get active => 'Активна';

  @override
  String get inactive => 'Неактивна';

  @override
  String get closed => 'Закрита';

  @override
  String get negotiation => 'Переговори';

  @override
  String get inReview => 'На розгляді';

  @override
  String get all => 'Усі';

  @override
  String get notLoggedIn => 'Вхід не виконано';

  @override
  String get noTeamPhotos => 'Поки немає фотографій бригади';

  @override
  String get noTeamContact => 'Немає контактів бригади';

  @override
  String get teamDeleted => 'Бригаду видалено';

  @override
  String get teamUnavailable => 'Бригада більше недоступна.';

  @override
  String get noPortfolio => 'Поки немає портфоліо';

  @override
  String get companyNotFound => 'Компанію не знайдено';

  @override
  String get couldNotCrop => 'Не вдалося обрізати фото профілю';

  @override
  String get couldNotLoadPortfolio => 'Не вдалося завантажити портфоліо';

  @override
  String get couldNotLoadSavedJobs =>
      'Не вдалося завантажити збережені вакансії';

  @override
  String get couldNotLoadInbox => 'Не вдалося завантажити вхідні повідомлення';

  @override
  String get couldNotLoadThread => 'Не вдалося завантажити листування';

  @override
  String get billingRefreshed => 'Статус оплати оновлено';

  @override
  String get couldNotRefreshBilling => 'Не вдалося оновити статус оплати';

  @override
  String get billingPlanUpdated => 'Тариф оновлено';

  @override
  String get couldNotChangePlan => 'Не вдалося змінити тариф';

  @override
  String get couldNotSetupDebit =>
      'Не вдалося почати налаштування Direct Debit';

  @override
  String get couldNotDiscardRegistration =>
      'Не вдалося скасувати реєстрацію. Спробуйте ще раз.';

  @override
  String get couldNotSaveConsent =>
      'Не вдалося зберегти згоду. Спробуйте ще раз.';

  @override
  String get couldNotCall => 'Не вдалося розпочати дзвінок';

  @override
  String get enterEmailPassword => 'Введіть пошту й пароль';

  @override
  String get validEmail => 'Введіть дійсну адресу пошти';

  @override
  String get enterPhone => 'Введіть номер телефону';

  @override
  String get alreadyApplied => 'Ви вже подали заявку';

  @override
  String get couldNotManageTeam => 'Увійдіть знову, щоб керувати бригадою';

  @override
  String get authUsePassword =>
      'Вхід через пошту й пароль у Firebase залишається доступним як запасний варіант.';

  @override
  String get authUseSession =>
      'Якщо сеанс Firebase ще дійсний, під час запуску доступний швидкий вхід. Пароль залишається запасним варіантом.';

  @override
  String get authBiometricHint =>
      'Перевіряє доступність Face ID / Touch ID. Вхід за паролем залишається доступним.';

  @override
  String get notificationsSettings => 'Налаштування сповіщень';

  @override
  String get authSettings => 'Налаштування входу';

  @override
  String get searchExample => 'Шукаю Dryliner у Manchester з 14 жовтня';

  @override
  String get askStroyka => 'Запитати STROYKA';

  @override
  String numberApplications(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count заявки',
      many: '$count заявок',
      few: '$count заявки',
      one: '$count заявка',
    );
    return '$_temp0';
  }

  @override
  String get applicationsLoading => 'Заявки: …';

  @override
  String get applyParsed => 'Застосувати витягнутий текст';

  @override
  String get emailRecoveryHelp =>
      'Для відновлення через пошту використовується безпечне скидання пароля Firebase. Відновлення через SMS поки недоступне.';

  @override
  String get englishParser =>
      'Імпорт розпізнає лише англійський текст. Його можна відредагувати перед публікацією.';

  @override
  String get manualFields => 'Деякі поля ще потрібно заповнити вручну';

  @override
  String get previewImportedJob => 'Попередній перегляд імпортованої вакансії';

  @override
  String get confirmImportedRole =>
      'Професія не вибирається автоматично. Підтвердьте її у формі вакансії.';

  @override
  String get nicknameHelp => 'За цим псевдонімом вас можуть додати до бригади';

  @override
  String get teamSkillsHint =>
      'Навички, професії, доступність і типові проєкти бригади';

  @override
  String get skillsHint => 'Професії, навички, доступність, типові проєкти';

  @override
  String get requirementsHint =>
      'Досвід, навички, право до роботи, рекомендації';

  @override
  String get jobDocumentsHint =>
      'CSCS, ЗІЗ, сертифікати, інструменти, документи';

  @override
  String get mainSkillsHint => 'Основні навички, типи проєктів, обов’язки';

  @override
  String get permitHint =>
      'CSCS, право на роботу, водійське посвідчення, дозволи';

  @override
  String get educationHint => 'Курси, коледж, навчання';

  @override
  String get qualificationHint =>
      'NVQ, професійна кваліфікація, спеціальні навички';

  @override
  String get certificationHint =>
      'CSCS, IPAF, PASMA, перша допомога, безпека під час роботи з азбестом';

  @override
  String get previousWorkHint => 'Попередні проєкти, роботодавці, обов’язки';

  @override
  String get referenceHint => 'Компанія, керівник об’єкта, майстер';

  @override
  String get makeOfferVariant => 'Запропонувати роботу';

  @override
  String get withdrawApplicationVariant => 'Відкликати заявку';

  @override
  String get acceptOfferVariant => 'Прийняти пропозицію';

  @override
  String get rejectOfferVariant => 'Відхилити пропозицію';

  @override
  String get offerAcceptedVariant => 'Пропозицію прийнято';

  @override
  String get forgotPasswordVariant => 'Забули пароль?';

  @override
  String get addToCalendarVariant => 'Додати до календаря';

  @override
  String get couldNotRemoveWorkerVariant =>
      'Не вдалося видалити працівника з бригади';

  @override
  String get jobDescriptionVariant => 'Опис вакансії';

  @override
  String get additionalInformationVariant => 'Додаткова інформація';

  @override
  String get chooseBackgroundVariant => 'Вибрати тло';

  @override
  String get chooseAvatarVariant => 'Вибрати аватар';

  @override
  String get deleteAccountVariant => 'Видалити акаунт';

  @override
  String get teamNotFound => 'Бригаду не знайдено';

  @override
  String get noApplicants => 'Поки немає кандидатів';

  @override
  String get offerCalendarAdded => 'Пропозицію додано до календаря';

  @override
  String get calendarReadableDate =>
      'Вкажіть дату початку у форматі, сумісному з календарем';

  @override
  String get workersInactive => 'Деякі вибрані працівники більше неактивні.';

  @override
  String get selectWorkers => 'Спочатку виберіть працівників.';

  @override
  String get noTeamsFound => 'Бригад не знайдено';

  @override
  String get teamMembers => 'Учасники бригади';

  @override
  String get deselectAll => 'Зняти вибір';

  @override
  String get selectAll => 'Вибрати всіх';

  @override
  String get emptyMessage => 'Повідомлення не може бути порожнім';

  @override
  String get nothingToCopy => 'Нічого копіювати';

  @override
  String get copied => 'Скопійовано';

  @override
  String get nothingToForward => 'Нічого пересилати';

  @override
  String get messageForwarded => 'Повідомлення переслано';

  @override
  String get couldNotForward => 'Не вдалося переслати повідомлення';

  @override
  String get recipientDeleted =>
      'Повідомлення не надіслано: користувач видалив профіль.';

  @override
  String get couldNotUploadAttachment =>
      'Не вдалося завантажити вкладення. Спробуйте ще раз.';

  @override
  String get couldNotSendMessage => 'Не вдалося надіслати повідомлення';

  @override
  String get couldNotReadFile => 'Не вдалося прочитати файл';

  @override
  String get couldNotSelectPhoto => 'Не вдалося вибрати фото';

  @override
  String get couldNotSelectVideo => 'Не вдалося вибрати відео';

  @override
  String get couldNotSelectFile => 'Не вдалося вибрати файл';

  @override
  String get microphoneRequired => 'Потрібен доступ до мікрофона';

  @override
  String get couldNotStartRecording => 'Не вдалося почати запис';

  @override
  String get couldNotReadRecording => 'Не вдалося прочитати аудіозапис';

  @override
  String get couldNotSendVoice => 'Не вдалося надіслати голосове повідомлення';

  @override
  String get forwarded => 'Переслано';

  @override
  String get noPhone => 'Номер телефону не вказано';

  @override
  String get online => 'У мережі';

  @override
  String get noMessages => 'Поки немає повідомлень.';

  @override
  String get emailVerified => 'Пошту підтверджено';

  @override
  String get verificationEmailSent => 'Лист для підтвердження надіслано';

  @override
  String get emailPending => 'Пошту ще не підтверджено.';

  @override
  String get phoneVerified => 'Телефон підтверджено';

  @override
  String get couldNotRemoveCompanyPhoto => 'Не вдалося видалити фото компанії';

  @override
  String get selectAtLeastOneTrade => 'Виберіть хоча б одну професію.';

  @override
  String get enterName => 'Введіть ім’я';

  @override
  String get enterCompanyName => 'Введіть назву компанії';

  @override
  String get enterFullName => 'Введіть ім’я та прізвище.';

  @override
  String get acceptLegalFirst => 'Спочатку прийміть обов’язкові документи.';

  @override
  String get companyProfileIntro =>
      'Заповніть профіль, щоб працівники краще дізналися про вашу компанію. Це допоможе знайти відповідних фахівців.';

  @override
  String get workerProfileIntro =>
      'Заповніть профіль, щоб роботодавці могли оцінити ваш досвід і запропонувати відповідну роботу.';

  @override
  String get changeBackground => 'Змінити тло';

  @override
  String get discardWarn =>
      'Дані незавершеної реєстрації буде видалено. Спосіб входу залишиться доступним.';

  @override
  String get discardWarnReuse =>
      'Дані незавершеної реєстрації буде видалено. Ви зможете зареєструватися знову тим самим способом.';

  @override
  String get discardConnection =>
      'Не вдалося скасувати реєстрацію. Перевірте з’єднання й спробуйте ще раз.';

  @override
  String get selectTradeList => 'Виберіть професію зі списку.';

  @override
  String get saveRegDetailsError =>
      'Не вдалося зберегти дані реєстрації. Спробуйте ще раз.';

  @override
  String get companyGallery => 'Галерея компанії';

  @override
  String get uploading => 'Завантаження…';

  @override
  String get emailNotVerified => 'Пошту не підтверджено';

  @override
  String get sendLink => 'Надіслати посилання';

  @override
  String get phoneNotVerified => 'Телефон не підтверджено';

  @override
  String get verifyBeforeContinue =>
      'Підтвердьте пошту, перш ніж продовжити. Перевірте вхідні та спам.';

  @override
  String get verifyPhoneBeforeContinue =>
      'Підтвердьте номер телефону, перш ніж продовжити.';

  @override
  String get continueVerification => 'Перейти до підтвердження';

  @override
  String get completeRegistration => 'Завершити реєстрацію';

  @override
  String get resendCode => 'Надіслати код знову';

  @override
  String get noApplications => 'Поки немає заявок';

  @override
  String get teamApplication => 'Заявка бригади';

  @override
  String get vacancyActivated => 'Вакансію активовано';

  @override
  String get vacancyMadeInactive => 'Вакансію деактивовано';

  @override
  String get vacancyDeleted => 'Вакансію видалено';

  @override
  String get userNotLoggedIn => 'Вхід не виконано';

  @override
  String get couldNotUploadCompanyPhotos =>
      'Не вдалося завантажити фото компанії';

  @override
  String get profileUnavailable => 'Цей профіль тимчасово недоступний.';

  @override
  String get restoreProfile => 'Відновити профіль';

  @override
  String get holdProfile => 'Призупинити профіль';

  @override
  String get couldNotLoadVacancies => 'Не вдалося завантажити вакансії';

  @override
  String get noVacancies => 'Немає вакансій для показу.';

  @override
  String get addCompanyPhotos => 'Додати фото компанії';

  @override
  String get debitSetupOpened =>
      'Налаштування Direct Debit відкрито. Поверніться сюди, щоб оновити статус.';

  @override
  String get debitSetupReturn =>
      'Налаштування Direct Debit відкрито. Поверніться сюди для оновлення.';

  @override
  String get debitCancelRequested => 'Подано запит на скасування Direct Debit';

  @override
  String get couldNotCancelDebit => 'Не вдалося скасувати Direct Debit';

  @override
  String get updatingPlan => 'Оновлення тарифу…';

  @override
  String get changePlan => 'Змінити тариф';

  @override
  String get openingDebit => 'Відкриття Direct Debit…';

  @override
  String get noHiredWorkers => 'Немає найнятих працівників';

  @override
  String get acceptLegalContinue =>
      'Прийміть обов’язкові документи, щоб продовжити';

  @override
  String get finish => 'Завершити';

  @override
  String get vacancyTemporarilyHeld => 'Цю вакансію тимчасово заблоковано.';

  @override
  String get employerTemporarilyHeld =>
      'Цього роботодавця тимчасово заблоковано.';

  @override
  String get noPositionsLeft => 'Вільних місць немає';

  @override
  String get notEnoughSpots => 'Недостатньо вільних місць';

  @override
  String get jobDeleted => 'Вакансію видалено';

  @override
  String get noDescription => 'Немає опису';

  @override
  String get jobCompleted => 'Роботу завершено';

  @override
  String get noPhotos => 'Поки немає фото';

  @override
  String get companyDetailsUnavailable => 'Дані компанії недоступні';

  @override
  String get companyJobsLoadError => 'Не вдалося завантажити вакансії компанії';

  @override
  String get noActiveCompanyJobs => 'У компанії немає активних вакансій';

  @override
  String get pleaseLogIn => 'Спочатку увійдіть до акаунта';

  @override
  String get jobAlertPostcode => 'Введіть індекс для підписки на вакансії';

  @override
  String get postcodeNotFound => 'Поштовий індекс не знайдено';

  @override
  String get jobAlertSaved => 'Сповіщення про вакансії збережено';

  @override
  String get noSavedJobs => 'Поки немає збережених вакансій.';

  @override
  String get noSavedJobsYou => 'У вас поки немає збережених вакансій.';

  @override
  String get noJobs => 'Вакансій не знайдено.';

  @override
  String get restoreRegError =>
      'Не вдалося відновити реєстрацію. Спробуйте ще раз.';

  @override
  String get createAccountError =>
      'Не вдалося створити акаунт. Спробуйте ще раз.';

  @override
  String get signInError => 'Не вдалося увійти. Спробуйте ще раз.';

  @override
  String get appliedSuccessfully => 'Заявку подано';

  @override
  String get noActiveVacancies => 'Немає активних вакансій.';

  @override
  String get loadError => 'Помилка завантаження';

  @override
  String get hired => 'Найнято';

  @override
  String get chatSearchError => 'Не вдалося виконати пошук у чатах.';

  @override
  String get noUsers => 'Користувачів не знайдено.';

  @override
  String get startChat => 'Почати чат';

  @override
  String get openChat => 'Відкрити чат';

  @override
  String get jobUnavailable => 'Ця вакансія більше недоступна';

  @override
  String get itemUnavailable => 'Цей елемент більше недоступний.';

  @override
  String get applicationUnavailable => 'Ця заявка більше недоступна';

  @override
  String get missingOfferJob => 'Для пропозиції не знайдено даних вакансії';

  @override
  String get noNotifications => 'Немає сповіщень';

  @override
  String get smsRecoveryUnavailable =>
      'Скидання пароля через SMS поки недоступне. Скористайтеся поштою.';

  @override
  String get validEmailAddress => 'Введіть дійсну адресу пошти';

  @override
  String get passwordResetSent =>
      'Надіслано лист для скидання пароля. Відкрийте посилання Firebase, щоб задати новий пароль.';

  @override
  String get sendResetEmail => 'Надіслати лист для скидання';

  @override
  String get couldNotUploadPortfolio => 'Не вдалося завантажити фото портфоліо';

  @override
  String get couldNotSelectJobPhotos => 'Не вдалося вибрати фото вакансії';

  @override
  String get vacancyTextImported => 'Текст вакансії імпортовано';

  @override
  String get vacancyImportFailed =>
      'Не вдалося імпортувати файл вакансії. Вакансію можна створити вручну.';

  @override
  String get retryAccess => 'Перевірити доступ знову';

  @override
  String get parsingVacancy => 'Читання файлу вакансії…';

  @override
  String get importVacancy => 'Імпорт файлу вакансії';

  @override
  String get openingPhotos => 'Відкриття фотографій…';

  @override
  String get addPhotos => 'Додати фото';

  @override
  String get updateJob => 'Оновити вакансію';

  @override
  String get createJob => 'Створити вакансію';

  @override
  String get teamBackgroundError => 'Не вдалося оновити тло бригади.';

  @override
  String get teamPhotosError => 'Не вдалося завантажити фото бригади';

  @override
  String get workerNotFound => 'Працівника не знайдено';

  @override
  String get onlyWorkers => 'Можна додавати лише працівників';

  @override
  String get alreadyInTeam => 'Працівник уже в цій бригаді';

  @override
  String get leaderCannotRemoveSelf => 'Бригадир не може видалити себе тут.';

  @override
  String get onlyLeaderManages =>
      'Лише бригадир може керувати складом бригади.';

  @override
  String get workerNotInTeam => 'Цього працівника більше немає в бригаді.';

  @override
  String get leaderShouldDelete => 'Бригадир може видалити бригаду';

  @override
  String get youLeftTeam => 'Ви вийшли з бригади';

  @override
  String get couldNotDeleteTeam => 'Не вдалося видалити бригаду';

  @override
  String get teamPortfolio => 'Портфоліо бригади';

  @override
  String get teamLeader => 'Бригадир';

  @override
  String get couldNotAddAssignment =>
      'Не вдалося додати призначення до календаря.';

  @override
  String get currentAssignment => 'Поточне призначення';

  @override
  String get nextAssignment => 'Наступне призначення';

  @override
  String get opportunityUnavailable => 'Це запрошення більше недоступне.';

  @override
  String get vacancyDetailsUnavailable => 'Дані вакансії недоступні.';

  @override
  String get opportunityOpenError => 'Не вдалося відкрити запрошення.';

  @override
  String get opportunityUpdateError => 'Не вдалося оновити запрошення.';

  @override
  String get accountChangedOpportunities =>
      'Акаунт змінився. Відкрийте запрошення знову.';

  @override
  String get opportunityLoadError => 'Не вдалося завантажити запрошення.';

  @override
  String get noInvites => 'Поки немає запрошень на вакансії.';

  @override
  String get employerReviews => 'Відгуки роботодавців';

  @override
  String get teamAlreadyExists => 'Бригада вже існує';

  @override
  String get switchAccount => 'Змінити акаунт';

  @override
  String get askPrivacy =>
      'Ask STROYKA допомагає шукати вакансії. Листування не зберігається.';

  @override
  String get askIntro => 'Вкажіть професію, місце роботи й коли можете почати.';

  @override
  String get voiceIntroLong =>
      'Назвіть професію, місце роботи й коли можете почати.';

  @override
  String get recordingRelease => 'Триває запис · відпустіть для завершення';

  @override
  String get holdToTalk => 'Утримуйте й говоріть · до 30 с';

  @override
  String get noCompanyDescription => 'Поки немає опису компанії';

  @override
  String get transcribing => 'Розпізнавання мовлення…';

  @override
  String get upTo60Seconds => 'До 60 секунд';

  @override
  String get couldNotLoadDocument => 'Не вдалося завантажити документ';

  @override
  String get legalConfirmRead =>
      'Підтвердьте, що прочитали й прийняли обов’язкові документи.';

  @override
  String get employerRegistration => 'Реєстрація роботодавця';

  @override
  String get workerRegistration => 'Реєстрація працівника';

  @override
  String get language => 'Мова';

  @override
  String get newReminder => 'Нове нагадування';

  @override
  String get newEvent => 'Нова подія';

  @override
  String get registerWith => 'Реєстрація через';

  @override
  String get signInWith => 'Вхід через';

  @override
  String get companyMenu => 'Меню компанії';

  @override
  String get workerMenu => 'Меню працівника';

  @override
  String get cancelRequested => 'Подано запит на скасування підписки';

  @override
  String get couldNotCancelSubscription => 'Не вдалося скасувати підписку';

  @override
  String get updating => 'Оновлення…';

  @override
  String get current => 'Поточний';

  @override
  String get couldNotSaveAuth => 'Не вдалося зберегти спосіб входу';

  @override
  String get notificationSaved => 'Налаштування сповіщень збережено';

  @override
  String get notificationSaveError =>
      'Не вдалося зберегти налаштування сповіщень';

  @override
  String get subscriptionDeleted => 'Підписку видалено';

  @override
  String get subscriptionsLoadError => 'Не вдалося завантажити підписки';

  @override
  String get noSubscriptions => 'Поки немає підписок на вакансії';

  @override
  String get noIncomingAdmin => 'Поки немає вхідних від адміністратора';

  @override
  String get noSentAdmin => 'Поки немає надісланих повідомлень';

  @override
  String get noDeletedAdmin => 'Немає видалених повідомлень';

  @override
  String get adminInfoOnly =>
      'Інформаційне повідомлення. Відповідь недоступна.';

  @override
  String get replySent => 'Відповідь надіслано';

  @override
  String get messageThreadMissing => 'Листування не знайдено';

  @override
  String get opened => 'Відкрито';

  @override
  String get markUnread => 'Позначити непрочитаним';

  @override
  String get writeOrAttach => 'Напишіть повідомлення або додайте файл';

  @override
  String get attachmentsUploadError => 'Не вдалося завантажити вкладення';

  @override
  String get sending => 'Надсилання…';

  @override
  String get markRead => 'Позначити прочитаним';

  @override
  String get removeImportant => 'Зняти позначку «Важливе»';

  @override
  String get markImportant => 'Позначити як важливе';

  @override
  String get checkTradeSpelling =>
      'Перевірте написання або спробуйте іншу професію';

  @override
  String get enterCityForDistance => 'Вкажіть місто, щоб задати відстань.';

  @override
  String get cityRadius => 'Радіус від кожного вибраного міста';

  @override
  String get anyStartDate => 'Будь-яка дата початку';

  @override
  String get selectAddress => 'Вибрати адресу';

  @override
  String get confirmAvailability => 'Підтвердити доступність';

  @override
  String get availability => 'Доступність';

  @override
  String get confirmAvailabilityDate => 'Дата вашої доступності ще актуальна?';

  @override
  String get stillAvailable => 'Ви все ще готові до роботи?';

  @override
  String get chooseAvailableDate => 'Вибрати дату доступності';

  @override
  String get later => 'Пізніше';

  @override
  String get workerReviews => 'Відгуки про працівника';

  @override
  String get highestRating => 'Спочатку високі оцінки';

  @override
  String get lowestRating => 'Спочатку низькі оцінки';

  @override
  String get noReviews => 'Поки немає відгуків';

  @override
  String get editUnavailablePeriod => 'Редагувати період недоступності';

  @override
  String get holiday => 'Відпустка';

  @override
  String get personal => 'Особисті справи';

  @override
  String get externalWork => 'Інша робота';

  @override
  String get other => 'Інше';

  @override
  String get unavailableSaveError =>
      'Не вдалося зберегти період недоступності.';

  @override
  String get unavailablePeriods => 'Періоди недоступності';

  @override
  String get couldNotDeletePeriod => 'Не вдалося видалити період.';

  @override
  String get viewVacancyVariant => 'Відкрити вакансію';

  @override
  String get offerRejectedVariant => 'Пропозицію відхилено';

  @override
  String get signInVariant => 'Увійти';

  @override
  String get inReviewVariant => 'На розгляді';

  @override
  String get couldNotOpenChatVariant => 'Не вдалося відкрити чат';

  @override
  String get editJobVariant => 'Редагувати вакансію';

  @override
  String get noSavedJobsVariant => 'Поки немає збережених вакансій.';

  @override
  String get offerReceived => 'Отримано пропозицію';

  @override
  String get availabilityDateNeeded => 'Доступний з дати (потрібно вибрати)';

  @override
  String get availabilityUnconfirmed => 'Доступність не підтверджено';

  @override
  String get unavailable => 'Недоступний';

  @override
  String busyUntil(String value) {
    return 'Зайнятий до $value';
  }

  @override
  String unavailableUntil(String value) {
    return 'Недоступний до $value';
  }

  @override
  String get allDay => 'Увесь день';

  @override
  String get calendarTitleDatesError => 'Введіть назву та перевірте дати.';

  @override
  String minutesBefore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'За $count хвилини',
      many: 'За $count хвилин',
      few: 'За $count хвилини',
      one: 'За $count хвилину',
    );
    return '$_temp0';
  }

  @override
  String get noAlert => 'Без сповіщення';

  @override
  String get atTime => 'У момент події';

  @override
  String get oneHourBefore => 'За 1 годину';

  @override
  String get twoHoursBefore => 'За 2 години';

  @override
  String get oneDayBefore => 'За 1 день';

  @override
  String get twoDaysBefore => 'За 2 дні';

  @override
  String get oneWeekBefore => 'За 1 тиждень';

  @override
  String heard(String value) {
    return 'Розпізнано: $value';
  }

  @override
  String dictateField(String value) {
    return 'Продиктуйте: $value';
  }

  @override
  String get voiceIntroShort =>
      'Назвіть професію, місце роботи й коли можете почати.';

  @override
  String appliedOn(String value) {
    return 'Заявка від $value';
  }

  @override
  String latestUpdate(String value) {
    return 'Оновлено $value';
  }

  @override
  String stepOf(int step, int total) {
    return 'Крок $step із $total';
  }

  @override
  String useProvider(String value) {
    return 'Продовжте з акаунтом $value.';
  }

  @override
  String get biometricIntro =>
      'Використовуйте Face ID / Touch ID для входу в збережений сеанс STROYKA.';

  @override
  String get secureSessionIntro =>
      'Увійдіть через збережений сеанс Firebase. Якщо сеанс минув, знадобиться пароль.';

  @override
  String get newLabel => 'Нове';

  @override
  String get viewed => 'Переглянуто';

  @override
  String get vacancyFilled => 'Вакансію заповнено';

  @override
  String get vacancyClosed => 'Вакансію закрито';

  @override
  String currentPreference(String value) {
    return 'Ваше налаштування: $value';
  }

  @override
  String get voiceSignIn =>
      'Сеанс завершився. Увійдіть знову, щоб користуватися голосовим пошуком.';

  @override
  String get voiceNotAvailable =>
      'Голосовий пошук недоступний для цього акаунта.';

  @override
  String get recordingInvalid => 'Не вдалося обробити запис. Запишіть ще раз.';

  @override
  String get voiceTryRephrase =>
      'Не вдалося зрозуміти запит. Спробуйте сказати інакше.';

  @override
  String get voiceTryInterpret =>
      'Не вдалося зрозуміти запит. Спробуйте сказати інакше.';

  @override
  String get voiceLimitLater =>
      'Ліміт голосового пошуку вичерпано. Спробуйте пізніше.';

  @override
  String get transcriptionUnavailable =>
      'Розпізнавання мовлення тимчасово недоступне. Спробуйте пізніше.';

  @override
  String get interpretationUnavailable =>
      'Обробка пошукового запиту тимчасово недоступна. Спробуйте пізніше.';

  @override
  String get voiceConnection =>
      'Не вдалося підключитися до голосового пошуку. Повторіть спробу або скористайтеся звичайним пошуком.';

  @override
  String get microphoneBlocked =>
      'Доступ до мікрофона заблоковано. Дозвольте його в налаштуваннях.';

  @override
  String get allowVoiceMicrophone =>
      'Дозвольте доступ до мікрофона для голосового пошуку.';

  @override
  String get voiceRecordingStartError =>
      'Не вдалося почати запис. Повторіть спробу або скористайтеся звичайним пошуком.';

  @override
  String get recordingTooShort =>
      'Запис закороткий. Утримуйте мікрофон і спробуйте знову.';

  @override
  String get voiceNotUnderstood =>
      'Не вдалося розпізнати мовлення. Утримуйте кнопку й спробуйте знову.';

  @override
  String get dictationPermission =>
      'Дозвольте доступ до мікрофона для диктування.';

  @override
  String get recordStartTryAgain =>
      'Не вдалося почати запис. Спробуйте ще раз.';

  @override
  String get dictationError =>
      'Не вдалося розпізнати мовлення. Повторіть або введіть текст.';

  @override
  String get useFaceId => 'Увійти з Face ID / Touch ID';

  @override
  String get enterSitePostcode => 'Введіть поштовий індекс об’єкта.';

  @override
  String get enterStreet => 'Введіть перший рядок адреси.';

  @override
  String get enterCity => 'Введіть місто.';

  @override
  String get enterCountry => 'Введіть країну.';

  @override
  String get selectExpectedStart => 'Виберіть очікувану дату початку.';

  @override
  String get expectedNotPast =>
      'Очікувана дата початку не може бути в минулому.';

  @override
  String get tourEmployerJobs =>
      'Тут можна керувати своїми вакансіями й переглядати вакансії інших роботодавців.';

  @override
  String get tourMap =>
      'Тут можна переглянути активні вакансії на мапі Великої Британії.';

  @override
  String get tourEmployerApplications =>
      'Тут є заявки працівників і бригад, спілкування з кандидатами та пропозиції роботи.';

  @override
  String get tourEmployerChat =>
      'Тут можна спілкуватися з працівниками, бригадами й кандидатами.';

  @override
  String get tourEmployerProfile =>
      'Тут є профіль компанії, тариф, звернення до підтримки, повідомлення адміністратора й налаштування.';

  @override
  String get tourWorkerJobs =>
      'Тут можна переглядати активні вакансії роботодавців.';

  @override
  String get tourWorkerApplications =>
      'Тут можна відстежувати заявки, пропозиції та зміни статусу.';

  @override
  String get tourWorkerChat =>
      'Тут можна спілкуватися з роботодавцями, бригадами й адміністрацією.';

  @override
  String get tourWorkerProfile =>
      'Тут є профіль, бригади, фотографії, звернення до підтримки, повідомлення адміністратора й налаштування.';

  @override
  String get additionalPhonesLabel => 'Додаткові телефони';

  @override
  String get chooseRole => 'Виберіть працівника або роботодавця.';

  @override
  String get enterYourCompany => 'Введіть назву компанії.';

  @override
  String get enterProfession => 'Вкажіть професію чи спеціальність.';

  @override
  String get enterRequiredAddress =>
      'Вкажіть перший рядок адреси, місто й країну.';

  @override
  String get validUkPostcode =>
      'Введіть дійсний поштовий індекс Великої Британії.';

  @override
  String get validPhoneNumber => 'Введіть дійсний номер телефону.';

  @override
  String get passwordOrProvider =>
      'Введіть пароль із 6 або більше символів або виберіть спосіб входу.';

  @override
  String get fullUkPostcode =>
      'Введіть повний поштовий індекс Великої Британії, наприклад SW1A 1AA.';

  @override
  String get invalidPostcodeHelp =>
      'Неправильний поштовий індекс. Перевірте його або введіть адресу вручну.';

  @override
  String get noAddressFound => 'Адресу не знайдено. Введіть її вручну.';

  @override
  String get manualAddressSentence => 'Введіть адресу вручну.';

  @override
  String memberCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count учасника',
      many: '$count учасників',
      few: '$count учасники',
      one: '$count учасник',
    );
    return '$_temp0';
  }

  @override
  String photosSelected(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Вибрано $count нових фото',
      many: 'Вибрано $count нових фото',
      few: 'Вибрано $count нові фото',
      one: 'Вибрано $count нове фото',
    );
    return '$_temp0';
  }

  @override
  String sendVerificationTo(String value) {
    return 'Надіслати лист для підтвердження на $value?';
  }

  @override
  String verificationSentTo(String value) {
    return 'Лист для підтвердження надіслано на $value';
  }

  @override
  String sendSmsTo(String value) {
    return 'Надіслати код підтвердження на $value?';
  }

  @override
  String get legalDocumentLanguage => 'Мова документа';

  @override
  String hoursPerWeekValue(String value) {
    return '$value год на тиждень';
  }

  @override
  String get expectedStart => 'Очікуваний початок';

  @override
  String get applyFilters => 'Застосувати фільтри';

  @override
  String get availableLater => 'Доступний пізніше';

  @override
  String get currentStatus => 'Поточний статус';

  @override
  String get scheduledWork => 'Запланована робота';

  @override
  String get fromLabel => 'З';

  @override
  String get toLabel => 'До';

  @override
  String get currentAuthMethod => 'Поточний спосіб входу';

  @override
  String matchingJobs(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count відповідної вакансії',
      many: '$count відповідних вакансій',
      few: '$count відповідні вакансії',
      one: '$count відповідна вакансія',
    );
    return '$_temp0';
  }

  @override
  String similarJobs(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Знайдено $count схожої вакансії',
      many: 'Знайдено $count схожих вакансій',
      few: 'Знайдено $count схожі вакансії',
      one: 'Знайдено $count схожу вакансію',
    );
    return 'Точних збігів немає. $_temp0.';
  }

  @override
  String get newApplicationNotice => 'Отримано нову заявку';

  @override
  String get acceptedNotice => 'Вашу заявку прийнято';

  @override
  String get rejectedNotice => 'Заявку відхилено';

  @override
  String get matchingJobNotice => 'Нова відповідна вакансія';

  @override
  String get applicationStatusNotice => 'Статус заявки оновлено';

  @override
  String get newOfferNotice => 'Отримано нову пропозицію';

  @override
  String get offerExpiryNotice => 'Нагадування про строк дії пропозиції';

  @override
  String get workStartNotice => 'Нагадування про початок роботи';

  @override
  String get jobStatusNotice => 'Статус вакансії оновлено';

  @override
  String get billingNotice => 'Оновлення оплати';

  @override
  String get complaintNotice => 'Оновлення щодо скарги';

  @override
  String get adminNotice => 'Повідомлення адміністратора';

  @override
  String get packageNotice => 'Оновлення щодо погодження пакета';

  @override
  String get reviewRequestedNotice => 'Запитано відгук';

  @override
  String get reviewResponseNotice => 'Отримано відповідь на запит відгуку';

  @override
  String get reviewUpdatedNotice => 'Запит відгуку оновлено';

  @override
  String get newMessageNotice => 'Нове повідомлення';

  @override
  String get tapToRead => 'Натисніть, щоб прочитати';

  @override
  String get today => 'Сьогодні';

  @override
  String get yesterday => 'Учора';

  @override
  String get photo => 'Фото';

  @override
  String get video => 'Відео';

  @override
  String get link => 'Посилання';

  @override
  String get nearest => 'Найближчі';

  @override
  String get highestPay => 'З найвищою оплатою';

  @override
  String get newest => 'Нові';

  @override
  String get filled => 'Заповнена';

  @override
  String get inNegotiation => 'На переговорах';
}
