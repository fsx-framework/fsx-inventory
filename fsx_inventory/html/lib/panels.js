// SPDX-License-Identifier: Apache-2.0
// The two panels: the bag and the second panel beside it (the ground, a
// stash, a shop, a trunk or a glovebox). Pure and immutable: what a panel shows, where a drag
// may go, what a drop asks the server, the amount a drop carries, and
// which controls are enabled. A place is named by side ('bag' or
// 'panel') and slot; the server maps 'panel' to the container it opened.
//
//   bag   -> bag    move      (inventory.move)
//   bag   <-> panel transfer  (inventory.transfer), a stash or a pile
//   panel -> panel  transfer  inside the stash or the pile
//   bag   -> empty ground     drop (inventory.drop), a new pile
//   person -> bag   take      a search; the core puts it where it fits
//   shop  -> bag    buy       (shop.purchase); the core puts it where it fits
//   onto another item  swap   the server moves both, through an empty slot
// A shop buys nothing, and the empty ground holds nothing to pick up.

import { applyView, blankBox, emptyBag, firstEmptySlot, idleDrag, isPending, MAX_MOVE, modeOf, moveAmount, stackAt } from './grid.js';
import { boxMass } from './weights.js';

const KEY = /^[a-z][a-z0-9._-]{0,47}$/;
const MONEY = /^[1-9][0-9]{0,15}$/;
const CURRENCY = /^[A-Z]{3}$/;
const KINDS = new Set(['stash', 'shop', 'vehicle', 'person']);

/** @typedef {'bag'|'panel'} Side */
/** @typedef {{ side: Side, slot: number }} At */
/** @typedef {{ offerId: string, itemId: string, label: string, unitPrice: string, currency: string, maxQuantity: number, version: number }} Offer */
/** @typedef {{ kind: 'ground'|'stash'|'shop'|'vehicle'|'person', label: string, empty: boolean, droppable: boolean, offers: ReadonlyArray<Offer> }} PanelInfo */

const isCount = (n, min, max) => Number.isInteger(n) && n >= min && n <= max;

function offerOf(raw) {
  if (raw === null || typeof raw !== 'object') return null;
  const { offerId, itemId, unitPrice, currency, maxQuantity, version } = raw;
  if (!KEY.test(String(offerId)) || !KEY.test(String(itemId)) || !MONEY.test(String(unitPrice)) || !CURRENCY.test(String(currency))
    || !isCount(maxQuantity, 1, 100) || !isCount(version, 1, 2147483647)) return null;
  return Object.freeze({ offerId, itemId, label: typeof raw.label === 'string' ? raw.label : itemId, unitPrice, currency, maxQuantity, version });
}

/**
 * The second panel from the server: `{ info, box }`. `info` says what it
 * is; `box` is a container the grid draws. A shop's box holds one tile
 * per offer; the empty ground's box is blank slots that take a drop.
 * @returns {{ info: PanelInfo, box: import('./grid.js').Bag }}
 */
export function normalizePanel(raw, previous = emptyBag()) {
  const value = raw !== null && typeof raw === 'object' ? raw : {};
  const kind = KINDS.has(value.kind) ? value.kind : 'ground';
  const label = typeof value.label === 'string' && value.label.trim() ? value.label.trim().slice(0, 96) : (kind === 'ground' ? 'Ground' : 'Stash');
  if (kind === 'shop') {
    const offers = Object.freeze((Array.isArray(value.offers) ? value.offers : []).map(offerOf).filter(Boolean).slice(0, 64));
    const stacks = {};
    offers.forEach((o, i) => { stacks[i + 1] = Object.freeze({ slot: i + 1, itemId: o.itemId, label: o.label, quantity: 1 }); });
    const box = Object.freeze({
      ...blankBox(Math.max(5, offers.length)), version: 'shop', slotsUsed: offers.length, stacks: Object.freeze(stacks),
    });
    return { info: Object.freeze({ kind, label, empty: false, droppable: false, offers }), box };
  }
  const empty = kind === 'ground' && (value.empty === true || value.version === undefined);
  const droppable = kind === 'ground' && value.droppable !== false;
  const box = empty ? blankBox(value.slotLimit, value.massLimit) : applyView(previous.slotLimit ? previous : emptyBag(), value);
  return { info: Object.freeze({ kind, label, empty, droppable, offers: Object.freeze([]), inside: value.inside === true }), box };
}

/** The offer of a shop tile, or null. @param {PanelInfo} info */
export function offerAt(info, slot) {
  return info.kind === 'shop' ? info.offers[slot - 1] ?? null : null;
}

/** @typedef {{ bag: import('./grid.js').Bag, panel: import('./grid.js').Bag, info: PanelInfo }} Panels */

const boxOf = (state, side) => (side === 'bag' ? state.bag : state.panel);

/** Whether the slot at `at` waits for an answer. @param {Panels} state @param {At} at */
export function busy(state, at) {
  return isPending(boxOf(state, at.side), at.slot);
}

/**
 * What can be picked up at `at`: a stack, or a shop's offer as a stack.
 * @param {Panels} state
 */
export function pickable(state, at) {
  if (!at) return null;
  if (at.side === 'panel' && state.info.kind === 'shop') {
    const o = offerAt(state.info, at.slot);
    return o ? { slot: at.slot, itemId: o.itemId, label: o.label, quantity: o.maxQuantity } : null;
  }
  if (at.side === 'panel' && state.info.empty) return null;
  return stackAt(boxOf(state, at.side), at.slot);
}

/** Whether `source` can join `dest`: the same item, neither of them unique. */
export const joins = (source, dest) => dest.itemId === source.itemId && !dest.unique && !source.unique;

/**
 * Whether the whole stacks at `from` and `to` can change places: both move
 * in one go, and a free slot in a container that takes part lets the
 * server put one aside.
 */
function canSwap(state, from, source, dest) {
  if (source.quantity > MAX_MOVE || dest.quantity > MAX_MOVE) return false;
  return firstEmptySlot(boxOf(state, from.side)) !== null;
}

/**
 * Why `from` cannot be dropped on `to`, or null when it can. Mirrors the
 * core's rules so the page can say no early; the server decides. Onto
 * another item, only a `whole` stack goes, and the two change places.
 * @param {Panels} state
 * @param {At} from
 * @param {At} to
 */
export function dropProblem(state, from, to, whole = true) {
  if (state.bag.version === null) return 'NOT_READY';
  if (busy(state, from) || busy(state, to)) return 'BUSY';
  if (from.side === to.side && from.slot === to.slot) return 'SAME_SLOT';
  const toBox = boxOf(state, to.side);
  if (!isCount(to.slot, 1, toBox.slotLimit)) return 'LIMIT_EXCEEDED';
  const source = pickable(state, from);
  if (!source) return 'EMPTY_SLOT';
  const shop = state.info.kind === 'shop';
  if (shop && to.side === 'panel') return from.side === 'bag' ? 'NOT_FOR_SALE' : 'SAME_SLOT';
  if (shop && from.side === 'panel') return null; // a purchase: the core places it
  if (state.info.kind === 'person' && to.side === 'panel') return from.side === 'bag' ? 'NOT_THEIRS' : 'SAME_SLOT';
  if (state.info.kind === 'person' && from.side === 'panel') return null; // the core places it
  if (to.side === 'panel' && state.info.empty) return state.info.droppable ? null : 'CANT_DROP';
  const dest = stackAt(toBox, to.slot);
  if (!dest || joins(source, dest)) return null;
  if (!whole) return 'SLOT_TAKEN';
  return canSwap(state, from, source, dest) || (from.side !== to.side && canSwap(state, to, source, dest)) ? null : 'NO_SWAP_ROOM';
}

/**
 * How many units a drop carries: Ctrl one, Shift half, Alt asks (`picked`),
 * otherwise the amount typed in the control column, else the whole stack
 * (at most 100). From a shop the whole is one, never the offer's maximum.
 * @param {{ quantity: number }} source the stack, or the offer as a stack
 * @param {'all'|'half'|'one'|'pick'} mode
 * @param {number|null} amount the typed amount, or null for the whole
 */
export function quantityFor(source, mode, amount = null, picked = undefined, fromShop = false) {
  if (!source) return 0;
  if (mode === 'pick') return moveAmount(source, 'pick', picked);
  if (mode === 'one') return 1;
  if (mode === 'half') return moveAmount(source, 'half');
  const most = Math.min(source.quantity, MAX_MOVE);
  if (amount !== null) return Math.min(amount, most);
  return fromShop ? 1 : most;
}

/** How many more of `source` fit on `dest`, by the item's stack limit. */
const roomOn = (source, dest, items) => (items.get(source.itemId)?.stack ?? MAX_MOVE) - dest.quantity;

/** Whether `quantity` of `source` would make the other container too heavy. */
function tooHeavy(state, from, to, source, quantity, items) {
  const box = boxOf(state, to.side);
  const unit = items.get(source.itemId)?.mass;
  if (from.side === to.side || !unit || !box.massLimit) return false;
  const mass = to.side === 'bag' ? box.mass : boxMass(box, items);
  return mass !== null && mass + unit * quantity > box.massLimit;
}

/**
 * The request for dropping `quantity` units from `from` on `to`: `{ name,
 * data, step }`, the callback to post, its fields, and for a move the step
 * the page shows at once (lib/predict.js), or `{ error }`. Onto a stack of
 * the same item only as many go as fit.
 * @param {Panels} state
 * @param {ReadonlyMap<string, { mass: number|null, stack: number|null }>} items
 */
export function planDrop(state, from, to, wanted, items = new Map()) {
  const source = pickable(state, from);
  const problem = dropProblem(state, from, to, source !== null && wanted === source.quantity);
  if (problem) return { error: problem };
  if (!isCount(wanted, 1, Math.min(source.quantity, MAX_MOVE))) return { error: 'INVALID_ARGUMENT' };
  const { info } = state;
  if (info.kind === 'shop' && from.side === 'panel') {
    const o = offerAt(info, from.slot);
    return { name: 'buy', data: { offerId: o.offerId, offerVersion: o.version, quantity: wanted }, step: null };
  }
  if (info.kind === 'person' && from.side === 'panel') {
    const named = source.instanceId ? { instanceId: source.instanceId } : {};
    return { name: 'take', data: { slot: from.slot, itemId: source.itemId, quantity: wanted, ...named }, step: null };
  }
  if (info.inside && from.side === 'bag' && to.side === 'panel' && items.get(source.itemId)?.bag) return { error: 'BAG_IN_BAG' };
  const onGround = info.empty && to.side === 'panel';
  const dest = onGround ? null : stackAt(boxOf(state, to.side), to.slot);
  const own = source.instanceId ? { instanceId: source.instanceId } : {};
  if (dest && !joins(source, dest)) {
    return {
      name: 'swap',
      data: { from: from.side, fromSlot: from.slot, fromItem: source.itemId, to: to.side, toSlot: to.slot, toItem: dest.itemId },
      step: { from, to, itemId: source.itemId, toItem: dest.itemId, quantity: source.quantity },
    };
  }
  const quantity = dest ? Math.min(wanted, roomOn(source, dest, items)) : wanted;
  if (quantity < 1) return { error: 'STACK_FULL' };
  if (tooHeavy(state, from, to, source, quantity, items)) return { error: 'TOO_HEAVY' };
  const step = { from, to, itemId: source.itemId, quantity };
  const what = { itemId: source.itemId, quantity, ...own };
  if (from.side === 'bag' && to.side === 'bag') return { name: 'move', data: { fromSlot: from.slot, toSlot: to.slot, ...what }, step };
  if (onGround) return { name: 'drop', data: { fromSlot: from.slot, ...what }, step: { ...step, to: { side: 'panel', slot: 1 } } };
  return { name: 'transfer', data: { from: from.side, fromSlot: from.slot, to: to.side, toSlot: to.slot, ...what }, step };
}

/**
 * Where a quick move of `at` goes: the other panel, onto a stack of the
 * same item with room for all of it, else the first free slot, else the
 * same item's stack with the most room (as much as fits). `{ to, quantity
 * }` or `{ error }`. A shop is bought from by dragging only.
 * @param {Panels} state
 * @param {ReadonlyMap<string, { stack: number|null }>} items
 */
export function quickMove(state, at, items, half = false) {
  if (busy(state, at)) return { error: 'BUSY' };
  const source = pickable(state, at);
  if (!source) return { error: 'EMPTY_SLOT' };
  if (state.info.kind === 'shop') return { error: at.side === 'bag' ? 'NOT_FOR_SALE' : 'DRAG_TO_BUY' };
  if (state.info.kind === 'person' && at.side === 'bag') return { error: 'NOT_THEIRS' };
  const quantity = moveAmount(source, half ? 'half' : 'all');
  const side = at.side === 'bag' ? 'panel' : 'bag';
  if (side === 'panel' && state.info.empty) {
    return state.info.droppable ? { to: { side, slot: 1 }, quantity } : { error: 'CANT_DROP' };
  }
  const box = boxOf(state, side);
  const limit = items.get(source.itemId)?.stack ?? MAX_MOVE;
  let best = null;
  for (const stack of Object.values(box.stacks)) {
    const room = joins(source, stack) ? limit - stack.quantity : 0;
    if (room > 0 && (best === null || room > best.room)) best = { slot: stack.slot, room };
  }
  if (best && best.room >= quantity) return { to: { side, slot: best.slot }, quantity };
  const free = firstEmptySlot(box);
  if (free !== null) return { to: { side, slot: free }, quantity };
  return best ? { to: { side, slot: best.slot }, quantity: best.room } : { error: 'NO_ROOM' };
}

// ------------------------------------------------------------ dragging

/** @typedef {{ phase: 'idle' } | { phase: 'press'|'drag'|'picked', from: At, mode: string, click: string, x: number, y: number }} Drag */

const same = (a, b) => a !== null && b !== null && a.side === b.side && a.slot === b.slot;

/** What a click without a drag does: Ctrl moves it across, Alt uses it. */
function clickOf(mods) {
  if (mods.ctrl) return mods.shift ? 'quick-half' : 'quick';
  return mods.alt ? 'use' : 'select';
}

/**
 * The pointer goes down on `at`: the start of a drag, or of a click. A
 * stack the keyboard had picked up goes back.
 * @param {Drag} drag
 * @param {Panels} state
 */
export function pressAt(drag, state, at, point = { x: 0, y: 0 }, mods = {}) {
  if (!pickable(state, at) || busy(state, at)) return { drag: idleDrag(), action: null };
  return { drag: Object.freeze({ phase: 'press', from: at, mode: modeOf(mods), click: clickOf(mods), x: point.x, y: point.y }), action: null };
}

/**
 * The pointer goes up over `at` (null outside both grids). A drag drops
 * there; a press without movement is a click: it never carries the stack
 * along, so a later click elsewhere moves nothing.
 * @param {Drag} drag
 */
export function releaseAt(drag, at) {
  if (drag.phase === 'drag') {
    const action = at && !same(at, drag.from) ? { type: 'drop', from: drag.from, to: at, mode: drag.mode } : { type: 'cancel' };
    return { drag: idleDrag(), action };
  }
  if (drag.phase === 'press') return { drag: idleDrag(), action: { type: drag.click, at: drag.from } };
  return { drag, action: null };
}

/**
 * Enter on a focused tile: picks the stack up, and Enter on another tile
 * puts it there (on the same one, back). With Ctrl or Alt it does what
 * the click does.
 * @param {Drag} drag
 * @param {Panels} state
 */
export function enterAt(drag, state, at, mods = {}) {
  if (drag.phase === 'picked') {
    if (same(at, drag.from)) return { drag: idleDrag(), action: { type: 'cancel' } };
    return { drag: idleDrag(), action: { type: 'drop', from: drag.from, to: at, mode: drag.mode } };
  }
  const step = pressAt(drag, state, at, undefined, mods);
  if (step.drag.phase !== 'press') return step;
  if (step.drag.click !== 'select') return releaseAt(step.drag, at);
  return { drag: Object.freeze({ ...step.drag, phase: 'picked' }), action: { type: 'pick', at } };
}

/**
 * Tile state of `slot` on `side`: `pending` while the server decides; the
 * source of a drag is `picked` and a tile picked up with Enter is `held`;
 * the tile under the pointer is `target` or `invalid`; else empty or none.
 * @param {Panels} state
 */
export function tileState(state, side, slot, drag, hover) {
  const box = boxOf(state, side);
  if (isPending(box, slot)) return 'pending';
  const at = { side, slot };
  const rest = pickable(state, at) ? null : 'empty';
  if (drag.phase === 'idle' || drag.phase === 'press') return rest;
  if (same(at, drag.from)) return drag.phase === 'drag' ? 'picked' : 'held';
  if (same(at, hover)) return dropProblem(state, drag.from, at, drag.mode === 'all') ? 'invalid' : 'target';
  return rest;
}

// ------------------------------------------------------------ controls

/**
 * The amount typed in the control column: an integer 1 to 100, or null
 * for "the whole stack" (empty, 0 or anything else).
 */
export function parseAmount(text) {
  const raw = String(text ?? '').trim();
  if (!/^[0-9]{1,6}$/.test(raw)) return null;
  const n = Number.parseInt(raw, 10);
  return n === 0 ? null : Math.min(n, MAX_MOVE);
}

/**
 * Whether Use and Give can act on the selected bag stack, and why not:
 * `{ use: { enabled, reason }, give: { enabled, reason }, stack }`.
 * `items` maps an item ID to its catalog entry (`usable`); `using` is an
 * item in use.
 * @param {Panels} state
 * @param {At|null} selected
 */
export function controlState(state, selected, items, using = false) {
  const stack = selected && selected.side === 'bag' ? stackAt(state.bag, selected.slot) : null;
  const off = (reason) => ({ enabled: false, reason });
  if (!stack) return { use: off('NOTHING_SELECTED'), give: off('NOTHING_SELECTED'), stack: null };
  const usable = items.get(stack.itemId)?.usable === true;
  const pending = busy(state, selected);
  return {
    use: pending || using ? off('BUSY') : usable ? { enabled: true, reason: null } : off('NOT_USABLE'),
    give: pending ? off('BUSY') : { enabled: true, reason: null },
    stack,
  };
}
