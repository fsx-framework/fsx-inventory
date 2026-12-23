// SPDX-License-Identifier: Apache-2.0
// Container and drag state for the inventory page. Pure and immutable: no
// DOM, every function returns new state. A container is the bag or the
// second panel's stash or drop; both have the same shape. Moves on their way
// are drawn on top of it by lib/predict.js; `pending` names the slots that
// wait for an answer (a gift, a purchase, a move that takes long).

export const MAX_SLOTS = 64; // the core's limit
export const MAX_MOVE = 100; // units per move, the core's limit
const KEY = /^[a-z][a-z0-9._-]{0,47}$/;
// A container version; a per-character stash not created yet is "0".
const VERSION = /^(0|[1-9][0-9]{0,19})$/;
const SERIAL = /^[A-Za-z0-9._#-]{1,48}$/;

/** @typedef {{ slot: number, itemId: string, label: string, quantity: number, unique?: boolean, instanceId?: string,
 *   serial?: string, ammo?: number, condition?: number, attachments?: ReadonlyArray<string>, details?: ReadonlyArray<[string, string]> }} Stack */
/**
 * @typedef {{ version: string|null, slotLimit: number, slotsUsed: number, mass: number, massLimit: number,
 *   stacks: Readonly<Record<number, Stack>>, pending: ReadonlyArray<number>|null }} Bag
 */
const isCount = (n, min, max) => Number.isInteger(n) && n >= min && n <= max;

/** @returns {Bag} */
export function emptyBag() {
  return Object.freeze({ version: null, slotLimit: 0, slotsUsed: 0, mass: 0, massLimit: 0, stacks: Object.freeze({}), pending: null });
}

/**
 * A container with no version yet and `slotLimit` empty slots: the empty
 * ground, which takes a drop but holds nothing.
 * @returns {Bag}
 */
export function blankBox(slotLimit, massLimit = 0) {
  const limit = isCount(slotLimit, 1, MAX_SLOTS) ? slotLimit : 20;
  return Object.freeze({ ...emptyBag(), slotLimit: limit, massLimit: isCount(massLimit, 1, 1e9) ? massLimit : 0 });
}

const MAX_DETAILS = 6;

/**
 * The tooltip rows of a unique stack (a weapon's serial, ammo and
 * condition), `[[label, value], ...]` of short strings, or null.
 */
export function normalizeDetails(raw) {
  if (!Array.isArray(raw)) return null;
  const rows = raw
    .filter((r) => Array.isArray(r) && typeof r[0] === 'string' && typeof r[1] === 'string')
    .slice(0, MAX_DETAILS)
    .map((r) => Object.freeze([r[0].slice(0, 48), r[1].slice(0, 48)]));
  return rows.length ? Object.freeze(rows) : null;
}

/** A stack from the server, or null if it is not one the page can show. */
export function normalizeStack(raw, slotLimit) {
  if (raw === null || typeof raw !== 'object') return null;
  const { slot, itemId, label, quantity } = raw;
  if (!isCount(slot, 1, slotLimit) || typeof itemId !== 'string' || !KEY.test(itemId) || !isCount(quantity, 1, 1e9)) return null;
  const stack = { slot, itemId, label: typeof label === 'string' ? label : itemId, quantity };
  const details = normalizeDetails(raw.details);
  if (details) stack.details = details;
  if (typeof raw.instanceId === 'string' && raw.instanceId.length <= 64) {
    stack.unique = true;
    stack.instanceId = raw.instanceId;
  }
  if (typeof raw.serial === 'string' && SERIAL.test(raw.serial)) stack.serial = raw.serial;
  if (isCount(raw.ammo, 0, 9999)) stack.ammo = raw.ammo;
  if (isCount(raw.condition, 0, 100)) stack.condition = raw.condition;
  const attachments = (Array.isArray(raw.attachments) ? raw.attachments : []).filter((id) => typeof id === 'string' && KEY.test(id)).slice(0, MAX_DETAILS);
  if (attachments.length) stack.attachments = Object.freeze(attachments);
  return Object.freeze(stack);
}

function summaryOf(raw, fallback) {
  const pick = (key, min, max) => (isCount(raw?.[key], min, max) ? raw[key] : fallback[key]);
  return {
    slotLimit: pick('slotLimit', 1, MAX_SLOTS),
    slotsUsed: pick('slotsUsed', 0, MAX_SLOTS),
    mass: pick('mass', 0, 1e9),
    massLimit: pick('massLimit', 1, 1e9),
  };
}

/**
 * Replace the bag with a whole view `{ version, slotLimit, slotsUsed, mass,
 * massLimit, items }`. A malformed view leaves the bag as it was.
 * @param {Bag} bag
 * @returns {Bag}
 */
export function applyView(bag, view) {
  if (view === null || typeof view !== 'object' || !VERSION.test(String(view.version)) || !isCount(view.slotLimit, 1, MAX_SLOTS)) return bag;
  const summary = summaryOf(view, { slotLimit: view.slotLimit, slotsUsed: 0, mass: 0, massLimit: 1 });
  const stacks = {};
  for (const raw of Array.isArray(view.items) ? view.items : []) {
    const stack = normalizeStack(raw, summary.slotLimit);
    if (stack) stacks[stack.slot] = stack;
  }
  return Object.freeze({ ...summary, version: view.version, stacks: Object.freeze(stacks), pending: null });
}

/**
 * Apply a delta `{ version, summary?, slots: [stack | { slot }] }` to a bag
 * that already has a view. A slot without an item is now empty.
 * @param {Bag} bag
 * @returns {Bag}
 */
export function applyDelta(bag, delta) {
  if (bag.version === null || delta === null || typeof delta !== 'object' || !VERSION.test(String(delta.version))) return bag;
  const summary = delta.summary ? summaryOf(delta.summary, bag) : summaryOf(bag, bag);
  if (summary.slotLimit !== bag.slotLimit) return bag; // the server sends a whole view for that
  const stacks = { ...bag.stacks };
  for (const raw of Array.isArray(delta.slots) ? delta.slots : []) {
    if (!isCount(raw?.slot, 1, bag.slotLimit)) continue;
    const stack = raw.itemId === undefined ? null : normalizeStack(raw, bag.slotLimit);
    if (stack) stacks[stack.slot] = stack;
    else delete stacks[raw.slot];
  }
  return Object.freeze({ ...bag, ...summary, version: delta.version, stacks: Object.freeze(stacks) });
}

/** Whether `slot` waits for an answer. @param {Bag} bag */
export function isPending(bag, slot) {
  return bag.pending !== null && bag.pending.includes(slot);
}

/** @param {Bag} bag @returns {Stack|null} */
export function stackAt(bag, slot) {
  return bag.stacks[slot] ?? null;
}

export const HOTBAR = 5; // slots 1-5 carry hotbar numbers

/** The hotbar number of a slot (1-5), or null. */
export function hotkeyOf(slot) {
  return isCount(slot, 1, HOTBAR) ? slot : null;
}

/** The lowest empty slot other than `except`, or null when the bag is full. @param {Bag} bag */
export function firstEmptySlot(bag, except = null) {
  for (let slot = 1; slot <= bag.slotLimit; slot += 1) {
    if (slot !== except && !bag.stacks[slot]) return slot;
  }
  return null;
}

/**
 * One cell per slot up to the slot limit, in order:
 * `{ slot, stack, pending }`.
 * @param {Bag} bag
 */
export function cells(bag) {
  return Array.from({ length: bag.slotLimit }, (_, i) => {
    const slot = i + 1;
    return { slot, stack: stackAt(bag, slot), pending: isPending(bag, slot) };
  });
}

/**
 * Why `from` cannot be dropped on `to`, or null when it can. Mirrors the
 * core's rules so the page can say no early; the server decides.
 * @param {Bag} bag
 */
export function dropProblem(bag, from, to) {
  if (bag.version === null) return 'NOT_READY';
  if (isPending(bag, from) || isPending(bag, to)) return 'BUSY';
  if (from === to) return 'SAME_SLOT';
  if (!isCount(to, 1, bag.slotLimit) || !isCount(from, 1, bag.slotLimit)) return 'LIMIT_EXCEEDED';
  const source = stackAt(bag, from);
  if (!source) return 'EMPTY_SLOT';
  const dest = stackAt(bag, to);
  if (dest && dest.itemId !== source.itemId) return 'SLOT_TAKEN';
  return null;
}

/**
 * How many units a drop moves: `all` (the stack, at most 100), `half`
 * (at least 1), `one`, or `pick` (the picked amount, clamped).
 * @param {Stack} stack
 * @param {'all'|'half'|'one'|'pick'} mode
 */
export function moveAmount(stack, mode, picked) {
  if (!stack) return 0;
  const most = Math.min(stack.quantity, MAX_MOVE);
  if (mode === 'one') return 1;
  if (mode === 'half') return Math.max(1, Math.min(most, Math.floor(stack.quantity / 2)));
  if (mode === 'pick') {
    const n = Math.trunc(Number(picked));
    return Number.isFinite(n) ? Math.max(1, Math.min(most, n)) : 0;
  }
  return most;
}

/** `bag` with `slots` waiting for an answer; none clears them. @param {Bag} bag */
export function markSlots(bag, slots) {
  const list = [...new Set(slots.filter((s) => isCount(s, 1, MAX_SLOTS)))];
  if (!list.length && bag.pending === null) return bag;
  return Object.freeze({ ...bag, pending: list.length ? Object.freeze(list) : null });
}

// ------------------------------------------------------------ dragging

export function idleDrag() {
  return Object.freeze({ phase: 'idle' });
}

/** Alt asks for an amount, Ctrl moves one, Shift half, otherwise the stack. */
export function modeOf(mods) {
  if (mods && mods.alt) return 'pick';
  if (mods && mods.ctrl) return 'one';
  if (mods && mods.shift) return 'half';
  return 'all';
}

/** The pointer moves: a press becomes a drag past `threshold` pixels. @param {Drag} drag */
export function movePointer(drag, point, threshold = 6) {
  if (drag.phase === 'press') {
    const far = Math.hypot(point.x - drag.x, point.y - drag.y) > threshold;
    return far ? Object.freeze({ ...drag, phase: 'drag', x: point.x, y: point.y }) : drag;
  }
  if (drag.phase === 'drag') return Object.freeze({ ...drag, x: point.x, y: point.y });
  return drag;
}

/** The slot a keyboard arrow moves to from `slot` in a grid of `cols`. */
export function arrowSlot(slot, key, cols, slotLimit) {
  const step = { ArrowLeft: -1, ArrowRight: 1, ArrowUp: -cols, ArrowDown: cols }[key];
  if (step === undefined) return slot;
  const next = slot + step;
  return next >= 1 && next <= slotLimit ? next : slot;
}
