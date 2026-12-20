"use strict";

const {SUCCESSFUL_PAYMENT_STATUSES, PENDING_PAYMENT_STATUSES} = require("./gocardless_state");
const {DAY, ms, dateKey, validDate, calendarMonth} = require("./service_billing_plans");
const FAILED = new Set(["failed", "cancelled", "charged_back", "customer_approval_denied"]);
const TERMINATED = new Set(["cancelled", "finished", "customer_approval_denied"]);
const INACTIVE = new Set(["paused"]);
const MANDATE_ENDED = new Set(["cancelled", "expired", "failed", "blocked", "consumed"]);
const PAID = (p) => SUCCESSFUL_PAYMENT_STATUSES.has(p.status);
const paymentDate = (p) => p.charge_date;
const paymentOrder = (a, b) => paymentDate(b).localeCompare(paymentDate(a)) ||
  String(b.created_at || "").localeCompare(String(a.created_at || ""));
const compatiblePayment = (payment, subscription, contract) =>
  payment.links?.subscription === subscription.id &&
  (!payment.links?.mandate || payment.links.mandate === subscription.links.mandate) &&
  payment.amount === contract.amountPence && payment.currency === contract.currency &&
  validDate(payment.charge_date);

function billState({bill, subscription, mandate, payments, now}) {
  const valid = payments.filter((p) => compatiblePayment(p, subscription, bill.contract)).sort(paymentOrder);
  const confirmed = valid.filter(PAID);
  const successful = confirmed[0];
  const latest = valid[0];
  const old = bill.coverage;
  const fallback = old && old.subscriptionId !== subscription.id && ms(old.endAt) > now ? old : null;
  const stop = TERMINATED.has(subscription.status) || MANDATE_ENDED.has(mandate.status);
  const upcoming = (subscription.upcoming_payments || []).filter((p) =>
    validDate(p.charge_date) && p.amount === bill.contract.amountPence &&
    p.charge_date >= dateKey(now)).map((p) => p.charge_date).sort();
  let coverage = fallback;
  const periods = confirmed.map((payment) => {
    const start = Date.parse(payment.charge_date);
    const next = [...new Set([...valid.map(paymentDate), ...upcoming])].sort()
      .find((date) => date > payment.charge_date);
    // Never enlarge one paid month to cover an arbitrary gap in the schedule.
    // Bacs dates may move by a few days around weekends and bank holidays.
    const monthly = Date.parse(calendarMonth(payment.charge_date));
    const end = next ? Math.min(Date.parse(next), monthly + 7 * DAY) : monthly;
    // Sandbox may confirm a payment before its scheduled charge date. Retain
    // the confirmed future period so access starts on that date, not on receipt.
    return {subscriptionId: subscription.id, paymentId: payment.id, contract: bill.contract, start, end};
  });
  coverage = periods.find((period) => period.start <= now && period.end > now) ||
    fallback || periods.filter((period) => period.start > now).at(-1) || null;
  if (latest && FAILED.has(latest.status) && latest.charge_date <= dateKey(now) &&
      (!successful || latest.charge_date >= successful.charge_date)) {
    if (coverage?.subscriptionId === subscription.id) coverage = null;
  }
  const coverageStart = coverage?.start ?? ms(coverage?.startAt);
  const coverageEnd = coverage?.end ?? ms(coverage?.endAt);
  const inForce = coverageStart <= now && coverageEnd > now;
  const scheduled = coverageStart > now && coverageEnd > coverageStart;
  const status = bill.suspended === true || INACTIVE.has(subscription.status) ? "suspended" :
    stop || bill.cancelRequested === true ? "cancelled" :
    latest && FAILED.has(latest.status) && !inForce ? "past_due" :
    inForce ? "active" : scheduled ? "pending" : successful ? "expired" : "pending";
  return {status, coverage: INACTIVE.has(subscription.status) ? null : coverage,
    stopped: stop, upcoming: stop || INACTIVE.has(subscription.status) ? null : upcoming[0] ?? null,
    history: valid.slice(0, 12).map((p) => ({date: p.charge_date, amountPence: p.amount,
      status: p.status, currency: p.currency})), unsettled: valid.some((p) =>
        p.charge_date >= dateKey(now) && (PENDING_PAYMENT_STATUSES.has(p.status) ||
          ["created", "pending_customer_approval"].includes(p.status)))};
}

module.exports = {billState, compatiblePayment, TERMINATED, MANDATE_ENDED};
