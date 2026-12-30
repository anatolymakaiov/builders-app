// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Russian (`ru`).
class AppLocalizationsRu extends AppLocalizations {
  AppLocalizationsRu([String locale = 'ru']) : super(locale);

  @override
  String get servicesNoActiveSubscription => 'Нет активной подписки';

  @override
  String get servicesDirectoryListing => 'Размещение в каталоге';

  @override
  String get servicesCustomerReviews => 'Отзывы клиентов';

  @override
  String get servicesBillingMonth => 'месяц';

  @override
  String get servicesStoreCheckoutUnavailable =>
      'Оформление подписки здесь недоступно. Действующими подписками можно управлять.';

  @override
  String get servicesConfirmSubscription => 'Подтвердите подписку';

  @override
  String get servicesStartFreeTrial => 'Начать пробный период';

  @override
  String get servicesSubscribe => 'Подписаться';

  @override
  String get servicesContinueGoCardless => 'Перейти в GoCardless';

  @override
  String get servicesDueToday => 'К оплате сегодня';

  @override
  String get servicesTrialDuration => 'Пробный период: один календарный месяц';

  @override
  String get servicesEstimatedFirstPayment =>
      'Ориентировочная дата первого платежа';

  @override
  String get servicesPaymentDatePending =>
      'Подтверждается после настройки Direct Debit';

  @override
  String get servicesDirectDebit => 'Способ оплаты: Direct Debit';

  @override
  String get servicesMonthlyRenewal => 'Автоматическое ежемесячное продление';

  @override
  String get servicesCheckoutRedirect =>
      'Вы перейдёте в GoCardless для безопасного ввода банковских реквизитов и настройки Direct Debit.';

  @override
  String get servicesCheckoutUnavailable =>
      'Оформление подписки сейчас недоступно для этого аккаунта.';

  @override
  String get servicesSubscriptionStarted => 'Дата начала подписки';

  @override
  String get servicesNextPaymentAmount => 'Сумма следующего платежа';

  @override
  String get servicesAutoRenew => 'Автопродление';

  @override
  String get servicesSaveChanges => 'Сохранить изменения';

  @override
  String get servicesContactAddress => 'Рабочий / контактный адрес';

  @override
  String get servicesProvided => 'Предоставляемые услуги';

  @override
  String get servicesProfessionalHeading => 'Профессиональная информация';

  @override
  String get servicesPublishAddress => 'Публиковать полный адрес компании';

  @override
  String get servicesProfileStatus => 'Статус профиля';

  @override
  String get servicesActivationHint =>
      'Заполните профиль и активируйте тариф для автоматической публикации в каталоге.';

  @override
  String get servicesSearchOnly => 'Поиск услуг';

  @override
  String get servicesMatchAny => 'Любая из выбранных услуг';

  @override
  String get servicesTrialActive => 'Пробный период активен';

  @override
  String get servicesTrialEnds => 'Пробный период до';

  @override
  String get servicesStartTrial => 'Начать бесплатный месяц';

  @override
  String get servicesTrialConsent =>
      'Один бесплатный календарный месяц без списаний. Для платного продления требуется отдельно подтверждённая подписка.';

  @override
  String get servicesSandboxTrialConsent =>
      'Бесплатный календарный месяц начинается после настройки Direct Debit. Если не отменить подписку, после пробного периода будет запланирован выбранный ежемесячный платёж.';

  @override
  String get servicesNativeBillingInfo =>
      'Эта сборка сохраняет выбранный тариф и синхронизирует статус подписки. Оформление подписки в ней недоступно.';

  @override
  String get servicesPlanSaved =>
      'Тариф сохранён. Подписка ещё не активирована.';

  @override
  String get servicesOwnerPrivate => 'Приватно — видно только вам';

  @override
  String get servicesPublicationIncomplete => 'Профиль не заполнен';

  @override
  String get servicesPublicationInactive => 'Профиль не активен';

  @override
  String get servicesPublicationPaymentPending =>
      'Ожидается активация подписки или оплата';

  @override
  String get servicesPublicationHidden => 'Вы скрыли профиль';

  @override
  String get servicesPublicationChanges => 'Требуются изменения';

  @override
  String get servicesPublicationActive => 'Профиль активен — опубликован';

  @override
  String get servicesPublicationExpired => 'Срок подписки истёк';

  @override
  String get servicesPublicationSuspended => 'Профиль приостановлен';

  @override
  String get servicesPublicationNeedsPlan =>
      'Для публикации в каталоге нужен действующий тариф.';

  @override
  String get servicesGoBilling => 'Перейти к подписке';

  @override
  String get servicesBillingRefresh => 'Обновить статус подписки';

  @override
  String get servicesRequestChanges => 'Запросить изменения';

  @override
  String get servicesPerformance => 'Статистика';

  @override
  String get serviceChatLabel => 'Переписка об услуге';

  @override
  String get serviceChatRequests => 'Запросы';

  @override
  String get serviceChatClients => 'Клиенты';

  @override
  String get serviceChatSearch => 'Поиск по имени или услуге';

  @override
  String get serviceChatArchive => 'Архив';

  @override
  String get serviceChatBackToInbox => 'Вернуться к перепискам';

  @override
  String get serviceChatRestore => 'Восстановить из архива';

  @override
  String get serviceChatMoveRequest => 'Переместить в запросы';

  @override
  String get serviceChatMoveClient => 'Принять';

  @override
  String get serviceChatUnread => 'Отметить как непрочитанное';

  @override
  String get serviceChatRead => 'Прочитано';

  @override
  String get serviceChatBlock => 'Заблокировать переписку';

  @override
  String get serviceChatBlocked =>
      'Новые сообщения заблокированы. История переписки доступна.';

  @override
  String get serviceChatBlockConfirm =>
      'Заблокировать новые сообщения? История переписки останется доступной.';

  @override
  String get serviceChatReport => 'Пожаловаться на переписку';

  @override
  String get serviceChatReportReason => 'Причина (необязательно)';

  @override
  String get serviceChatOlder => 'Загрузить предыдущие сообщения';

  @override
  String get serviceChatError =>
      'Не удалось выполнить действие. Попробуйте ещё раз.';

  @override
  String get serviceChatFileLimit => 'До 4 файлов общим размером до 8 МБ.';

  @override
  String get serviceChatEnquiriesStat => 'Новые запросы';

  @override
  String get serviceChatConversationsStat => 'Переписки, начатые заказчиками';

  @override
  String get serviceChatClientsStat => 'Переписки с клиентами';

  @override
  String get servicesDiscardEdits =>
      'Отменить несохранённые изменения профиля?';

  @override
  String get servicesVatNumber => 'Регистрационный номер НДС';

  @override
  String get servicesMembership => 'Членство в профессиональной организации';

  @override
  String get servicesRegistrationAuthority => 'Регистрирующий орган';

  @override
  String get servicesLicenceNumber => 'Номер лицензии';

  @override
  String get servicesInsurance => 'Профессиональная страховка';

  @override
  String get servicesPublishProfessional =>
      'Отправить дополнительное описание на модерацию для публикации';

  @override
  String get servicesAddDocument => 'Добавить профессиональный документ';

  @override
  String get servicesPrivateDocuments =>
      'Оригиналы остаются приватными. Публикуются только одобренные сведения.';

  @override
  String get servicesDocumentName => 'Название документа';

  @override
  String get servicesDocumentIssuer =>
      'Организация, выдавшая документ (необязательно)';

  @override
  String get servicesDocumentNumber =>
      'Регистрационный номер (приватно, необязательно)';

  @override
  String get servicesDocumentIssued => 'Дата выдачи (необязательно)';

  @override
  String get servicesDocumentExpires => 'Срок действия (необязательно)';

  @override
  String get servicesDocumentFile => 'Выбрать PDF или изображение (до 3 МБ)';

  @override
  String get servicesDocumentPublishSummary => 'Запросить публикацию сведений';

  @override
  String get servicesDocumentPrivate => 'Приватный';

  @override
  String get servicesDocumentPending => 'На модерации';

  @override
  String get servicesDocumentPublished => 'Сведения опубликованы';

  @override
  String get servicesDocumentRejected => 'Отклонён';

  @override
  String get servicesDocumentPreview => 'Просмотр';

  @override
  String get servicesDocumentApprove => 'Одобрить сведения';

  @override
  String get servicesDocumentReject => 'Отклонить сведения';

  @override
  String get servicesDocumentError =>
      'Не удалось обработать документ. Проверьте формат и размер (3 МБ) и повторите.';

  @override
  String get servicesDocumentsHeading => 'Профессиональные документы';

  @override
  String get servicesDocumentSelfReported =>
      'Указано исполнителем, независимо не проверено';

  @override
  String get servicesCategoryHeading => 'Категории услуг';

  @override
  String get servicesMatchingProviders => 'Подходящие поставщики';

  @override
  String get servicesAdvancedSearch => 'Расширенный поиск';

  @override
  String get servicesUseAdvancedSearch => 'Открыть расширенный поиск';

  @override
  String get servicesMobileNoProviders => 'Подходящие поставщики не найдены.';

  @override
  String get servicesSortDistance => 'Расстояние';

  @override
  String get servicesSortRating => 'Рейтинг';

  @override
  String get serviceAdminManagement => 'Управление услугами';

  @override
  String get serviceAdminOverview => 'Обзор услуг';

  @override
  String get serviceAdminProviders => 'Поставщики услуг';

  @override
  String get serviceAdminCategories => 'Категории';

  @override
  String get serviceAdminCatalogue => 'Каталог услуг';

  @override
  String get serviceAdminRequests => 'Запросы услуг';

  @override
  String get serviceAdminReviews => 'Отзывы и модерация';

  @override
  String get serviceAdminPlans => 'Тарифы подписки';

  @override
  String get serviceAdminPlanFeatures => 'Возможности для новых подписок';

  @override
  String get serviceAdminSubscriptions => 'Подписки';

  @override
  String get serviceAdminFeatured => 'Продвигаемые профили';

  @override
  String get serviceAdminReports => 'Жалобы и обращения';

  @override
  String get serviceAdminProviderCount => 'Зарегистрированные поставщики';

  @override
  String get serviceAdminPublishedCount => 'Опубликованные профили';

  @override
  String get serviceAdminSubscriptionCount => 'Активные тестовые подписки';

  @override
  String get serviceAdminSuspendedCount => 'Приостановленные профили';

  @override
  String get serviceAdminRequestCount => 'Открытые запросы услуг';

  @override
  String get serviceAdminReviewCount => 'Отзывы на модерации';

  @override
  String get serviceAdminCatalogueCount => 'Активные записи каталога';

  @override
  String get serviceAdminReportCount => 'Открытые жалобы на поставщиков';

  @override
  String get serviceAdminAll => 'Все статусы';

  @override
  String get serviceAdminPending => 'На рассмотрении';

  @override
  String get serviceAdminApproved => 'Одобрено';

  @override
  String get serviceAdminMerged => 'Объединено';

  @override
  String get serviceAdminClarification => 'Запрошено уточнение';

  @override
  String get serviceAdminReply => 'Ответ на запрос';

  @override
  String get serviceAdminDraft => 'Черновик';

  @override
  String get serviceAdminActive => 'Активно';

  @override
  String get serviceAdminInactive => 'Неактивно';

  @override
  String get serviceAdminResolved => 'Решено';

  @override
  String get serviceAdminDismissed => 'Закрыто без мер';

  @override
  String get serviceAdminEmpty => 'Нет записей по этим параметрам.';

  @override
  String get serviceAdminSearchProvider => 'Имя или UID поставщика';

  @override
  String get serviceAdminSuspendListing => 'Скрыть карточку';

  @override
  String get serviceAdminRestoreListing => 'Восстановить карточку';

  @override
  String get serviceAdminPauseSponsored => 'Приостановить продвижение';

  @override
  String get serviceAdminRestoreSponsored => 'Восстановить продвижение';

  @override
  String get serviceAdminAuthorize => 'Разрешить регулируемую услугу';

  @override
  String get serviceAdminRevoke => 'Отозвать разрешение';

  @override
  String get serviceAdminResolve => 'Решить жалобу';

  @override
  String get serviceAdminManageGrant => 'Управление доступом';

  @override
  String get serviceAdminRecordId => 'Постоянный ID';

  @override
  String get serviceAdminParent => 'ID родительской категории';

  @override
  String get serviceAdminRoot => 'ID основной категории';

  @override
  String get serviceAdminType => 'Тип записи';

  @override
  String get serviceAdminOrder => 'Порядок отображения';

  @override
  String get serviceAdminIcon => 'Значок категории';

  @override
  String get serviceAdminAliases => 'Синонимы (по одному на строку)';

  @override
  String get serviceAdminCodeSystem => 'Система кодов квалификации';

  @override
  String get serviceAdminLevel => 'Уровень квалификации';

  @override
  String get serviceAdminAwarder => 'Организация, выдавшая квалификацию';

  @override
  String get serviceAdminChecked => 'Дата проверки источника (ГГГГ-ММ-ДД)';

  @override
  String get serviceAdminPolicy => 'Правило для профессиональной деятельности';

  @override
  String get serviceAdminActivityDependent => 'Зависит от вида деятельности';

  @override
  String get serviceAdminAdministrative => 'Только административная помощь';

  @override
  String get serviceAdminRequired => 'Требуется разрешение';

  @override
  String get serviceAdminReplacement => 'ID заменяющей услуги';

  @override
  String get serviceAdminNewCategory => 'Новая категория';

  @override
  String get serviceAdminNewSubcategory => 'Новая подкатегория';

  @override
  String get serviceAdminNewService => 'Новая услуга';

  @override
  String get serviceAdminMerge => 'Объединить с существующей записью';

  @override
  String get serviceAdminReviewReports => 'Жалобы на отзывы';

  @override
  String get serviceAdminComplaints => 'Жалобы на поставщиков';

  @override
  String get serviceAdminPhotos => 'Проверить фотографии';

  @override
  String get serviceAdminPublishMedia => 'Опубликовать выбранные фото';

  @override
  String get serviceAdminEligible => 'Право на публикацию действует';

  @override
  String get serviceAdminNotEligible => 'Нет действующего права на публикацию';

  @override
  String get serviceAdminReported => 'Поступила жалоба';

  @override
  String get serviceAdminCategory => 'Категория';

  @override
  String get serviceAdminSubcategory => 'Подкатегория';

  @override
  String get serviceAdminCourse => 'Курс';

  @override
  String get serviceAdminQualification => 'Квалификация';

  @override
  String get serviceAdminAssessment => 'Оценка';

  @override
  String get serviceAdminTest => 'Тест';

  @override
  String get serviceAdminCardApplication => 'Помощь с получением карты';

  @override
  String get serviceAdminCardRenewal => 'Помощь с продлением карты';

  @override
  String get serviceAdminFolder => 'Папка';

  @override
  String get serviceAdminAccounting => 'Бухгалтерия';

  @override
  String get serviceAdminLegal => 'Право';

  @override
  String get serviceAdminTraining => 'Обучение';

  @override
  String get serviceAdminConstruction => 'Строительство';

  @override
  String get serviceAdminBusiness => 'Бизнес';

  @override
  String get serviceAdminSafety => 'Безопасность';

  @override
  String get serviceBillingCancelled => 'Отменена';

  @override
  String get serviceBillingSandbox =>
      'GoCardless Sandbox · внутреннее тестирование · без реальных списаний';

  @override
  String get servicesAwaitingMandate =>
      'Ожидаем подтверждения Direct Debit. Повторно вводить данные не нужно.';

  @override
  String get servicesAwaitingPayment =>
      'Ожидаем подтверждения первого платежа.';

  @override
  String get serviceBillingIntro => 'Для завершения профиля оплата не нужна.';

  @override
  String get serviceBillingBasic => 'Basic';

  @override
  String get serviceBillingProfessional => 'Professional';

  @override
  String get serviceBillingFeatured => 'Featured';

  @override
  String get serviceBillingMonthly => 'в месяц';

  @override
  String get serviceBillingNone => 'Нет подписки';

  @override
  String get serviceBillingCurrent => 'Текущий тариф';

  @override
  String get serviceBillingNext => 'Следующий тариф';

  @override
  String get serviceBillingRenewal => 'Следующее запланированное списание';

  @override
  String get serviceBillingUntil => 'Доступ до';

  @override
  String get serviceBillingEffective => 'Дата вступления в силу';

  @override
  String get serviceBillingListing => 'Размещение в каталоге и отзывы';

  @override
  String get serviceBillingGallery => 'Расширенный профиль и галерея';

  @override
  String get serviceBillingSponsored =>
      'Приоритет в подходящей выдаче с пометкой «Реклама»';

  @override
  String get serviceBillingStart => 'Настроить Direct Debit';

  @override
  String get serviceBillingResume => 'Продолжить оформление';

  @override
  String get serviceBillingOpen => 'Открыть GoCardless';

  @override
  String get serviceBillingChange => 'Изменить тариф на следующий период';

  @override
  String get serviceBillingTerms =>
      'Я согласен на ежемесячное продление. Используйте только тестовые банковские данные.';

  @override
  String get billingUpgrade => 'Повысить тариф';

  @override
  String get billingDowngrade => 'Понизить тариф';

  @override
  String get billingUndo => 'Отменить смену тарифа';

  @override
  String get billingReactivate => 'Возобновить подписку';

  @override
  String get billingDifference => 'Доплата';

  @override
  String get serviceBillingCancel => 'Отменить подписку';

  @override
  String get serviceBillingChangeNote =>
      'Во время пробного месяца тариф меняется сразу без изменения срока. Платное повышение действует после подтверждения доплаты, снижение с даты продления.';

  @override
  String get serviceBillingCancelNote =>
      'Оплаченный доступ сохранится до конца периода. Уже отправленный в банк платёж может пройти.';

  @override
  String get serviceBillingSync => 'Проверить статус оплаты';

  @override
  String get serviceBillingHistory => 'История платежей';

  @override
  String get serviceBillingGrant => 'Временный доступ';

  @override
  String get serviceBillingExpired => 'Истёк';

  @override
  String get serviceBillingPastDue => 'Платёж просрочен';

  @override
  String get serviceBillingSuspended => 'Приостановлена';

  @override
  String get serviceBillingSettled => 'Подтверждён';

  @override
  String get serviceBillingFailed => 'Не прошёл или возвращён';

  @override
  String get serviceBillingAdmin => 'Управление тарифами Services';

  @override
  String get serviceBillingPrice => 'Опубликовать цену для новых подписок';

  @override
  String get serviceBillingPence => 'Сумма в пенсах (GBP)';

  @override
  String get serviceBillingProviderId => 'UID поставщика';

  @override
  String get serviceBillingComplimentary => 'Бесплатный';

  @override
  String get serviceBillingPromotion => 'Промо';

  @override
  String get serviceBillingTesting => 'Тестовый доступ';

  @override
  String get serviceBillingGrantAction => 'Выдать доступ';

  @override
  String get serviceBillingRevoke => 'Отозвать доступ';

  @override
  String get serviceBillingSuspend => 'Приостановить права';

  @override
  String get serviceBillingRestore => 'Восстановить права';

  @override
  String get serviceBillingStartDate => 'Начало (UTC, YYYY-MM-DD)';

  @override
  String get serviceBillingEndDate => 'Окончание (UTC, YYYY-MM-DD)';

  @override
  String get serviceBillingError =>
      'Не удалось обновить данные подписки. Обновите и попробуйте снова.';

  @override
  String get serviceBillingUnavailable =>
      'Подготовка профиля бесплатна. Выбор предпочтительного тарифа не активирует подписку.';

  @override
  String get serviceBillingChangeBlocked =>
      'Ближайший платёж уже создан, слишком близок или подписка изменилась. Обновите данные перед повтором.';

  @override
  String get serviceReviewWrite => 'Написать отзыв';

  @override
  String get serviceReviewEdit => 'Изменить свой отзыв';

  @override
  String get serviceReviewService => 'Полученная услуга';

  @override
  String get serviceReviewRating => 'Оценка';

  @override
  String get serviceReviewDuplicate =>
      'Для этого поставщика уже есть отзыв от этого аккаунта или с таким текстом.';

  @override
  String get serviceReviewRestricted =>
      'Отзывы доступны клиентам опубликованного профиля. Нельзя оценивать свой или связанный аккаунт.';

  @override
  String get serviceReviewInvalid =>
      'Проверьте доступность услуги, оценку и текст отзыва (15–1200 символов).';

  @override
  String get serviceReviewConflict => 'Отзыв изменён. Обновите страницу.';

  @override
  String get serviceReviewQuota => 'Достигнут дневной лимит отзывов.';

  @override
  String get serviceReviewText => 'Текст отзыва';

  @override
  String get serviceReviewConfirm =>
      'Я получил эту услугу и описываю собственный опыт.';

  @override
  String get serviceReviewIncentive =>
      'Мне не платили и не предлагали вознаграждение за отзыв.';

  @override
  String get serviceReviewPolicy =>
      'Публикуются только отзывы о реальном опыте. Поддельные отзывы, отзывы за вознаграждение и личные данные запрещены. STROYKA не подтверждала сделку. Правила одинаковы для положительных и отрицательных отзывов.';

  @override
  String get serviceReviewPrivacy =>
      'Не указывайте адреса, данные счетов и конфиденциальные документы.';

  @override
  String get serviceReviewRespond => 'Ответить на отзыв';

  @override
  String get serviceReviewResponse => 'Ответ поставщика';

  @override
  String get serviceReviewClarify => 'Запрошено уточнение';

  @override
  String get serviceReviewClarifyAction => 'Запросить уточнение';

  @override
  String get serviceReviewRemoved => 'Снят с публикации';

  @override
  String get serviceReviewReviewReport => 'Пожаловаться на отзыв';

  @override
  String get serviceReviewResponseReport => 'Пожаловаться на ответ';

  @override
  String get serviceReviewFake => 'Подозрение на подделку';

  @override
  String get serviceReviewReward => 'Материал за вознаграждение';

  @override
  String get serviceReviewPrivate => 'Личные данные';

  @override
  String get serviceReviewAbuse => 'Оскорбления или недопустимый материал';

  @override
  String get serviceReviewUnrelated => 'Не относится к услуге';

  @override
  String get serviceReviewOther => 'Другое нарушение правил';

  @override
  String get serviceReviewModeration => 'Модерация отзывов об услугах';

  @override
  String get serviceReviewEmptyQueue => 'Нет дел на модерации';

  @override
  String get serviceReviewDismiss => 'Отклонить жалобу';

  @override
  String get serviceReviewStale =>
      'Версия, на которую пожаловались, больше не видна.';

  @override
  String get serviceReviewSent => 'Отзыв отправлен поставщику услуг';

  @override
  String get serviceReviewSubmitted => 'Отправлено на модерацию';

  @override
  String get serviceReviewReviewError =>
      'Не удалось выполнить действие с отзывом. Проверьте аккаунт и попробуйте снова.';

  @override
  String get serviceReviewStats => 'Статистика профиля';

  @override
  String get serviceReviewWeek => 'Последние 7 дней';

  @override
  String get serviceReviewMonth => 'Последние 30 дней';

  @override
  String get serviceReviewAllTime => 'За всё время';

  @override
  String get serviceReviewViews => 'Просмотры профиля';

  @override
  String get serviceReviewCalls => 'Нажатия «Позвонить»';

  @override
  String get serviceReviewEmails => 'Нажатия ссылки email';

  @override
  String get serviceReviewWebsites => 'Нажатия ссылки на сайт';

  @override
  String get serviceReviewStatsNote =>
      'Нажатия не означают состоявшиеся звонки, доставленные письма или продажи.';

  @override
  String get serviceReviewContinueReview => 'Открыть отзыв';

  @override
  String get serviceReviewRelated =>
      'Нельзя оставить отзыв о провайдере, связанном с вашим аккаунтом.';

  @override
  String get serviceReviewSecureEmail =>
      'Подтвердите email для входа, чтобы отправить отзыв.';

  @override
  String get serviceReviewPublish => 'Опубликовать';

  @override
  String get serviceReviewReject => 'Отклонить';

  @override
  String get serviceReviewReason => 'Причина';

  @override
  String get serviceReviewCustomer => 'Отзыв клиента';

  @override
  String get servicesDirectory => 'Услуги';

  @override
  String get servicesDirectorySearch =>
      'Поиск по услугам, кодам или поставщикам';

  @override
  String get servicesDirectoryLocal => 'Очно';

  @override
  String get servicesDirectoryOnline => 'Онлайн по всей Великобритании';

  @override
  String get servicesDirectoryLocation => 'Город, населённый пункт или индекс';

  @override
  String get servicesDirectoryFindPlace => 'Найти место';

  @override
  String get servicesDirectoryChoosePlace => 'Выберите место';

  @override
  String get servicesDirectoryCurrent => 'Моё местоположение';

  @override
  String get servicesDirectoryCurrentDenied =>
      'Геопозиция недоступна. Введите город или индекс.';

  @override
  String get servicesDirectoryNoPlace =>
      'Место не найдено. Попробуйте ближайший город или индекс.';

  @override
  String get servicesDirectoryLocationFailed =>
      'Не удалось найти это место. Попробуйте ещё раз.';

  @override
  String get servicesDirectoryRadius => 'Радиус';

  @override
  String get servicesDirectoryMiles => 'миль';

  @override
  String get servicesDirectoryDistance => 'Примерное расстояние по прямой';

  @override
  String get servicesDirectoryFind => 'Найти поставщиков';

  @override
  String get servicesDirectoryClasses => 'Категории услуг';

  @override
  String get servicesDirectoryAll => 'Все услуги';

  @override
  String get servicesDirectoryLanguage => 'Язык общения';

  @override
  String get servicesDirectoryNoResults => 'Нет подходящих поставщиков';

  @override
  String get servicesDirectoryRefine =>
      'Слишком много результатов. Выберите услугу, сузьте радиус или уточните запрос.';

  @override
  String get servicesDirectoryError =>
      'Не удалось загрузить услуги. Попробуйте ещё раз.';

  @override
  String get servicesDirectorySponsored => 'Реклама';

  @override
  String get servicesDirectoryCall => 'Позвонить';

  @override
  String get servicesDirectoryEmail => 'Написать на email';

  @override
  String get servicesDirectoryWebsite => 'Открыть сайт';

  @override
  String get servicesDirectoryContactError => 'Не удалось открыть контакт.';

  @override
  String get servicesDirectoryReport => 'Пожаловаться на поставщика';

  @override
  String get servicesDirectoryMisleading => 'Вводящая в заблуждение информация';

  @override
  String get servicesDirectoryContacts => 'Неверные контакты';

  @override
  String get servicesDirectoryContent => 'Недопустимый контент';

  @override
  String get servicesDirectoryClaims => 'Недостоверные сведения об услугах';

  @override
  String get servicesDirectoryFraud => 'Подозрение на мошенничество';

  @override
  String get servicesDirectoryNote => 'Подробности (необязательно)';

  @override
  String get servicesDirectorySend => 'Отправить жалобу';

  @override
  String get servicesDirectoryReported => 'Жалоба отправлена';

  @override
  String get servicesDirectoryReportFailed => 'Не удалось отправить жалобу.';

  @override
  String get servicesCompanyLookup => 'Поиск в реестре Companies House';

  @override
  String get servicesHome => 'Главная';

  @override
  String get servicesReviews => 'Отзывы';

  @override
  String get servicesSignOut => 'Выйти';

  @override
  String get servicesDelivery => 'Формат оказания услуг';

  @override
  String get servicesViewPublic => 'Открыть публичный профиль';

  @override
  String get servicesRemove => 'Удалить услугу';

  @override
  String get servicesClear => 'Очистить поиск';

  @override
  String get servicesCredentials =>
      'Введите корректный email и пароль от шести символов.';

  @override
  String get servicesSeparateAccount => 'Для услуг нужен отдельный аккаунт.';

  @override
  String get servicesCouldNotSave =>
      'Не удалось сохранить. Попробуйте ещё раз.';

  @override
  String get servicesProviderType => 'Тип поставщика';

  @override
  String get servicesIndividual => 'Частный специалист';

  @override
  String get servicesAdviser => 'Независимый консультант';

  @override
  String get servicesAssistant => 'Административный помощник';

  @override
  String get servicesSelfEmployed => 'Самозанятый';

  @override
  String get servicesSoleTrader => 'Индивидуальный предприниматель';

  @override
  String get servicesCompany => 'Компания с ограниченной ответственностью';

  @override
  String get servicesTraining => 'Учебная организация';

  @override
  String get servicesOther => 'Другая форма';

  @override
  String get servicesSelect => 'Выберите услуги';

  @override
  String get servicesSearch => 'Поиск услуг, названий или кодов';

  @override
  String get servicesSelected => 'Выбранные услуги';

  @override
  String get servicesKeepSelecting => 'Продолжить выбор';

  @override
  String get servicesMissing => 'Не нашли нужную услугу?';

  @override
  String get servicesCode => 'Код квалификации (необязательно)';

  @override
  String get servicesSource => 'Ссылка на официальный источник (необязательно)';

  @override
  String get servicesExplanation => 'Пояснение (необязательно)';

  @override
  String get servicesServiceName => 'Название услуги';

  @override
  String get servicesSuggestCategory => 'Предлагаемая категория';

  @override
  String get servicesPublicName => 'Имя или название компании';

  @override
  String get servicesProfessional =>
      'Профессиональная информация (необязательно)';

  @override
  String get servicesCompanyNumber => 'Номер Companies House (необязательно)';

  @override
  String get servicesLanguages => 'Языки общения';

  @override
  String get servicesOnline => 'Услуги онлайн';

  @override
  String get servicesInPerson => 'Очные услуги';

  @override
  String get servicesPrivateAddress => 'Приватный адрес (необязательно)';

  @override
  String get servicesPrivatePostcode =>
      'Приватный почтовый индекс (необязательно)';

  @override
  String get servicesBusinessEmail => 'Рабочий email';

  @override
  String get servicesWebsite => 'Сайт';

  @override
  String get servicesTelephone => 'Телефон';

  @override
  String get servicesShowTelephone => 'Показывать телефон публично';

  @override
  String get servicesShowEmail => 'Показывать рабочий email публично';

  @override
  String get servicesShowWebsite => 'Показывать сайт публично';

  @override
  String get servicesReview => 'Проверьте публичный профиль';

  @override
  String get servicesSubscription => 'Подписка';

  @override
  String get servicesNoPayment =>
      'Настройка оплаты ещё недоступна. Платёж не списывается, подписка не активируется.';

  @override
  String get servicesDashboard => 'Кабинет поставщика';

  @override
  String get servicesReviewsEmpty => 'Пока нет отзывов об услугах.';

  @override
  String get servicesManageServices => 'Управление услугами';

  @override
  String get servicesEditContacts => 'Изменить контакты';

  @override
  String get servicesEditLocation => 'Изменить местоположение';

  @override
  String get servicesVisibility => 'Видимость профиля';

  @override
  String get servicesShowListing => 'Показать профиль';

  @override
  String get servicesHide => 'Скрыть профиль';

  @override
  String get servicesHidden => 'Не опубликован';

  @override
  String get servicesPublished => 'Опубликован';

  @override
  String get servicesGallery => 'Фотографии услуг';

  @override
  String get servicesLogo => 'Добавить или заменить логотип';

  @override
  String get servicesCover => 'Добавить или заменить обложку';

  @override
  String get servicesAddPhoto => 'Добавить фото';

  @override
  String get servicesPhotoFailed => 'Не удалось сохранить фото.';

  @override
  String get servicesNoMatches => 'Подходящих услуг нет.';

  @override
  String get servicesMore => 'Загрузить ещё';

  @override
  String get servicesRequired => 'Заполните указанные поля.';

  @override
  String get servicesPublicContacts => 'Публичные контакты';

  @override
  String get servicesEnablePublicContact =>
      'Чтобы отправить профиль на рассмотрение, включите публичный показ хотя бы одного действительного контакта: телефона, рабочей почты или сайта с HTTPS.';

  @override
  String get servicesInvalidPublicContact => 'Исправьте публичный контакт';

  @override
  String get servicesProposalSubmitted => 'Запрос отправлен на рассмотрение.';

  @override
  String get servicesProposalSendFailed =>
      'Не удалось отправить запрос. Проверьте соединение и повторите попытку.';

  @override
  String get servicesVerify =>
      'Подтвердите адрес для входа перед отправкой профиля в публичный каталог.';

  @override
  String get servicesTermsTitle => 'Условия использования';

  @override
  String get servicesAcceptTerms => 'Я принимаю условия использования.';

  @override
  String get servicesSelectPlan => 'Выбрать тариф';

  @override
  String get servicesPreferredPlan => 'Предпочтительный тариф';

  @override
  String get servicesSendVerification => 'Отправить письмо для подтверждения';

  @override
  String get servicesVerificationSent => 'Письмо для подтверждения отправлено.';

  @override
  String get servicesDraftSaved => 'Черновик сохранён';

  @override
  String get servicesDraftConflict =>
      'Профиль изменён в другом месте. Обновите данные перед сохранением.';

  @override
  String get servicesContinueAccount => 'Продолжить регистрацию услуг';

  @override
  String get servicesPrivatePhotos =>
      'Сохранённые фото видны в опубликованном профиле, если тариф включает галерею. Не добавляйте сюда личные документы.';

  @override
  String get serviceCatalogue => 'Каталог услуг';

  @override
  String get serviceCatalogueProposal => 'Предложить услугу';

  @override
  String get serviceCataloguePending => 'На рассмотрении';

  @override
  String get serviceCatalogueApproved => 'Одобрено';

  @override
  String get serviceCatalogueMerged => 'Объединено';

  @override
  String get serviceCatalogueRejected => 'Отклонено';

  @override
  String get serviceProviderRole => 'Поставщик услуг';

  @override
  String get serviceProviderUnavailable =>
      'Раздел услуг пока недоступен для этой учётной записи.';

  @override
  String get vacancyAiFill => 'Заполнить с ИИ';

  @override
  String get vacancyAiAdd => 'Уточнить с ИИ';

  @override
  String get vacancyAiPrompt => 'Опишите вакансию своими словами.';

  @override
  String get vacancyAiStart => 'Начать запись';

  @override
  String get vacancyAiStop => 'Остановить запись';

  @override
  String get vacancyAiCancel => 'Отмена';

  @override
  String get vacancyAiRetry => 'Повторить заполнение';

  @override
  String get vacancyAiRecording => 'Идёт запись…';

  @override
  String vacancyAiRecordingLimit(String time) {
    return 'Максимальная длительность записи: $time';
  }

  @override
  String get vacancyAiTranscribing => 'Распознаём речь…';

  @override
  String get vacancyAiProcessing => 'Обрабатываем вакансию…';

  @override
  String get vacancyAiMicDenied =>
      'Разрешите доступ к микрофону в настройках устройства.';

  @override
  String get vacancyAiTooShort =>
      'Запись слишком короткая. Попробуйте ещё раз.';

  @override
  String get vacancyAiInvalidRecording =>
      'Не удалось прочитать запись. Запишите ещё раз.';

  @override
  String get vacancyAiNoSpeech => 'Речь не распознана. Запишите ещё раз.';

  @override
  String get vacancyAiConnection =>
      'Не удалось подключиться. Проверьте интернет и попробуйте снова.';

  @override
  String get vacancyAiLimit =>
      'Лимит использования ИИ исчерпан. Форму можно заполнить вручную.';

  @override
  String get vacancyAiUnavailable =>
      'Сейчас заполнение с ИИ недоступно для этой учётной записи.';

  @override
  String get vacancyAiTranscriptionFailed =>
      'Не удалось распознать речь. Попробуйте записать ещё раз.';

  @override
  String get vacancyAiExtractionFailed =>
      'Не удалось заполнить форму по записи. Введённые данные сохранены.';

  @override
  String get vacancyAiReview => 'Проверьте изменения';

  @override
  String get vacancyAiApply => 'Применить изменения';

  @override
  String vacancyAiCheck(String fields) {
    return 'Проверьте: $fields';
  }

  @override
  String vacancyAiMissing(String fields) {
    return 'Не заполнено или требует уточнения: $fields';
  }

  @override
  String vacancyAiBefore(String value) {
    return 'Было: $value';
  }

  @override
  String get vacancyAiEmptyValue => 'Не указано';

  @override
  String get vacancyAiNoChanges => 'Нет изменений для применения.';

  @override
  String get vacancyAiChooseSite => 'Выберите нужный объект';

  @override
  String vacancyAiLinkedSite(String name) {
    return 'Привязать к объекту: $name';
  }

  @override
  String get vacancyAiUnlinkedSite =>
      'Вакансия больше не будет привязана к прежнему объекту.';

  @override
  String get vacancyAiAddressLine2 => 'Строка адреса 2';

  @override
  String get vacancyAiAddressLine3 => 'Строка адреса 3';

  @override
  String get vacancyAiCounty => 'Графство';

  @override
  String get vacancyAiSchedule => 'График работы';

  @override
  String get vacancyAiDetails => 'Данные вакансии';

  @override
  String get chooseLanguage => 'Язык приложения';

  @override
  String get languageNotSaved => 'Не удалось сохранить язык.';

  @override
  String get appLanguage => 'Язык приложения';

  @override
  String get jobs => 'Вакансии';

  @override
  String get map => 'Карта';

  @override
  String get applications => 'Заявки';

  @override
  String get chat => 'Чаты';

  @override
  String get profile => 'Профиль';

  @override
  String get calendar => 'Календарь';

  @override
  String get notifications => 'Уведомления';

  @override
  String get opportunities => 'Приглашения';

  @override
  String get profileMyAccount => 'Профиль и аккаунт';

  @override
  String get admin => 'Администратор';

  @override
  String get info => 'Информация';

  @override
  String get contacts => 'Контакты';

  @override
  String get photos => 'Фото';

  @override
  String get vacancies => 'Вакансии';

  @override
  String get teams => 'Бригады';

  @override
  String get team => 'Бригада';

  @override
  String get single => 'Личные';

  @override
  String get worker => 'Работник';

  @override
  String get employer => 'Работодатель';

  @override
  String get company => 'Компания';

  @override
  String get workerProfile => 'Профиль работника';

  @override
  String get companyProfile => 'Профиль компании';

  @override
  String get billing => 'Оплата';

  @override
  String get search => 'Поиск';

  @override
  String get filter => 'Фильтр';

  @override
  String get filters => 'Фильтры';

  @override
  String get sort => 'Сортировка';

  @override
  String get back => 'Назад';

  @override
  String get next => 'Далее';

  @override
  String get previous => 'Назад';

  @override
  String get close => 'Закрыть';

  @override
  String get cancel => 'Отмена';

  @override
  String get save => 'Сохранить';

  @override
  String get done => 'Готово';

  @override
  String get delete => 'Удалить';

  @override
  String get add => 'Добавить';

  @override
  String get create => 'Создать';

  @override
  String get edit => 'Изменить';

  @override
  String get yes => 'Да';

  @override
  String get skip => 'Пропустить';

  @override
  String get continueAction => 'Продолжить';

  @override
  String get send => 'Отправить';

  @override
  String get retry => 'Повторить';

  @override
  String get tryAgain => 'Попробовать снова';

  @override
  String get refresh => 'Обновить';

  @override
  String get refreshStatus => 'Обновить статус';

  @override
  String get open => 'Открыть';

  @override
  String get openProfile => 'Открыть профиль';

  @override
  String get actions => 'Действия';

  @override
  String get menu => 'Меню';

  @override
  String get noActionsAvailable => 'Нет доступных действий';

  @override
  String get reset => 'Сбросить';

  @override
  String get loading => 'Загрузка…';

  @override
  String get email => 'Эл. почта';

  @override
  String get emailAddress => 'Адрес эл. почты';

  @override
  String get phone => 'Телефон';

  @override
  String get phoneNumber => 'Номер телефона';

  @override
  String get contactPhone => 'Контактный телефон';

  @override
  String get contactEmail => 'Контактная почта';

  @override
  String get password => 'Пароль';

  @override
  String get accountType => 'Тип аккаунта';

  @override
  String get name => 'Имя';

  @override
  String get fullName => 'Имя и фамилия';

  @override
  String get firstName => 'Имя';

  @override
  String get lastName => 'Фамилия';

  @override
  String get companyName => 'Название компании';

  @override
  String get nickname => 'Псевдоним';

  @override
  String get website => 'Сайт';

  @override
  String get postcode => 'Почтовый индекс';

  @override
  String get addressLine1 => 'Адрес, строка 1';

  @override
  String get addressLine2 => 'Адрес, строка 2';

  @override
  String get addressLine3 => 'Адрес, строка 3';

  @override
  String get townCity => 'Город';

  @override
  String get county => 'Графство';

  @override
  String get country => 'Страна';

  @override
  String get about => 'О себе';

  @override
  String get signIn => 'Войти';

  @override
  String get signUp => 'Зарегистрироваться';

  @override
  String get enter => 'Войти';

  @override
  String get registration => 'Регистрация';

  @override
  String get registerWithEmail => 'Регистрация по почте';

  @override
  String get signInWithEmail => 'Вход по почте';

  @override
  String get signInEmailPassword => 'Войти с почтой и паролем';

  @override
  String get forgotPassword => 'Забыли пароль?';

  @override
  String get passwordRecovery => 'Восстановление пароля';

  @override
  String get restoreAccess => 'Восстановить доступ';

  @override
  String get backToSignIn => 'Вернуться ко входу';

  @override
  String get createYourAccount => 'Создайте аккаунт';

  @override
  String get createAccount => 'Создать аккаунт';

  @override
  String get createNewAccount => 'Создать новый аккаунт';

  @override
  String get loginExisting => 'Войти в существующий аккаунт';

  @override
  String get addAnotherAccount => 'Добавить аккаунт';

  @override
  String get logInAndLink => 'Войти и привязать';

  @override
  String get accountLinkPrompt =>
      'Войдите в существующий аккаунт STROYKA или создайте новый.';

  @override
  String get cancelRegistration => 'Отменить регистрацию';

  @override
  String get cancelRegistrationQuestion => 'Отменить регистрацию?';

  @override
  String get leaveRegistration => 'Прервать регистрацию?';

  @override
  String get keepRegistering => 'Продолжить регистрацию';

  @override
  String get discardRegistration => 'Удалить черновик регистрации';

  @override
  String get stay => 'Остаться';

  @override
  String get useLogin => 'Перейти ко входу';

  @override
  String get verifyEmail => 'Подтвердить почту';

  @override
  String get verifyYourEmail => 'Подтвердите почту';

  @override
  String get verifyPhone => 'Подтвердить телефон';

  @override
  String get verifyYourPhone => 'Подтвердите номер телефона';

  @override
  String get checkEmail => 'Проверьте почту';

  @override
  String get changeEmail => 'Изменить почту';

  @override
  String get changePhone => 'Изменить номер телефона';

  @override
  String get sendVerificationLink => 'Отправить ссылку для подтверждения';

  @override
  String get sendSms => 'Отправить SMS';

  @override
  String get sendSmsCode => 'Отправить код по SMS';

  @override
  String get smsIntro => 'Мы отправим код подтверждения по SMS.';

  @override
  String get verificationCode => '6-значный код подтверждения';

  @override
  String get verificationRequired => 'Требуется подтверждение';

  @override
  String get verification => 'Подтверждение';

  @override
  String get verify => 'Подтвердить';

  @override
  String get profileReady => 'Ваш профиль готов';

  @override
  String get registrationCompleted => 'Регистрация завершена';

  @override
  String get couldNotSaveProfile => 'Не удалось сохранить профиль';

  @override
  String get profileSaved => 'Профиль сохранён';

  @override
  String get saveProfile => 'Сохранить профиль';

  @override
  String get authenticationMethod => 'Способ входа';

  @override
  String get authenticationMethods => 'Способы входа';

  @override
  String get passwordLogin => 'Вход по паролю';

  @override
  String get biometricLogin => 'Вход по биометрии';

  @override
  String get simpleEnter => 'Быстрый вход';

  @override
  String get biometricUnavailable => 'Вход по биометрии недоступен';

  @override
  String get biometricNotSetUp => 'Вход по биометрии не настроен.';

  @override
  String get biometricUsePassword =>
      'Не удалось войти по биометрии. Попробуйте войти с паролем.';

  @override
  String get restoreSessionError =>
      'Не удалось восстановить сеанс. Войдите с почтой и паролем.';

  @override
  String get signInAgainVerifyPhone =>
      'Войдите снова, чтобы подтвердить номер телефона.';

  @override
  String get accountLoadError => 'Не удалось загрузить аккаунт. Повторить';

  @override
  String get accountsLoadError => 'Не удалось загрузить аккаунты. Повторить';

  @override
  String get openVerificationEmail =>
      'Откройте ссылку из письма. Проверьте входящие и папку «Спам», затем вернитесь сюда.';

  @override
  String get openFirebaseVerification =>
      'Откройте ссылку подтверждения от Firebase, вернитесь в приложение и нажмите «Обновить».';

  @override
  String get smsUnavailable => 'Проверка по SMS пока недоступна.';

  @override
  String get legalConsent => 'Согласие с условиями';

  @override
  String get legalAgeIntro =>
      'Подтвердите, что вам исполнилось 18 лет и вы согласны с обязательными документами платформы.';

  @override
  String get legalAgeConfirm =>
      'Подтверждаю, что мне исполнилось 18 лет и я согласен с обязательными документами.';

  @override
  String get versionLabel => 'Версия';

  @override
  String get effective => 'Действует с';

  @override
  String get reviewRegistration => 'Проверьте данные регистрации';

  @override
  String get backToDetails => 'Назад к данным';

  @override
  String get addProfileDetails => 'Дополните профиль';

  @override
  String get optionalProfileDetails =>
      'Эти данные необязательны. Их можно добавить позже.';

  @override
  String get experience => 'Опыт';

  @override
  String get years => 'Лет';

  @override
  String get months => 'Месяцев';

  @override
  String get experienceYears => 'Стаж, лет';

  @override
  String get experienceDetails => 'Подробности опыта';

  @override
  String get certificates => 'Сертификаты';

  @override
  String get certifications => 'Сертификация';

  @override
  String get qualifications => 'Квалификация';

  @override
  String get permitsLicences => 'Разрешения и лицензии';

  @override
  String get educationOptional => 'Образование (необязательно)';

  @override
  String get previousWork => 'Предыдущие работы';

  @override
  String get references => 'Рекомендации';

  @override
  String get referencesOptional => 'Рекомендации (необязательно)';

  @override
  String get addReference => 'Добавить рекомендацию';

  @override
  String get refereeName => 'Имя рекомендателя';

  @override
  String get companyRole => 'Компания / должность';

  @override
  String get contactPerson => 'Контактное лицо';

  @override
  String get mainPhone => 'Основной телефон';

  @override
  String get additionalPhones => 'Дополнительные телефоны';

  @override
  String get addPhone => 'Добавить телефон';

  @override
  String get companyPostcode => 'Почтовый индекс компании';

  @override
  String get companyAddressLine1 => 'Адрес компании, строка 1';

  @override
  String get ourGoals => 'Наши цели и задачи';

  @override
  String get ourAdvantages => 'Наши преимущества';

  @override
  String get ourClients => 'Наши клиенты';

  @override
  String get whoWeAre => 'О компании';

  @override
  String get ourHistory => 'Наша история';

  @override
  String get aboutCompany => 'О компании';

  @override
  String get profileHeaderBackground => 'Фон профиля';

  @override
  String get chooseBackground => 'Выбрать фон';

  @override
  String get chooseAvatar => 'Выбрать аватар';

  @override
  String get positionAvatar => 'Расположите аватар';

  @override
  String get useAvatar => 'Использовать аватар';

  @override
  String get dragPinch => 'Перетащите фото. Масштаб меняется двумя пальцами.';

  @override
  String get workGallery => 'Галерея работ';

  @override
  String get myWorkGallery => 'Моя галерея работ';

  @override
  String get noWorkPhotos => 'Пока нет фото работ';

  @override
  String get noCompanyPhotos => 'Пока нет фото компании';

  @override
  String get removePhoto => 'Удалить фото';

  @override
  String get support => 'Поддержка';

  @override
  String get settings => 'Настройки';

  @override
  String get myAccount => 'Мой аккаунт';

  @override
  String get aboutApp => 'О приложении';

  @override
  String get logout => 'Выйти';

  @override
  String get deleteAccount => 'Удалить аккаунт';

  @override
  String get editProfile => 'Изменить профиль';

  @override
  String get inboxAdmin => 'Сообщения администратора';

  @override
  String get viewAdminMessage => 'Открыть сообщение администратора';

  @override
  String get subscriptions => 'Подписки';

  @override
  String get jobSubscription => 'Подписка на вакансии';

  @override
  String get apply => 'Подать заявку';

  @override
  String get applied => 'Заявка подана';

  @override
  String get notApplied => 'Нет заявки';

  @override
  String get pending => 'На рассмотрении';

  @override
  String get review => 'Рассмотрение';

  @override
  String get accepted => 'Принято';

  @override
  String get rejected => 'Отклонено';

  @override
  String get left => 'Осталось';

  @override
  String get withdrawn => 'Отозвано';

  @override
  String get offer => 'Предложение работы';

  @override
  String get offers => 'Предложения';

  @override
  String get makeOffer => 'Предложить работу';

  @override
  String get sendOffer => 'Отправить предложение';

  @override
  String get offerSent => 'Предложение отправлено';

  @override
  String get offerAccepted => 'Предложение принято';

  @override
  String get offerRejected => 'Предложение отклонено';

  @override
  String get offerWithdrawn => 'Предложение отозвано';

  @override
  String get acceptOffer => 'Принять предложение';

  @override
  String get rejectOffer => 'Отклонить предложение';

  @override
  String get withdrawOffer => 'Отозвать предложение';

  @override
  String get reject => 'Отклонить';

  @override
  String get offerDetails => 'Условия предложения';

  @override
  String get yourOffer => 'Ваше предложение';

  @override
  String get offerDetailsOptional => 'Условия предложения (необязательно)';

  @override
  String get noOfferDetails => 'Условия предложения не указаны';

  @override
  String get offerReviewPrompt =>
      'Проверьте предложение перед отправкой. Обязательна только дата начала.';

  @override
  String offerRecipient(String value) {
    return 'Кому: $value';
  }

  @override
  String labelValue(String label, String value) {
    return '$label: $value';
  }

  @override
  String get startDateRequired => 'Дата начала (обязательно)';

  @override
  String get selectStartDate => 'Выберите дату начала.';

  @override
  String get futureStartDate => 'Выберите сегодня или будущую дату.';

  @override
  String get invalidRate => 'Укажите ставку или цену больше нуля.';

  @override
  String get chooseDeadline =>
      'Укажите дату и время окончания действия предложения.';

  @override
  String get futureDeadline =>
      'Срок действия предложения должен истекать в будущем.';

  @override
  String get workEndAfterStart =>
      'Время окончания должно быть позже начала работы.';

  @override
  String get couldNotAcceptOffer => 'Не удалось принять предложение';

  @override
  String get couldNotRejectOffer => 'Не удалось отклонить предложение';

  @override
  String get couldNotSendOffer => 'Не удалось отправить предложение';

  @override
  String get trade => 'Профессия';

  @override
  String get tradeRole => 'Профессия / должность';

  @override
  String get primaryTrade => 'Основная профессия';

  @override
  String get addTrade => 'Добавить профессию';

  @override
  String get searchTrades => 'Поиск строительных профессий';

  @override
  String get workFormat => 'Формат работы';

  @override
  String get workFormatsHint => 'Почасовая оплата, за проект, договорная';

  @override
  String get daywork => 'Почасовая оплата';

  @override
  String get price => 'Цена за проект';

  @override
  String get negotiable => 'Договорная';

  @override
  String get notSpecified => 'Не указано';

  @override
  String get priceGbp => 'Цена за проект (£)';

  @override
  String get rateGbp => 'Ставка (£)';

  @override
  String get projectPrice => 'Общая цена за проект';

  @override
  String get hourlyRate => 'Почасовая ставка';

  @override
  String get rateAmount => 'Размер ставки';

  @override
  String get ratePrice => 'Ставка / цена';

  @override
  String get workPeriod => 'Период работы';

  @override
  String get hoursPerWeek => 'Часов в неделю';

  @override
  String get workSchedule => 'График работы';

  @override
  String get schedule => 'График';

  @override
  String get workStarts => 'Начало работы';

  @override
  String get workEnds => 'Конец работы';

  @override
  String get selectTime => 'Выбрать время';

  @override
  String get clearWorkStart => 'Удалить время начала';

  @override
  String get clearWorkEnd => 'Удалить время окончания';

  @override
  String get sitePostcode => 'Почтовый индекс объекта';

  @override
  String get siteAddressLine1 => 'Адрес объекта, строка 1';

  @override
  String get siteAddress => 'Адрес объекта';

  @override
  String get firstDay => 'Что нужно в первый день';

  @override
  String get offerRequirementsHint =>
      'Документы, сертификаты, инструменты, СИЗ и т. д.';

  @override
  String get offerDescription => 'Описание предложения';

  @override
  String get offerDescriptionHint =>
      'Дополнительные условия, примечания или ожидания';

  @override
  String get offerValidUntil => 'Предложение действует до';

  @override
  String get validUntil => 'Действительно до';

  @override
  String get clearDeadline => 'Убрать срок действия';

  @override
  String get durationExample => '2 недели, 3 месяца, без срока';

  @override
  String get scheduleExample => '7:00–17:00, перерыв 1 час';

  @override
  String get startDate => 'Дата начала';

  @override
  String get endDate => 'Дата окончания';

  @override
  String get date => 'Дата';

  @override
  String get time => 'Время';

  @override
  String get start => 'Начало';

  @override
  String get end => 'Окончание';

  @override
  String get workingHours => 'Рабочие часы';

  @override
  String get toolsEquipment => 'Инструменты и оборудование';

  @override
  String get ppe => 'СИЗ';

  @override
  String get licences => 'Лицензии';

  @override
  String get permits => 'Разрешения';

  @override
  String get induction => 'Вводный инструктаж';

  @override
  String get inductionTime => 'Время инструктажа';

  @override
  String get recipient => 'Получатель';

  @override
  String get vacancy => 'Вакансия';

  @override
  String get location => 'Место';

  @override
  String get site => 'Объект';

  @override
  String get siteLocation => 'Объект / место';

  @override
  String get description => 'Описание';

  @override
  String get jobDescription => 'Описание вакансии';

  @override
  String get responsibilities => 'Обязанности';

  @override
  String get candidateRequirements => 'Требования к кандидату';

  @override
  String get requirements => 'Требования';

  @override
  String get requiredDocuments => 'Обязательные документы и сертификаты';

  @override
  String get additionalInformation => 'Дополнительная информация';

  @override
  String get durationField => 'Срок работы (например, 2 недели)';

  @override
  String get expectedStartDate => 'Ожидаемая дата начала';

  @override
  String get expectedStartHelp =>
      'Укажите ожидаемую или примерную дату начала работ.';

  @override
  String get workersNeeded => 'Количество работников';

  @override
  String get withdrawApplication => 'Отозвать заявку';

  @override
  String get reopenApplication => 'Восстановить заявку';

  @override
  String get couldNotUpdateApplication => 'Не удалось обновить заявку';

  @override
  String get couldNotSendApplication => 'Не удалось отправить заявку';

  @override
  String get applicationSent => 'Заявка отправлена';

  @override
  String get teamApplicationSent => 'Заявка бригады отправлена';

  @override
  String get applicationWithdrawn => 'Заявка отозвана';

  @override
  String get couldNotWithdrawApplication => 'Не удалось отозвать заявку';

  @override
  String get applicationNotFound => 'Заявка не найдена';

  @override
  String get applyForJob => 'Подать заявку на вакансию';

  @override
  String get applyAsWorker => 'Подать личную заявку';

  @override
  String get applyAsTeam => 'Подать заявку от бригады';

  @override
  String get application => 'Заявка';

  @override
  String get applicants => 'Кандидаты';

  @override
  String get hiredWorkers => 'Нанятые работники';

  @override
  String get workerHired => 'Работник нанят';

  @override
  String get filterApplications => 'Фильтр заявок';

  @override
  String get sortApplications => 'Сортировка заявок';

  @override
  String get status => 'Статус';

  @override
  String get clearFilters => 'Сбросить фильтры';

  @override
  String get oldestFirst => 'Сначала старые';

  @override
  String get newestFirst => 'Сначала новые';

  @override
  String get showOnMap => 'Показать на карте';

  @override
  String get showLocationOnMap => 'Показать место на карте';

  @override
  String get viewVacancy => 'Открыть вакансию';

  @override
  String get notInterested => 'Неинтересно';

  @override
  String get searchJobs => 'Поиск вакансий';

  @override
  String get searchMapJobs => 'Поиск вакансий на карте';

  @override
  String get searchArea => 'Искать в этой области';

  @override
  String get yourLocation => 'Ваше местоположение';

  @override
  String get jobsMap => 'Карта вакансий';

  @override
  String get job => 'Вакансия';

  @override
  String get savedJobs => 'Сохранённые вакансии';

  @override
  String get saveJob => 'Сохранить вакансию';

  @override
  String get removeSaved => 'Убрать из сохранённых';

  @override
  String get showSaved => 'Показать сохранённые вакансии';

  @override
  String get showAllJobs => 'Показать все вакансии';

  @override
  String get allJobs => 'Все вакансии';

  @override
  String get myJobs => 'Мои вакансии';

  @override
  String get marketJobs => 'Вакансии рынка';

  @override
  String get postJob => 'Создать вакансию';

  @override
  String get editJob => 'Изменить вакансию';

  @override
  String get deleteJob => 'Удалить вакансию';

  @override
  String get deleteVacancy => 'Удалить вакансию';

  @override
  String get confirmDeleteJob => 'Удалить эту вакансию?';

  @override
  String get completeJob => 'Завершить работу';

  @override
  String get makeActive => 'Активировать';

  @override
  String get makeInactive => 'Деактивировать';

  @override
  String get subscribeJobs => 'Подписаться на вакансии';

  @override
  String get jobsRefreshError =>
      'Не удалось обновить вакансии. Показаны текущие результаты.';

  @override
  String get vacanciesRefreshError =>
      'Не удалось обновить вакансии. Показаны текущие результаты.';

  @override
  String get jobsLoadError => 'Не удалось загрузить вакансии. Повторить';

  @override
  String get applicationsLoadError => 'Не удалось загрузить заявки. Повторить';

  @override
  String get noMatchingJobs => 'Подходящих вакансий не найдено.';

  @override
  String get expandLocation => 'Расширить область поиска';

  @override
  String get changeTrade => 'Изменить профессию';

  @override
  String get removeDatePreference => 'Убрать ограничение по дате';

  @override
  String get clearSearchFilters => 'Сбросить фильтры поиска';

  @override
  String get couldNotSaveJob => 'Не удалось сохранить вакансию';

  @override
  String get vacancyReview => 'Вакансия отправлена на проверку';

  @override
  String get vacancyEditReview => 'Изменения отправлены на проверку';

  @override
  String get vacancyUnavailable => 'Эта вакансия больше недоступна';

  @override
  String get searchRoleCompany => 'Поиск профессии или компании';

  @override
  String get enterRoleCompany => 'Введите профессию или название компании';

  @override
  String get distance => 'Расстояние';

  @override
  String get distanceFromCity => 'Расстояние от города';

  @override
  String get distancePostcodeHelp =>
      'Расстояние рассчитывается от этого почтового индекса.';

  @override
  String get cities => 'Города';

  @override
  String get salaryPay => 'Оплата';

  @override
  String get payRange => 'Выберите диапазон почасовой оплаты';

  @override
  String get employmentType => 'Тип занятости';

  @override
  String get searchPostcode => 'Найти по индексу';

  @override
  String get enterAddressManually => 'Ввести адрес вручную';

  @override
  String get availableFrom => 'Доступен с';

  @override
  String availableFromDate(String value) {
    return 'Доступен с $value';
  }

  @override
  String get availableNow => 'Доступен сейчас';

  @override
  String get busy => 'Занят';

  @override
  String get notLooking => 'Не ищет работу';

  @override
  String get editAvailability => 'Изменить доступность';

  @override
  String get workAvailability => 'Готовность к работе';

  @override
  String get clearAvailabilityDate => 'Удалить дату доступности';

  @override
  String get couldNotUpdateAvailability => 'Не удалось обновить доступность.';

  @override
  String get allowInvites =>
      'Разрешить проверенным работодателям присылать подходящие приглашения через STROYKA';

  @override
  String get invitePrivacy =>
      'Приглашения остаются в STROYKA. Телефон, почта и точный адрес не передаются.';

  @override
  String get currentNextWork => 'Текущая и предстоящая работа';

  @override
  String get message => 'Сообщение';

  @override
  String get messages => 'Сообщения';

  @override
  String get myChats => 'Мои чаты';

  @override
  String get newMessage => 'Новое сообщение';

  @override
  String get recentChat => 'Недавний чат';

  @override
  String get searchChatTargets => 'Поиск пользователей, бригад или чатов';

  @override
  String get searchUsersTeams => 'Поиск пользователей или бригад';

  @override
  String get searchChats => 'Поиск по чатам';

  @override
  String get closeSearch => 'Закрыть поиск';

  @override
  String get reply => 'Ответить';

  @override
  String get copy => 'Копировать';

  @override
  String get forward => 'Переслать';

  @override
  String get deleteForMe => 'Удалить у себя';

  @override
  String get deleteForEveryone => 'Удалить у всех';

  @override
  String get deleteItem => 'Удалить элемент';

  @override
  String get deleteItemConfirm => 'Удалить этот элемент?';

  @override
  String get editMessage => 'Изменить сообщение';

  @override
  String get messageDeleted => 'Сообщение удалено';

  @override
  String get edited => 'изменено';

  @override
  String get typeMessage => 'Введите сообщение';

  @override
  String get cancelReply => 'Отменить ответ';

  @override
  String get videos => 'Видео';

  @override
  String get files => 'Файлы';

  @override
  String get attachFiles => 'Прикрепить файлы';

  @override
  String get voiceMessage => 'Голосовое сообщение';

  @override
  String get chatLoadError => 'Не удалось загрузить чат.';

  @override
  String get couldNotOpenChat => 'Не удалось открыть чат';

  @override
  String get noChats => 'Пока нет чатов';

  @override
  String get chatUnavailable => 'Этот чат больше недоступен';

  @override
  String get typing => 'печатает…';

  @override
  String get call => 'Позвонить';

  @override
  String get callWorker => 'Позвонить работнику';

  @override
  String get callTeam => 'Позвонить бригаде';

  @override
  String get messageWorker => 'Написать работнику';

  @override
  String get messageEmployer => 'Написать работодателю';

  @override
  String get messageTeam => 'Написать бригаде';

  @override
  String get messageCompany => 'Написать компании';

  @override
  String get messageToWorker => 'Сообщение работнику';

  @override
  String get messageToEmployer => 'Сообщение работодателю';

  @override
  String get messageNegotiation => 'Написать / Обсудить';

  @override
  String get reportChat => 'Пожаловаться на чат';

  @override
  String get reportWorker => 'Пожаловаться на работника';

  @override
  String get reportCompany => 'Пожаловаться на компанию';

  @override
  String get reportJob => 'Пожаловаться на вакансию';

  @override
  String get previousImage => 'Предыдущее фото';

  @override
  String get nextImage => 'Следующее фото';

  @override
  String get addPhoto => 'Добавить фото';

  @override
  String get event => 'Событие';

  @override
  String get reminder => 'Напоминание';

  @override
  String get title => 'Название';

  @override
  String get alert => 'Оповещение';

  @override
  String get notesOptional => 'Заметки (необязательно)';

  @override
  String get optionalNote => 'Необязательная заметка';

  @override
  String get type => 'Тип';

  @override
  String get addToCalendar => 'Добавить в календарь';

  @override
  String get addToPhoneCalendar => 'Добавить в календарь телефона';

  @override
  String get calendarLoadError => 'Не удалось загрузить календарь. Повторить';

  @override
  String get previousMonth => 'Предыдущий месяц';

  @override
  String get nextMonth => 'Следующий месяц';

  @override
  String get searchCalendar => 'Поиск по календарю';

  @override
  String get searchEventTitles => 'Поиск по названию события';

  @override
  String get createCalendarEntry => 'Создать запись в календаре';

  @override
  String get couldNotSaveCalendar =>
      'Не удалось сохранить запись. Попробуйте снова.';

  @override
  String get couldNotUpdateCalendar => 'Не удалось обновить запись.';

  @override
  String get couldNotOpenCalendar =>
      'Не удалось открыть календарь. Попробуйте снова.';

  @override
  String get noEventsToday => 'На этот день нет событий';

  @override
  String get searchResults => 'Результаты поиска';

  @override
  String get hourAccessibility => 'Часы, 24-часовой формат';

  @override
  String get minuteAccessibility => 'Минуты, шаг 5 минут';

  @override
  String get checkingAvailability => 'Проверяем доступность…';

  @override
  String get addUnavailablePeriod => 'Добавить период недоступности';

  @override
  String get couldNotLoadPeriods => 'Не удалось загрузить периоды.';

  @override
  String get noUnavailablePeriods => 'Нет периодов недоступности';

  @override
  String get editPeriod => 'Изменить период';

  @override
  String get deletePeriod => 'Удалить период';

  @override
  String get deleteUnavailablePeriod => 'Удалить период недоступности?';

  @override
  String get findJobs => 'Найти вакансии';

  @override
  String get sendRequest => 'Отправить запрос';

  @override
  String get closeVoiceSearch => 'Закрыть голосовой поиск';

  @override
  String get voiceCorrect => 'Всё верно?';

  @override
  String get voiceFindJobs => 'Да, найти вакансии';

  @override
  String get change => 'Изменить';

  @override
  String get voiceSessionEnded =>
      'Голосовой сеанс завершён. Закройте и откройте поиск снова.';

  @override
  String get voiceRecording => 'Идёт запись. Отпустите для поиска';

  @override
  String get holdMicrophone => 'Удерживайте микрофон и говорите';

  @override
  String get cancelRecording => 'Отменить запись';

  @override
  String get voiceLimitReached =>
      'Лимит голосового поиска исчерпан. Используйте обычный поиск.';

  @override
  String get voicePrivacy =>
      'Речь используется только для понимания запроса и не сохраняется.';

  @override
  String get normalSearch => 'Перейти к обычному поиску';

  @override
  String get dictationHelp =>
      'Удерживайте микрофон, затем отпустите, чтобы вставить текст. Его можно отредактировать.';

  @override
  String get dictationRecording => 'Идёт запись. Отпустите для вставки текста';

  @override
  String get holdDictation => 'Удерживайте микрофон для диктовки';

  @override
  String get createTeam => 'Создать бригаду';

  @override
  String get teamCreated => 'Бригада создана';

  @override
  String get teamName => 'Название бригады';

  @override
  String get teamDescription => 'Описание бригады';

  @override
  String get teamContacts => 'Контакты бригады';

  @override
  String get workerTeams => 'Бригады работника';

  @override
  String get noWorkerTeams => 'Пока нет бригад';

  @override
  String get noTeamDescription => 'Пока нет описания бригады';

  @override
  String get noTeamPortfolio => 'Пока нет портфолио бригады';

  @override
  String get noMembers => 'Пока нет участников';

  @override
  String get noContacts => 'Пока нет контактов';

  @override
  String get noContactDetails => 'Нет контактных данных';

  @override
  String get teamLeaderContact => 'Контакты бригадира';

  @override
  String get teamMemberAdded => 'Участник добавлен';

  @override
  String get couldNotAddTeamMember => 'Не удалось добавить участника';

  @override
  String get removeFromTeam => 'Удалить из бригады';

  @override
  String get removeWorkerConfirm => 'Удалить этого работника из бригады?';

  @override
  String get workerRemoved => 'Работник удалён из бригады';

  @override
  String get couldNotRemoveWorker => 'Не удалось удалить работника из бригады';

  @override
  String get leaveTeam => 'Покинуть бригаду';

  @override
  String get leaveTeamConfirm => 'Покинуть эту бригаду?';

  @override
  String get leave => 'Покинуть';

  @override
  String get deleteTeam => 'Удалить бригаду';

  @override
  String get deleteTeamConfirm =>
      'Удалить бригаду навсегда? Это действие необратимо. Существующие заявки и чаты останутся.';

  @override
  String get memberActions => 'Действия участника';

  @override
  String get addMember => 'Добавить участника';

  @override
  String get addTeamMember => 'Добавить участника бригады';

  @override
  String get backToTeam => 'Назад к бригаде';

  @override
  String get nicknameOrPhone => 'Псевдоним или телефон';

  @override
  String get workerNicknameOrPhone => 'Псевдоним или номер работника';

  @override
  String get positionTeamAvatar => 'Расположите аватар бригады';

  @override
  String get editDescription => 'Изменить описание';

  @override
  String get couldNotCreateTeam => 'Не удалось создать бригаду';

  @override
  String get reviewWorker => 'Оценить работника';

  @override
  String get rateWorker => 'Поставьте оценку работнику';

  @override
  String get leaveReview => 'Оставить отзыв';

  @override
  String get submitReview => 'Отправить отзыв';

  @override
  String get writtenReview => 'Текст отзыва';

  @override
  String get requestReview => 'Попросить отзыв';

  @override
  String get viewReviews => 'Посмотреть отзывы';

  @override
  String get closeReviews => 'Закрыть отзывы';

  @override
  String get couldNotLoadReviews => 'Не удалось загрузить отзывы';

  @override
  String get couldNotLoadReviewRequests =>
      'Не удалось загрузить запросы отзывов. Повторить';

  @override
  String get noEligibleReview =>
      'Нет подходящих принятых или завершённых работ.';

  @override
  String get chooseReviewCompany =>
      'Выберите компанию, с которой у вас была подтверждённая работа.';

  @override
  String get employerReview => 'Отзыв работодателя';

  @override
  String get reviewHint => 'Качество работы, надёжность и общение';

  @override
  String get reviewPrivacy =>
      'Отзыв скрыт, пока вы не опубликуете его в профиле.';

  @override
  String get decline => 'Отклонить';

  @override
  String get publishReview => 'Опубликовать в моём профиле';

  @override
  String get billingRequired => 'Требуется настройка оплаты';

  @override
  String get openBilling => 'Открыть оплату';

  @override
  String get billingEmail => 'Почта для счетов';

  @override
  String get companyBillingEmail => 'Почта компании для счетов *';

  @override
  String get billingEmailHelp =>
      'На этот адрес будут приходить уведомления об оплате и Direct Debit.';

  @override
  String get billingEmailStatus => 'Статус почты для счетов';

  @override
  String get billingStatus => 'Статус оплаты';

  @override
  String get paymentStatus => 'Статус платежа';

  @override
  String get subscriptionStatus => 'Статус подписки';

  @override
  String get nextBillingDate => 'Следующая дата оплаты';

  @override
  String get trialActive => 'Пробный период активен';

  @override
  String get trialStatus => 'Статус пробного периода';

  @override
  String get trialEndDate => 'Окончание пробного периода';

  @override
  String get trialDaysLeft => 'Дней пробного периода осталось';

  @override
  String get currentPlan => 'Текущий тариф';

  @override
  String get pendingPlan => 'Ожидаемый тариф';

  @override
  String get vacancySlotLimit => 'Лимит вакансий';

  @override
  String get usedSlots => 'Использовано мест';

  @override
  String get availableSlots => 'Доступно мест';

  @override
  String get setupDirectDebit => 'Подключить Direct Debit';

  @override
  String get replaceDirectDebit => 'Заменить Direct Debit';

  @override
  String get cancelDirectDebit => 'Отменить Direct Debit';

  @override
  String get cancelDirectDebitQuestion => 'Отменить Direct Debit?';

  @override
  String get cancelSubscription => 'Отменить подписку?';

  @override
  String get billingRecovery =>
      'До восстановления Direct Debit публикация новых вакансий приостановится. Активные вакансии останутся видимыми в течение 3 дней.';

  @override
  String get notification => 'Уведомление';

  @override
  String get collapse => 'Свернуть';

  @override
  String get allNotifications => 'Все уведомления';

  @override
  String get notificationControls =>
      'Выберите уведомления, звуки и счётчики для этого аккаунта.';

  @override
  String get pushMaster => 'Включает и выключает все push-уведомления.';

  @override
  String get jobAlerts => 'Уведомления о вакансиях';

  @override
  String get jobAlertsInfo => 'Новые подходящие вакансии и обновления.';

  @override
  String get applicationUpdates => 'Обновления заявок';

  @override
  String get applicationUpdatesInfo =>
      'Изменения статуса и решения по заявкам.';

  @override
  String get offersAlertsInfo => 'Новые, принятые и отклонённые предложения.';

  @override
  String get messagesChats => 'Сообщения и чаты';

  @override
  String get messagesChatsInfo => 'Уведомления о непрочитанных сообщениях.';

  @override
  String get adminMessages => 'Сообщения администратора';

  @override
  String get adminMessagesInfo =>
      'Сообщения администратора и официальные уведомления.';

  @override
  String get billingNotifications => 'Уведомления об оплате';

  @override
  String get billingNotificationsInfo =>
      'Счета, напоминания об оплате и изменения тарифа.';

  @override
  String get supportReplies => 'Ответы поддержки';

  @override
  String get supportRepliesInfo => 'Ответы и обновления по обращениям.';

  @override
  String get policyUpdates => 'Обновления правил и документов';

  @override
  String get policyUpdatesInfo =>
      'Обновления обязательных документов и правил.';

  @override
  String get sound => 'Звук';

  @override
  String get soundInfo => 'Звук для поддерживаемых push-уведомлений.';

  @override
  String get badgeCounts => 'Счётчик на значке';

  @override
  String get badgeCountsInfo =>
      'Показывать число непрочитанных на значке приложения, если поддерживается.';

  @override
  String get deleteSubscription => 'Удалить подписку';

  @override
  String get deleteSubscriptionQuestion => 'Удалить подписку?';

  @override
  String get subscriptionStops =>
      'Уведомления о подходящих вакансиях по этой подписке прекратятся.';

  @override
  String get incoming => 'Входящие';

  @override
  String get adminMail => 'Почта администратора';

  @override
  String get mailActions => 'Действия с сообщением';

  @override
  String get replyToAdmin => 'Ответить администратору';

  @override
  String get writeReply => 'Напишите ответ';

  @override
  String get hold => 'Приостановить';

  @override
  String get holdWorker => 'Приостановить профиль работника';

  @override
  String get holdEmployer => 'Приостановить профиль работодателя';

  @override
  String get holdProfileReason =>
      'Укажите причину временной блокировки профиля';

  @override
  String get holdVacancyReason =>
      'Укажите причину временной блокировки вакансии';

  @override
  String get profileSuspended => 'Профиль временно заблокирован';

  @override
  String get vacancySuspended => 'Вакансия временно заблокирована';

  @override
  String get holdVacancy => 'Приостановить вакансию';

  @override
  String get restoreVacancy => 'Восстановить вакансию';

  @override
  String get active => 'Активна';

  @override
  String get inactive => 'Неактивна';

  @override
  String get closed => 'Закрыта';

  @override
  String get negotiation => 'Переговоры';

  @override
  String get inReview => 'На рассмотрении';

  @override
  String get all => 'Все';

  @override
  String get notLoggedIn => 'Вход не выполнен';

  @override
  String get noTeamPhotos => 'Пока нет фотографий бригады';

  @override
  String get noTeamContact => 'Нет контактов бригады';

  @override
  String get teamDeleted => 'Бригада удалена';

  @override
  String get teamUnavailable => 'Бригада больше недоступна.';

  @override
  String get noPortfolio => 'Пока нет портфолио';

  @override
  String get companyNotFound => 'Компания не найдена';

  @override
  String get couldNotCrop => 'Не удалось обрезать фото профиля';

  @override
  String get couldNotLoadPortfolio => 'Не удалось загрузить портфолио';

  @override
  String get couldNotLoadSavedJobs =>
      'Не удалось загрузить сохранённые вакансии';

  @override
  String get couldNotLoadInbox => 'Не удалось загрузить входящие сообщения';

  @override
  String get couldNotLoadThread => 'Не удалось загрузить переписку';

  @override
  String get billingRefreshed => 'Статус оплаты обновлён';

  @override
  String get couldNotRefreshBilling => 'Не удалось обновить статус оплаты';

  @override
  String get billingPlanUpdated => 'Тариф обновлён';

  @override
  String get couldNotChangePlan => 'Не удалось изменить тариф';

  @override
  String get couldNotSetupDebit => 'Не удалось начать настройку Direct Debit';

  @override
  String get couldNotDiscardRegistration =>
      'Не удалось отменить регистрацию. Попробуйте снова.';

  @override
  String get couldNotSaveConsent =>
      'Не удалось сохранить согласие. Попробуйте снова.';

  @override
  String get couldNotCall => 'Не удалось начать звонок';

  @override
  String get enterEmailPassword => 'Введите почту и пароль';

  @override
  String get validEmail => 'Введите действительный адрес почты';

  @override
  String get enterPhone => 'Введите номер телефона';

  @override
  String get alreadyApplied => 'Вы уже подали заявку';

  @override
  String get couldNotManageTeam => 'Войдите снова, чтобы управлять бригадой';

  @override
  String get authUsePassword =>
      'Вход по почте и паролю через Firebase остаётся доступным как запасной вариант.';

  @override
  String get authUseSession =>
      'Если сеанс Firebase ещё действует, при запуске доступен быстрый вход. Пароль остаётся запасным вариантом.';

  @override
  String get authBiometricHint =>
      'Проверяет доступность Face ID / Touch ID. Вход по паролю остаётся доступным.';

  @override
  String get notificationsSettings => 'Настройки уведомлений';

  @override
  String get authSettings => 'Настройки входа';

  @override
  String get searchExample => 'Ищу Dryliner в Manchester с 14 октября';

  @override
  String get askStroyka => 'Спросить STROYKA';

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
  String get applyParsed => 'Применить извлечённый текст';

  @override
  String get emailRecoveryHelp =>
      'Для восстановления по почте используется безопасный сброс пароля Firebase. Восстановление по SMS пока недоступно.';

  @override
  String get englishParser =>
      'Импорт распознаёт только английский текст. Его можно отредактировать перед публикацией.';

  @override
  String get manualFields => 'Некоторые поля ещё нужно заполнить вручную';

  @override
  String get previewImportedJob => 'Предпросмотр импортированной вакансии';

  @override
  String get confirmImportedRole =>
      'Профессия не выбирается автоматически. Подтвердите её в форме вакансии.';

  @override
  String get nicknameHelp => 'По этому псевдониму вас могут добавить в бригаду';

  @override
  String get teamSkillsHint =>
      'Навыки, профессии, доступность и типичные проекты бригады';

  @override
  String get skillsHint => 'Профессии, навыки, доступность, типичные проекты';

  @override
  String get requirementsHint => 'Опыт, навыки, право на работу, рекомендации';

  @override
  String get jobDocumentsHint =>
      'CSCS, СИЗ, сертификаты, инструменты, документы';

  @override
  String get mainSkillsHint => 'Основные навыки, типы проектов, обязанности';

  @override
  String get permitHint =>
      'CSCS, право на работу, водительские права, разрешения';

  @override
  String get educationHint => 'Курсы, колледж, обучение';

  @override
  String get qualificationHint =>
      'NVQ, профессиональная квалификация, специальные навыки';

  @override
  String get certificationHint =>
      'CSCS, IPAF, PASMA, первая помощь, безопасность при работе с асбестом';

  @override
  String get previousWorkHint =>
      'Предыдущие проекты, работодатели, обязанности';

  @override
  String get referenceHint => 'Компания, руководитель объекта, мастер';

  @override
  String get makeOfferVariant => 'Предложить работу';

  @override
  String get withdrawApplicationVariant => 'Отозвать заявку';

  @override
  String get acceptOfferVariant => 'Принять предложение';

  @override
  String get rejectOfferVariant => 'Отклонить предложение';

  @override
  String get offerAcceptedVariant => 'Предложение принято';

  @override
  String get forgotPasswordVariant => 'Забыли пароль?';

  @override
  String get addToCalendarVariant => 'Добавить в календарь';

  @override
  String get couldNotRemoveWorkerVariant =>
      'Не удалось удалить работника из бригады';

  @override
  String get jobDescriptionVariant => 'Описание вакансии';

  @override
  String get additionalInformationVariant => 'Дополнительная информация';

  @override
  String get chooseBackgroundVariant => 'Выбрать фон';

  @override
  String get chooseAvatarVariant => 'Выбрать аватар';

  @override
  String get deleteAccountVariant => 'Удалить аккаунт';

  @override
  String get teamNotFound => 'Бригада не найдена';

  @override
  String get noApplicants => 'Пока нет кандидатов';

  @override
  String get offerCalendarAdded => 'Предложение добавлено в календарь';

  @override
  String get calendarReadableDate =>
      'Укажите дату начала в формате, понятном календарю';

  @override
  String get workersInactive =>
      'Некоторые выбранные работники больше неактивны.';

  @override
  String get selectWorkers => 'Сначала выберите работников.';

  @override
  String get noTeamsFound => 'Бригады не найдены';

  @override
  String get teamMembers => 'Участники бригады';

  @override
  String get deselectAll => 'Снять выделение';

  @override
  String get selectAll => 'Выбрать всех';

  @override
  String get emptyMessage => 'Сообщение не может быть пустым';

  @override
  String get nothingToCopy => 'Нечего копировать';

  @override
  String get copied => 'Скопировано';

  @override
  String get nothingToForward => 'Нечего пересылать';

  @override
  String get messageForwarded => 'Сообщение переслано';

  @override
  String get couldNotForward => 'Не удалось переслать сообщение';

  @override
  String get recipientDeleted =>
      'Сообщение не отправлено: пользователь удалил профиль.';

  @override
  String get couldNotUploadAttachment =>
      'Не удалось загрузить вложение. Попробуйте снова.';

  @override
  String get couldNotSendMessage => 'Не удалось отправить сообщение';

  @override
  String get couldNotReadFile => 'Не удалось прочитать файл';

  @override
  String get couldNotSelectPhoto => 'Не удалось выбрать фото';

  @override
  String get couldNotSelectVideo => 'Не удалось выбрать видео';

  @override
  String get couldNotSelectFile => 'Не удалось выбрать файл';

  @override
  String get microphoneRequired => 'Нужен доступ к микрофону';

  @override
  String get couldNotStartRecording => 'Не удалось начать запись';

  @override
  String get couldNotReadRecording => 'Не удалось прочитать аудиозапись';

  @override
  String get couldNotSendVoice => 'Не удалось отправить голосовое сообщение';

  @override
  String get forwarded => 'Переслано';

  @override
  String get noPhone => 'Номер телефона не указан';

  @override
  String get online => 'В сети';

  @override
  String get noMessages => 'Пока нет сообщений.';

  @override
  String get emailVerified => 'Почта подтверждена';

  @override
  String get verificationEmailSent => 'Письмо для подтверждения отправлено';

  @override
  String get emailPending => 'Почта пока не подтверждена.';

  @override
  String get phoneVerified => 'Телефон подтверждён';

  @override
  String get couldNotRemoveCompanyPhoto => 'Не удалось удалить фото компании';

  @override
  String get selectAtLeastOneTrade => 'Выберите хотя бы одну профессию.';

  @override
  String get enterName => 'Введите имя';

  @override
  String get enterCompanyName => 'Введите название компании';

  @override
  String get enterFullName => 'Введите имя и фамилию.';

  @override
  String get acceptLegalFirst => 'Сначала примите обязательные документы.';

  @override
  String get companyProfileIntro =>
      'Заполните профиль, чтобы работники лучше узнали вашу компанию. Это поможет найти подходящих специалистов.';

  @override
  String get workerProfileIntro =>
      'Заполните профиль, чтобы работодатели могли оценить ваш опыт и предложить подходящую работу.';

  @override
  String get changeBackground => 'Изменить фон';

  @override
  String get discardWarn =>
      'Данные незавершённой регистрации будут удалены. Способ входа останется доступен.';

  @override
  String get discardWarnReuse =>
      'Данные незавершённой регистрации будут удалены. Вы сможете зарегистрироваться снова тем же способом.';

  @override
  String get discardConnection =>
      'Не удалось отменить регистрацию. Проверьте подключение и попробуйте снова.';

  @override
  String get selectTradeList => 'Выберите профессию из списка.';

  @override
  String get saveRegDetailsError =>
      'Не удалось сохранить данные регистрации. Попробуйте снова.';

  @override
  String get companyGallery => 'Галерея компании';

  @override
  String get uploading => 'Загрузка…';

  @override
  String get emailNotVerified => 'Почта не подтверждена';

  @override
  String get sendLink => 'Отправить ссылку';

  @override
  String get phoneNotVerified => 'Телефон не подтверждён';

  @override
  String get verifyBeforeContinue =>
      'Подтвердите почту, прежде чем продолжить. Проверьте входящие и спам.';

  @override
  String get verifyPhoneBeforeContinue =>
      'Подтвердите номер телефона, прежде чем продолжить.';

  @override
  String get continueVerification => 'Перейти к подтверждению';

  @override
  String get completeRegistration => 'Завершить регистрацию';

  @override
  String get resendCode => 'Отправить код снова';

  @override
  String get noApplications => 'Пока нет заявок';

  @override
  String get teamApplication => 'Заявка бригады';

  @override
  String get vacancyActivated => 'Вакансия активирована';

  @override
  String get vacancyMadeInactive => 'Вакансия деактивирована';

  @override
  String get vacancyDeleted => 'Вакансия удалена';

  @override
  String get userNotLoggedIn => 'Вход не выполнен';

  @override
  String get couldNotUploadCompanyPhotos =>
      'Не удалось загрузить фото компании';

  @override
  String get profileUnavailable => 'Этот профиль временно недоступен.';

  @override
  String get restoreProfile => 'Восстановить профиль';

  @override
  String get holdProfile => 'Приостановить профиль';

  @override
  String get couldNotLoadVacancies => 'Не удалось загрузить вакансии';

  @override
  String get noVacancies => 'Нет вакансий для показа.';

  @override
  String get addCompanyPhotos => 'Добавить фото компании';

  @override
  String get debitSetupOpened =>
      'Настройка Direct Debit открыта. Вернитесь сюда, чтобы обновить статус.';

  @override
  String get debitSetupReturn =>
      'Настройка Direct Debit открыта. Вернитесь сюда для обновления.';

  @override
  String get debitCancelRequested => 'Запрошена отмена Direct Debit';

  @override
  String get couldNotCancelDebit => 'Не удалось отменить Direct Debit';

  @override
  String get updatingPlan => 'Обновление тарифа…';

  @override
  String get changePlan => 'Изменить тариф';

  @override
  String get openingDebit => 'Открытие Direct Debit…';

  @override
  String get noHiredWorkers => 'Нет нанятых работников';

  @override
  String get acceptLegalContinue =>
      'Примите обязательные документы, чтобы продолжить';

  @override
  String get finish => 'Завершить';

  @override
  String get vacancyTemporarilyHeld => 'Эта вакансия временно заблокирована.';

  @override
  String get employerTemporarilyHeld =>
      'Этот работодатель временно заблокирован.';

  @override
  String get noPositionsLeft => 'Свободных мест нет';

  @override
  String get notEnoughSpots => 'Недостаточно свободных мест';

  @override
  String get jobDeleted => 'Вакансия удалена';

  @override
  String get noDescription => 'Нет описания';

  @override
  String get jobCompleted => 'Работа завершена';

  @override
  String get noPhotos => 'Пока нет фото';

  @override
  String get companyDetailsUnavailable => 'Данные компании недоступны';

  @override
  String get companyJobsLoadError => 'Не удалось загрузить вакансии компании';

  @override
  String get noActiveCompanyJobs => 'У компании нет активных вакансий';

  @override
  String get pleaseLogIn => 'Сначала войдите в аккаунт';

  @override
  String get jobAlertPostcode => 'Введите индекс для подписки на вакансии';

  @override
  String get postcodeNotFound => 'Почтовый индекс не найден';

  @override
  String get jobAlertSaved => 'Уведомление о вакансиях сохранено';

  @override
  String get noSavedJobs => 'Пока нет сохранённых вакансий.';

  @override
  String get noSavedJobsYou => 'У вас пока нет сохранённых вакансий.';

  @override
  String get noJobs => 'Вакансии не найдены.';

  @override
  String get restoreRegError =>
      'Не удалось восстановить регистрацию. Попробуйте снова.';

  @override
  String get createAccountError =>
      'Не удалось создать аккаунт. Попробуйте снова.';

  @override
  String get signInError => 'Не удалось войти. Попробуйте снова.';

  @override
  String get appliedSuccessfully => 'Заявка подана';

  @override
  String get noActiveVacancies => 'Нет активных вакансий.';

  @override
  String get loadError => 'Ошибка загрузки';

  @override
  String get hired => 'Нанят';

  @override
  String get chatSearchError => 'Не удалось выполнить поиск по чатам.';

  @override
  String get noUsers => 'Пользователи не найдены.';

  @override
  String get startChat => 'Начать чат';

  @override
  String get openChat => 'Открыть чат';

  @override
  String get jobUnavailable => 'Эта вакансия больше недоступна';

  @override
  String get itemUnavailable => 'Этот элемент больше недоступен.';

  @override
  String get applicationUnavailable => 'Эта заявка больше недоступна';

  @override
  String get missingOfferJob => 'Для предложения не найдены данные вакансии';

  @override
  String get noNotifications => 'Нет уведомлений';

  @override
  String get smsRecoveryUnavailable =>
      'Сброс пароля по SMS пока недоступен. Воспользуйтесь почтой.';

  @override
  String get validEmailAddress => 'Введите действительный адрес почты';

  @override
  String get passwordResetSent =>
      'Отправлено письмо для сброса пароля. Откройте ссылку Firebase, чтобы задать новый пароль.';

  @override
  String get sendResetEmail => 'Отправить письмо для сброса';

  @override
  String get couldNotUploadPortfolio => 'Не удалось загрузить фото портфолио';

  @override
  String get couldNotSelectJobPhotos => 'Не удалось выбрать фото вакансии';

  @override
  String get vacancyTextImported => 'Текст вакансии импортирован';

  @override
  String get vacancyImportFailed =>
      'Не удалось импортировать файл вакансии. Вакансию можно создать вручную.';

  @override
  String get retryAccess => 'Проверить доступ снова';

  @override
  String get parsingVacancy => 'Чтение файла вакансии…';

  @override
  String get importVacancy => 'Импорт файла вакансии';

  @override
  String get openingPhotos => 'Открытие фотографий…';

  @override
  String get addPhotos => 'Добавить фото';

  @override
  String get updateJob => 'Обновить вакансию';

  @override
  String get createJob => 'Создать вакансию';

  @override
  String get teamBackgroundError => 'Не удалось обновить фон бригады.';

  @override
  String get teamPhotosError => 'Не удалось загрузить фото бригады';

  @override
  String get workerNotFound => 'Работник не найден';

  @override
  String get onlyWorkers => 'Можно добавлять только работников';

  @override
  String get alreadyInTeam => 'Работник уже в этой бригаде';

  @override
  String get leaderCannotRemoveSelf => 'Бригадир не может удалить себя здесь.';

  @override
  String get onlyLeaderManages =>
      'Только бригадир может управлять составом бригады.';

  @override
  String get workerNotInTeam => 'Этого работника больше нет в бригаде.';

  @override
  String get leaderShouldDelete => 'Бригадир может удалить бригаду';

  @override
  String get youLeftTeam => 'Вы покинули бригаду';

  @override
  String get couldNotDeleteTeam => 'Не удалось удалить бригаду';

  @override
  String get teamPortfolio => 'Портфолио бригады';

  @override
  String get teamLeader => 'Бригадир';

  @override
  String get couldNotAddAssignment =>
      'Не удалось добавить назначение в календарь.';

  @override
  String get currentAssignment => 'Текущее назначение';

  @override
  String get nextAssignment => 'Следующее назначение';

  @override
  String get opportunityUnavailable => 'Это приглашение больше недоступно.';

  @override
  String get vacancyDetailsUnavailable => 'Данные вакансии недоступны.';

  @override
  String get opportunityOpenError => 'Не удалось открыть приглашение.';

  @override
  String get opportunityUpdateError => 'Не удалось обновить приглашение.';

  @override
  String get accountChangedOpportunities =>
      'Аккаунт изменился. Откройте приглашения снова.';

  @override
  String get opportunityLoadError => 'Не удалось загрузить приглашения.';

  @override
  String get noInvites => 'Пока нет приглашений на вакансии.';

  @override
  String get employerReviews => 'Отзывы работодателей';

  @override
  String get teamAlreadyExists => 'Бригада уже существует';

  @override
  String get switchAccount => 'Сменить аккаунт';

  @override
  String get askPrivacy =>
      'Ask STROYKA помогает искать вакансии. Переписка не сохраняется.';

  @override
  String get askIntro =>
      'Укажите профессию, место работы и когда вы можете начать.';

  @override
  String get voiceIntroLong =>
      'Назовите профессию, место работы и когда вы можете начать.';

  @override
  String get recordingRelease => 'Идёт запись · отпустите для завершения';

  @override
  String get holdToTalk => 'Удерживайте и говорите · до 30 сек.';

  @override
  String get noCompanyDescription => 'Пока нет описания компании';

  @override
  String get transcribing => 'Распознавание речи…';

  @override
  String get upTo60Seconds => 'До 60 секунд';

  @override
  String get couldNotLoadDocument => 'Не удалось загрузить документ';

  @override
  String get legalConfirmRead =>
      'Подтвердите, что прочитали и приняли обязательные документы.';

  @override
  String get employerRegistration => 'Регистрация работодателя';

  @override
  String get workerRegistration => 'Регистрация работника';

  @override
  String get language => 'Язык';

  @override
  String get newReminder => 'Новое напоминание';

  @override
  String get newEvent => 'Новое событие';

  @override
  String get registerWith => 'Регистрация через';

  @override
  String get signInWith => 'Вход через';

  @override
  String get companyMenu => 'Меню компании';

  @override
  String get workerMenu => 'Меню работника';

  @override
  String get cancelRequested => 'Запрошена отмена подписки';

  @override
  String get couldNotCancelSubscription => 'Не удалось отменить подписку';

  @override
  String get updating => 'Обновление…';

  @override
  String get current => 'Текущий';

  @override
  String get couldNotSaveAuth => 'Не удалось сохранить способ входа';

  @override
  String get notificationSaved => 'Настройка уведомлений сохранена';

  @override
  String get notificationSaveError =>
      'Не удалось сохранить настройку уведомлений';

  @override
  String get subscriptionDeleted => 'Подписка удалена';

  @override
  String get subscriptionsLoadError => 'Не удалось загрузить подписки';

  @override
  String get noSubscriptions => 'Пока нет подписок на вакансии';

  @override
  String get noIncomingAdmin => 'Пока нет входящих от администратора';

  @override
  String get noSentAdmin => 'Пока нет отправленных сообщений';

  @override
  String get noDeletedAdmin => 'Нет удалённых сообщений';

  @override
  String get adminInfoOnly => 'Информационное сообщение. Ответ недоступен.';

  @override
  String get replySent => 'Ответ отправлен';

  @override
  String get messageThreadMissing => 'Переписка не найдена';

  @override
  String get opened => 'Открыто';

  @override
  String get markUnread => 'Отметить непрочитанным';

  @override
  String get writeOrAttach => 'Напишите сообщение или прикрепите файл';

  @override
  String get attachmentsUploadError => 'Не удалось загрузить вложения';

  @override
  String get sending => 'Отправка…';

  @override
  String get markRead => 'Отметить прочитанным';

  @override
  String get removeImportant => 'Убрать отметку «Важное»';

  @override
  String get markImportant => 'Отметить как важное';

  @override
  String get checkTradeSpelling =>
      'Проверьте написание или попробуйте другую профессию';

  @override
  String get enterCityForDistance => 'Укажите город, чтобы задать расстояние.';

  @override
  String get cityRadius => 'Радиус от каждого выбранного города';

  @override
  String get anyStartDate => 'Любая дата начала';

  @override
  String get selectAddress => 'Выбрать адрес';

  @override
  String get confirmAvailability => 'Подтвердить доступность';

  @override
  String get availability => 'Доступность';

  @override
  String get confirmAvailabilityDate =>
      'Дата вашей доступности всё ещё актуальна?';

  @override
  String get stillAvailable => 'Вы всё ещё готовы к работе?';

  @override
  String get chooseAvailableDate => 'Выбрать дату доступности';

  @override
  String get later => 'Позже';

  @override
  String get workerReviews => 'Отзывы о работнике';

  @override
  String get highestRating => 'Сначала высокие оценки';

  @override
  String get lowestRating => 'Сначала низкие оценки';

  @override
  String get noReviews => 'Пока нет отзывов';

  @override
  String get editUnavailablePeriod => 'Изменить период недоступности';

  @override
  String get holiday => 'Отпуск';

  @override
  String get personal => 'Личные дела';

  @override
  String get externalWork => 'Другая работа';

  @override
  String get other => 'Другое';

  @override
  String get unavailableSaveError =>
      'Не удалось сохранить период недоступности.';

  @override
  String get unavailablePeriods => 'Периоды недоступности';

  @override
  String get couldNotDeletePeriod => 'Не удалось удалить период.';

  @override
  String get viewVacancyVariant => 'Открыть вакансию';

  @override
  String get offerRejectedVariant => 'Предложение отклонено';

  @override
  String get signInVariant => 'Войти';

  @override
  String get inReviewVariant => 'На рассмотрении';

  @override
  String get couldNotOpenChatVariant => 'Не удалось открыть чат';

  @override
  String get editJobVariant => 'Изменить вакансию';

  @override
  String get noSavedJobsVariant => 'Пока нет сохранённых вакансий.';

  @override
  String get offerReceived => 'Получено предложение';

  @override
  String get availabilityDateNeeded => 'Доступен с даты (нужно выбрать)';

  @override
  String get availabilityUnconfirmed => 'Доступность не подтверждена';

  @override
  String get unavailable => 'Недоступен';

  @override
  String busyUntil(String value) {
    return 'Занят до $value';
  }

  @override
  String unavailableUntil(String value) {
    return 'Недоступен до $value';
  }

  @override
  String get allDay => 'Весь день';

  @override
  String get calendarTitleDatesError => 'Введите название и проверьте даты.';

  @override
  String minutesBefore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'За $count минуты',
      many: 'За $count минут',
      few: 'За $count минуты',
      one: 'За $count минуту',
    );
    return '$_temp0';
  }

  @override
  String get noAlert => 'Без оповещения';

  @override
  String get atTime => 'В момент события';

  @override
  String get oneHourBefore => 'За 1 час';

  @override
  String get twoHoursBefore => 'За 2 часа';

  @override
  String get oneDayBefore => 'За 1 день';

  @override
  String get twoDaysBefore => 'За 2 дня';

  @override
  String get oneWeekBefore => 'За 1 неделю';

  @override
  String heard(String value) {
    return 'Распознано: $value';
  }

  @override
  String dictateField(String value) {
    return 'Продиктуйте: $value';
  }

  @override
  String get voiceIntroShort =>
      'Назовите профессию, место работы и когда вы можете начать.';

  @override
  String appliedOn(String value) {
    return 'Заявка от $value';
  }

  @override
  String latestUpdate(String value) {
    return 'Обновлено $value';
  }

  @override
  String stepOf(int step, int total) {
    return 'Шаг $step из $total';
  }

  @override
  String useProvider(String value) {
    return 'Продолжите с аккаунтом $value.';
  }

  @override
  String get biometricIntro =>
      'Используйте Face ID / Touch ID для входа в сохранённый сеанс STROYKA.';

  @override
  String get secureSessionIntro =>
      'Войдите через сохранённый сеанс Firebase. Если сеанс истёк, понадобится пароль.';

  @override
  String get newLabel => 'Новое';

  @override
  String get viewed => 'Просмотрено';

  @override
  String get vacancyFilled => 'Вакансия заполнена';

  @override
  String get vacancyClosed => 'Вакансия закрыта';

  @override
  String currentPreference(String value) {
    return 'Ваша настройка: $value';
  }

  @override
  String get voiceSignIn =>
      'Сеанс истёк. Войдите снова, чтобы использовать голосовой поиск.';

  @override
  String get voiceNotAvailable =>
      'Голосовой поиск недоступен для этого аккаунта.';

  @override
  String get recordingInvalid =>
      'Не удалось обработать запись. Запишите ещё раз.';

  @override
  String get voiceTryRephrase =>
      'Не удалось понять запрос. Попробуйте сказать иначе.';

  @override
  String get voiceTryInterpret =>
      'Не удалось понять запрос. Попробуйте сказать иначе.';

  @override
  String get voiceLimitLater =>
      'Лимит голосового поиска исчерпан. Попробуйте позже.';

  @override
  String get transcriptionUnavailable =>
      'Распознавание речи временно недоступно. Попробуйте позже.';

  @override
  String get interpretationUnavailable =>
      'Обработка поискового запроса временно недоступна. Попробуйте позже.';

  @override
  String get voiceConnection =>
      'Не удалось подключиться к голосовому поиску. Повторите попытку или воспользуйтесь обычным поиском.';

  @override
  String get microphoneBlocked =>
      'Доступ к микрофону заблокирован. Разрешите его в настройках.';

  @override
  String get allowVoiceMicrophone =>
      'Разрешите доступ к микрофону для голосового поиска.';

  @override
  String get voiceRecordingStartError =>
      'Не удалось начать запись. Повторите попытку или воспользуйтесь обычным поиском.';

  @override
  String get recordingTooShort =>
      'Запись слишком короткая. Удерживайте микрофон и попробуйте снова.';

  @override
  String get voiceNotUnderstood =>
      'Не удалось распознать речь. Удерживайте кнопку и попробуйте снова.';

  @override
  String get dictationPermission =>
      'Разрешите доступ к микрофону для диктовки.';

  @override
  String get recordStartTryAgain =>
      'Не удалось начать запись. Попробуйте снова.';

  @override
  String get dictationError =>
      'Не удалось распознать речь. Повторите или введите текст.';

  @override
  String get useFaceId => 'Войти с Face ID / Touch ID';

  @override
  String get enterSitePostcode => 'Введите почтовый индекс объекта.';

  @override
  String get enterStreet => 'Введите первую строку адреса.';

  @override
  String get enterCity => 'Введите город.';

  @override
  String get enterCountry => 'Введите страну.';

  @override
  String get selectExpectedStart => 'Выберите ожидаемую дату начала.';

  @override
  String get expectedNotPast =>
      'Ожидаемая дата начала не может быть в прошлом.';

  @override
  String get tourEmployerJobs =>
      'Здесь можно управлять своими вакансиями и просматривать вакансии других работодателей.';

  @override
  String get tourMap =>
      'Здесь можно посмотреть активные вакансии на карте Великобритании.';

  @override
  String get tourEmployerApplications =>
      'Здесь находятся заявки работников и бригад, переписка с кандидатами и предложения работы.';

  @override
  String get tourEmployerChat =>
      'Здесь можно общаться с работниками, бригадами и кандидатами.';

  @override
  String get tourEmployerProfile =>
      'Здесь находятся профиль компании, тариф, обращения в поддержку, сообщения администратора и настройки.';

  @override
  String get tourWorkerJobs =>
      'Здесь можно просматривать активные вакансии работодателей.';

  @override
  String get tourWorkerApplications =>
      'Здесь можно отслеживать заявки, предложения и изменения статуса.';

  @override
  String get tourWorkerChat =>
      'Здесь можно общаться с работодателями, бригадами и администрацией.';

  @override
  String get tourWorkerProfile =>
      'Здесь находятся профиль, бригады, фотографии, обращения в поддержку, сообщения администратора и настройки.';

  @override
  String get additionalPhonesLabel => 'Дополнительные телефоны';

  @override
  String get chooseRole => 'Выберите работника или работодателя.';

  @override
  String get enterYourCompany => 'Введите название компании.';

  @override
  String get enterProfession => 'Укажите профессию или специальность.';

  @override
  String get enterRequiredAddress =>
      'Укажите первую строку адреса, город и страну.';

  @override
  String get validUkPostcode =>
      'Введите действительный почтовый индекс Великобритании.';

  @override
  String get validPhoneNumber => 'Введите действительный номер телефона.';

  @override
  String get passwordOrProvider =>
      'Введите пароль из 6 или более символов или выберите способ входа.';

  @override
  String get fullUkPostcode =>
      'Введите полный почтовый индекс Великобритании, например SW1A 1AA.';

  @override
  String get invalidPostcodeHelp =>
      'Неверный почтовый индекс. Проверьте его или введите адрес вручную.';

  @override
  String get noAddressFound => 'Адрес не найден. Введите его вручную.';

  @override
  String get manualAddressSentence => 'Введите адрес вручную.';

  @override
  String memberCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count участника',
      many: '$count участников',
      few: '$count участника',
      one: '$count участник',
    );
    return '$_temp0';
  }

  @override
  String photosSelected(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Выбрано $count новых фото',
      many: 'Выбрано $count новых фото',
      few: 'Выбрано $count новых фото',
      one: 'Выбрано $count новое фото',
    );
    return '$_temp0';
  }

  @override
  String sendVerificationTo(String value) {
    return 'Отправить письмо для подтверждения на $value?';
  }

  @override
  String verificationSentTo(String value) {
    return 'Письмо для подтверждения отправлено на $value';
  }

  @override
  String sendSmsTo(String value) {
    return 'Отправить код подтверждения на $value?';
  }

  @override
  String get legalDocumentLanguage => 'Язык документа';

  @override
  String hoursPerWeekValue(String value) {
    return '$value ч в неделю';
  }

  @override
  String get expectedStart => 'Ожидаемое начало';

  @override
  String get applyFilters => 'Применить фильтры';

  @override
  String get availableLater => 'Доступен позже';

  @override
  String get currentStatus => 'Текущий статус';

  @override
  String get scheduledWork => 'Запланированная работа';

  @override
  String get fromLabel => 'С';

  @override
  String get toLabel => 'По';

  @override
  String get currentAuthMethod => 'Текущий способ входа';

  @override
  String matchingJobs(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count подходящей вакансии',
      many: '$count подходящих вакансий',
      few: '$count подходящие вакансии',
      one: '$count подходящая вакансия',
    );
    return '$_temp0';
  }

  @override
  String similarJobs(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Найдено $count похожей вакансии',
      many: 'Найдено $count похожих вакансий',
      few: 'Найдено $count похожие вакансии',
      one: 'Найдена $count похожая вакансия',
    );
    return 'Точных совпадений нет. $_temp0.';
  }

  @override
  String get newApplicationNotice => 'Получена новая заявка';

  @override
  String get acceptedNotice => 'Вашу заявку приняли';

  @override
  String get rejectedNotice => 'Заявка отклонена';

  @override
  String get matchingJobNotice => 'Новая подходящая вакансия';

  @override
  String get applicationStatusNotice => 'Статус заявки обновлён';

  @override
  String get newOfferNotice => 'Получено новое предложение';

  @override
  String get offerExpiryNotice => 'Напоминание о сроке предложения';

  @override
  String get workStartNotice => 'Напоминание о начале работы';

  @override
  String get jobStatusNotice => 'Статус вакансии обновлён';

  @override
  String get billingNotice => 'Обновление оплаты';

  @override
  String get complaintNotice => 'Обновление по жалобе';

  @override
  String get adminNotice => 'Сообщение администратора';

  @override
  String get packageNotice => 'Обновление по согласованию пакета';

  @override
  String get reviewRequestedNotice => 'Запрошен отзыв';

  @override
  String get reviewResponseNotice => 'Получен ответ на запрос отзыва';

  @override
  String get reviewUpdatedNotice => 'Запрос отзыва обновлён';

  @override
  String get newMessageNotice => 'Новое сообщение';

  @override
  String get tapToRead => 'Нажмите, чтобы прочитать';

  @override
  String get today => 'Сегодня';

  @override
  String get yesterday => 'Вчера';

  @override
  String get photo => 'Фото';

  @override
  String get video => 'Видео';

  @override
  String get link => 'Ссылка';

  @override
  String get nearest => 'Ближайшие';

  @override
  String get highestPay => 'С высокой оплатой';

  @override
  String get newest => 'Новые';

  @override
  String get filled => 'Заполнена';

  @override
  String get inNegotiation => 'На переговорах';
}
