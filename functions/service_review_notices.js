"use strict";

const templates = {
  received: ["New review: publish or decline", "Новый отзыв: опубликуйте или отклоните",
    "Новий відгук: опублікуйте або відхиліть", "Nowa opinia: opublikuj lub odrzuć"],
  submitted: ["Service review submitted", "Отзыв об услуге отправлен", "Відгук про послугу надіслано", "Przesłano opinię o usłudze"],
  published: ["Service review published", "Отзыв об услуге опубликован", "Відгук про послугу опубліковано", "Opublikowano opinię o usłudze"],
  rejected: ["Service review not approved", "Отзыв об услуге не одобрен", "Відгук про послугу не схвалено", "Nie zatwierdzono opinii o usłudze"],
  removed: ["Service review removed", "Отзыв об услуге снят с публикации", "Відгук про послугу знято з публікації", "Usunięto opinię o usłudze"],
  clarification: ["Clarification requested for a service review", "По отзыву об услуге запрошено уточнение", "Запитано уточнення щодо відгуку", "Poproszono o wyjaśnienie opinii"],
  response_submitted: ["Provider response submitted", "Ответ поставщика отправлен", "Відповідь постачальника надіслано", "Przesłano odpowiedź usługodawcy"],
  response_published: ["Provider response published", "Ответ поставщика опубликован", "Відповідь постачальника опубліковано", "Opublikowano odpowiedź usługodawcy"],
  response_rejected: ["Provider response not approved", "Ответ поставщика не одобрен", "Відповідь постачальника не схвалено", "Nie zatwierdzono odpowiedzi usługodawcy"],
  response_removed: ["Provider response removed", "Ответ поставщика снят с публикации", "Відповідь постачальника знято з публікації", "Usunięto odpowiedź usługodawcy"],
  response_clarification: ["Clarification requested for a provider response", "Запрошено уточнение ответа поставщика", "Запитано уточнення відповіді постачальника", "Poproszono o wyjaśnienie odpowiedzi usługodawcy"],
  reported: ["Service review report received", "Жалоба на отзыв получена", "Скаргу на відгук отримано", "Otrzymano zgłoszenie opinii"],
};

function reviewNotice(event, providerId, reviewId, recipient) {
  const locale = String(recipient?.settings?.language || recipient?.language || "en").split(/[-_]/)[0];
  const index = Math.max(0, ["en", "ru", "uk", "pl"].indexOf(locale));
  return {type: "service_review_" + event, title: templates[event][index], body: "STROYKA Services",
    targetType: "service_review", targetId: reviewId, serviceProviderId: providerId};
}

module.exports = {reviewNotice};
