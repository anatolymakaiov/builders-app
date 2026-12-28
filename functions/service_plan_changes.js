"use strict";

const {DAY, ms, dateKey, validAmount} = require("./service_billing_plans");

// Quotes are recalculated under the owner lease, never trusted from the client.
function quote(bill, contract, time, boundary) {
  const paid = bill.coverage;
  const trial = bill.grant?.sandbox && !paid;
  if (!paid && !trial) return null;
  const previous = trial ? bill.grant.contract : bill.upgrade?.paymentId === paid.paymentId ? bill.upgrade.contract : paid.contract;
  const scheduled = bill.contract.id !== previous.id || bill.contract.version !== previous.version;
  const undo = scheduled && previous.id === contract.id;
  if (bill.contract.id === contract.id || (!scheduled && previous.id === contract.id)) return null;
  const target = undo ? previous : contract;
  const delta = target.amountPence - previous.amountPence;
  const upgrade = !undo && delta > 0;
  const day = Date.parse(dateKey(time));
  const period = trial ? null : ms(paid.endAt) - ms(paid.startAt);
  if (!trial && (!(period > 0) || ms(paid.startAt) > time || ms(paid.endAt) <= time)) return null;
  const remaining = trial ? 0 : Math.min(period, ms(paid.endAt) - day);
  const amount = upgrade && !trial ? Math.round(delta * remaining / period) : 0;
  if (amount > 0 && !validAmount(amount)) return null;
  return {action: undo ? "undo" : upgrade ? "upgrade" : "downgrade",
    amount, date: dateKey(day), boundary, trial: !!trial, contract: target,
    current: previous.id, expected: bill.subscriptionId};
}

module.exports = {quote};
