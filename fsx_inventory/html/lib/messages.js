// SPDX-License-Identifier: Apache-2.0
// What the page says. The server sends codes and plain fields only; the
// words are here, so no raw server error ever reaches the screen.

const TEXT = Object.freeze({
  PENDING: 'Waiting for the server to confirm\u2026',
  BUSY: 'Wait for your last action to finish.',
  RATE_LIMITED: 'Slow down a little.',
  STALE_VIEW: 'That changed. This is the latest.',
  STATE_CHANGED: 'That changed. This is the latest.',
  SLOT_TAKEN: 'Another item is in that slot. Only a whole stack can change places.',
  NO_SWAP_ROOM: 'They cannot change places: keep one slot free.',
  NO_ROOM: 'There is no free slot on the other side.',
  NO_SORT_ROOM: 'Keep one slot free to sort.',
  NOTHING_TO_MOVE: 'There is nothing to move.',
  NOTHING_ALIKE: 'Store moves items that are already in there. You carry none of them.',
  LOCKED_SLOT: 'That slot is locked. Right-click it to unlock it.',
  DRAG_TO_BUY: 'Drag it into your bag to buy it.',
  NO_CAPACITY: 'There is no room for that many.',
  TOO_HEAVY: 'That is too heavy to fit.',
  STACK_FULL: 'That stack is full.',
  OUT_OF_STOCK: 'There are not that many.',
  LIMIT_EXCEEDED: 'That slot is out of range.',
  SAME_SLOT: 'Drop it on another slot.',
  EMPTY_SLOT: 'That slot is empty.',
  SINGLE_ITEM: 'There is only one to move.',
  NO_EMPTY_SLOT: 'Your bag has no empty slot for the other part.',
  CANCELLED: 'It was not done.',
  NOT_READY: 'Your bag is loading. Try again in a moment.',
  OVERLOADED: 'The server is busy. Try again.',
  UNAVAILABLE: 'The server is busy. Try again.',
  DEADLINE_EXCEEDED: 'The server is busy. Try again.',
  INVALID_ARGUMENT: 'That is not possible.',
  NUI_FAILED: 'That could not be sent.',
  TOO_FAR: 'You are too far away.',
  NO_POSITION: 'Your position is not known yet. Try again.',
  NOT_A_CONTAINER: 'Nothing is there to put it in.',
  NOT_A_SHOP: 'The shop is closed.',
  NOT_FOR_SALE: 'This shop buys nothing.',
  CANT_DROP: 'Items cannot be left on the ground here.',
  UNSUPPORTED: 'That is not possible on this server.',
  VEHICLE_LOCKED: 'The vehicle is locked. Unlock it to open the trunk.',
  NO_VEHICLE_KEY: 'You have no key to this vehicle.',
  CONTAINER_CLOSED: 'That pile is gone.',
  POLICY_DENIED: 'You may not open that.',
  FORBIDDEN: 'That is not open to you here.',
  NOBODY_NEAR: 'Nobody is close enough to take it.',
  RECIPIENT_UNAVAILABLE: 'They cannot take it right now.',
  GIVE_UNAVAILABLE: 'Giving is not set up on this server.',
  EXPIRED: 'That took too long. Try again.',
  NOT_USABLE: 'That cannot be used.',
  DEAD: 'Not while you are down.',
  TOO_SOON: 'That was too quick. Try again.',
  TIMEOUT: 'That took too long.',
  OFFER_CHANGED: 'The price changed.',
  INSUFFICIENT_FUNDS: 'You cannot afford that.',
  REFUSED: 'That is not allowed here.',
  BAG_IN_BAG: 'A bag does not fit into another bag.',
  NOT_THEIRS: 'You can only take from them. Use Give to hand something over.',
  NOT_YIELDING: 'They must have their hands up or be down.',
  NOBODY_HERE: 'Nobody is close enough to search.',
  UNKNOWN_PLACE: 'There is nothing to open here.',
});

/** @typedef {{ label?: (itemId: string) => string, money?: (minor: string, currency: string) => string }} Words */

const codeOf = (v) => (typeof v === 'string' && /^[A-Z_]{1,40}$/.test(v) ? v : 'UNKNOWN');
const plain = (v, max = 64) => (typeof v === 'string' ? v.replace(/[\u0000-\u001f\u007f-\u009f\u2028-\u202e\u2066-\u2069]/g, ' ').trim().slice(0, max) : '');
const count = (n) => (Number.isInteger(n) && n > 0 ? n : 1);

function itemName(fields, words) {
  return plain(fields.label) || (fields.itemId && words.label ? words.label(fields.itemId) : '') || 'it';
}

/**
 * `{ text, tone }` for a request's answer `{ ok, code?, pending?, kind?,
 * ... }`: tone `ok` (nothing to show), `success`, `wait` or `error`. An
 * unknown code is named, as plain text, so it can be reported.
 * @param {Words} words
 */
export function resultText(result, words = {}) {
  if (!result || typeof result !== 'object') return { text: '', tone: 'ok' };
  if (result.pending) return { text: TEXT.PENDING, tone: 'wait' };
  if (result.ok) {
    if (result.code === 'GIVEN') {
      const who = plain(result.name) || 'them';
      return { text: `You gave ${count(result.quantity)} ${itemName(result, words)} to ${who}.`, tone: 'success' };
    }
    if (result.code === 'BOUGHT') {
      const price = result.total && result.currency && words.money ? ` for ${words.money(result.total, result.currency)}` : '';
      return { text: `Bought ${count(result.quantity)} ${itemName(result, words)}${price}.`, tone: 'success' };
    }
    return { text: result.kind === 'drop' ? 'Left on the ground.' : 'Moved.', tone: 'ok' };
  }
  const code = codeOf(result.code);
  return { text: TEXT[code] ?? `That was not done (${code}).`, tone: 'error' };
}

/**
 * `{ text, tone }` for a notice the server sends whether the page is open
 * or not: `{ code, label?, itemId?, quantity?, name? }`.
 * @param {Words} words
 */
export function noticeText(notice, words = {}) {
  if (!notice || typeof notice !== 'object') return { text: '', tone: 'ok' };
  const code = codeOf(notice.code);
  const place = plain(notice.label);
  switch (code) {
    case 'RECEIVED': {
      const from = plain(notice.name);
      const what = `${count(notice.quantity)} ${itemName(notice, words)}`;
      return { text: from ? `${from} gave you ${what}.` : `You received ${what}.`, tone: 'success' };
    }
    case 'TAKEN': {
      const by = plain(notice.name) || 'Someone';
      return { text: `${by} took ${count(notice.quantity)} ${itemName(notice, words)} from you.`, tone: 'warning' };
    }
    case 'SEARCHED': return { text: 'Someone is searching you.', tone: 'warning' };
    case 'TOO_FAR': return { text: place ? `You are too far from the ${place}.` : TEXT.TOO_FAR, tone: 'error' };
    case 'LEFT': return { text: place ? `You moved away from the ${place}.` : 'You moved away.', tone: 'warning' };
    case 'POLICY_DENIED': return { text: place ? `You may not open the ${place}.` : TEXT.POLICY_DENIED, tone: 'error' };
    case 'FORBIDDEN': return { text: place ? `The ${place} is not open to you here.` : TEXT.FORBIDDEN, tone: 'error' };
    case 'NOT_USABLE': return { text: `${itemName(notice, words)} cannot be used.`.replace(/^it /, 'That '), tone: 'error' };
    default: return { text: TEXT[code] ?? `That was not done (${code}).`, tone: 'error' };
  }
}
