// SPDX-License-Identifier: Apache-2.0
// Money for the shop panel. The core sends amounts as decimal strings in
// minor units; the page shows them with the currency's digits
// and symbol from Config.currencies. Pure: BigInt arithmetic, no floats.

const DECIMAL = /^(0|[1-9][0-9]{0,17})$/;
const CURRENCY = /^[A-Z]{3}$/;

/** `{ digits, symbol }` for a currency: Config.currencies, else 2 digits. */
export function currencyOf(currency, currencies = {}) {
  const spec = currencies && typeof currencies === 'object' ? currencies[currency] : null;
  const digits = Number.isInteger(spec?.digits) && spec.digits >= 0 && spec.digits <= 4 ? spec.digits : 2;
  const symbol = typeof spec?.symbol === 'string' && spec.symbol.length <= 4 ? spec.symbol : '';
  return { digits, symbol };
}

function group(whole) {
  return whole.replace(/\B(?=(\d{3})+(?!\d))/g, ',');
}

/**
 * `minor` units of `currency` as text: "$1.25", "$1,250.00", or
 * "12.50 EUR" without a symbol. A malformed amount is "?".
 * @param {string|number|bigint} minor
 * @param {string} currency
 */
export function formatMoney(minor, currency, currencies = {}) {
  const raw = typeof minor === 'bigint' ? minor.toString() : String(minor ?? '');
  if (!DECIMAL.test(raw) || !CURRENCY.test(String(currency))) return '?';
  const { digits, symbol } = currencyOf(currency, currencies);
  const padded = raw.padStart(digits + 1, '0');
  const whole = group(padded.slice(0, padded.length - digits));
  const text = digits ? `${whole}.${padded.slice(padded.length - digits)}` : whole;
  return symbol ? `${symbol}${text}` : `${text} ${currency}`;
}

/** The total of `quantity` units at `unitPrice` minor units, as a decimal string, or null. */
export function totalOf(unitPrice, quantity) {
  if (!DECIMAL.test(String(unitPrice)) || !Number.isInteger(quantity) || quantity < 0 || quantity > 100) return null;
  return (BigInt(unitPrice) * BigInt(quantity)).toString();
}
