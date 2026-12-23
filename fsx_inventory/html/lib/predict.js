// SPDX-License-Identifier: Apache-2.0
// Moves that show at once. The page keeps what the server confirmed (the
// base) and the moves on their way (the queue). What the player sees is the
// base with the queue replayed on it. An answer takes its move out of the
// queue: a saved one is in the base by then, a refused one just disappears
// and takes what waited behind it along. Pure and immutable.

import { applyDelta, blankBox, stackAt } from './grid.js';
import { joins, normalizePanel } from './panels.js';

/** @typedef {{ side: 'bag'|'panel', slot: number }} At */
/** @typedef {{ seq: number, name: 'move'|'transfer'|'swap'|'drop', from: At, to: At, itemId: string,
 *   toItem?: string, quantity: number, panel: string, at: number }} Step */

/** What names a second panel while moves for it are on their way. */
export const panelKey = (info) => `${info.kind}\u0000${info.label}`;

const sideOf = (state, side) => (side === 'bag' ? state.bag : state.panel);

/** `box` with `changes` ({ slot: stack | null }) and `grams` more in it. */
function change(box, changes, grams) {
  const stacks = { ...box.stacks };
  for (const [slot, stack] of Object.entries(changes)) {
    if (stack) stacks[slot] = Object.freeze({ ...stack, slot: Number(slot) });
    else delete stacks[slot];
  }
  return Object.freeze({
    ...box, stacks: Object.freeze(stacks), slotsUsed: Object.keys(stacks).length, mass: Math.max(0, box.mass + grams),
  });
}

/** `state` with the changes of both sides, `{ bag?: [changes, grams], panel?: ... }`. */
function withChanges(state, list) {
  let next = state;
  for (const [side, changes, grams] of list) next = { ...next, [side]: change(sideOf(next, side), changes, grams) };
  const { info, panel } = next;
  // The last item off the ground: the pile is gone, the ground is empty.
  if (info.kind === 'ground' && !info.empty && panel.slotsUsed === 0) {
    next = { ...next, info: Object.freeze({ ...info, empty: true }), panel: blankBox(panel.slotLimit, panel.massLimit) };
  }
  return Object.freeze(next);
}

function swapped(state, step, source, dest, unit) {
  const { from, to } = step;
  if (from.side === to.side) return withChanges(state, [[from.side, { [from.slot]: dest, [to.slot]: source }, 0]]);
  const grams = unit(source.itemId) * source.quantity - unit(dest.itemId) * dest.quantity;
  return withChanges(state, [[from.side, { [from.slot]: dest }, -grams], [to.side, { [to.slot]: source }, grams]]);
}

/**
 * `state` after one step, or `state` itself when the step no longer fits
 * it: the server will refuse that one.
 * @param {Step} step
 * @param {ReadonlyMap<string, { mass: number|null, stack: number|null }>} items
 */
export function applyStep(state, step, items) {
  const { from, quantity } = step;
  let { to } = step;
  if ((from.side === 'panel' || to.side === 'panel') && step.panel !== panelKey(state.info)) return state;
  const source = stackAt(sideOf(state, from.side), from.slot);
  if (!source || source.itemId !== step.itemId || source.quantity < quantity) return state;
  const unit = (id) => items.get(id)?.mass ?? 0;
  let next = state;
  if (step.name === 'drop') {
    if (!state.info.empty) return state;
    to = { side: 'panel', slot: 1 };
    next = { ...state, info: Object.freeze({ ...state.info, empty: false }), panel: Object.freeze({ ...state.panel, version: '0' }) };
  } else if (state.info.empty && (from.side === 'panel' || to.side === 'panel')) {
    return state;
  }
  const dest = stackAt(sideOf(next, to.side), to.slot);
  if (step.name === 'swap') return dest && dest.itemId === step.toItem ? swapped(next, step, source, dest, unit) : state;
  if (dest && !joins(source, dest)) return state;
  const rest = source.quantity === quantity ? null : { ...source, quantity: source.quantity - quantity };
  const there = { ...source, quantity: quantity + (dest?.quantity ?? 0) };
  if (from.side === to.side) return withChanges(next, [[from.side, { [from.slot]: rest, [to.slot]: there }, 0]]);
  const grams = unit(source.itemId) * quantity;
  return withChanges(next, [[to.side, { [to.slot]: there }, grams], [from.side, { [from.slot]: rest }, -grams]]);
}

/** What the player sees: `base` with every step of `queue` on it. */
export function replay(base, queue, items) {
  return queue.reduce((state, step) => applyStep(state, step, items), base);
}

/**
 * The server's answer to a numbered move, taken into the base and the queue:
 * `{ base, queue, failed }`, `failed` being the refused step.
 * @param {{ bag: object, panel: object, info: object }} base
 * @param {ReadonlyArray<Step>} queue
 */
export function settle(base, queue, result) {
  const seq = result?.seq;
  if (!Number.isInteger(seq) || result.pending) return { base, queue, failed: null };
  if (!result.ok) {
    const last = Number.isInteger(result.upTo) ? Math.max(seq, result.upTo) : seq;
    return { base, queue: queue.filter((s) => s.seq < seq || s.seq > last), failed: queue.find((s) => s.seq === seq) ?? null };
  }
  let next = { ...base, bag: result.bag ? applyDelta(base.bag, result.bag) : base.bag };
  if (result.ground) {
    const { info, box } = normalizePanel(result.ground, base.panel);
    next = { ...next, info, panel: box };
  } else if (result.panel) {
    next = { ...next, panel: applyDelta(base.panel, result.panel) };
  }
  return { base: Object.freeze(next), queue: queue.filter((s) => s.seq > seq), failed: null };
}

/** The slots of steps sent longer than `ms` ago: `{ bag: [slots], panel: [slots] }`. */
export function lateSlots(queue, now, ms) {
  const out = { bag: [], panel: [] };
  for (const s of queue) {
    if (now - s.at < ms) continue;
    out[s.from.side].push(s.from.slot);
    out[s.to.side].push(s.name === 'drop' ? 1 : s.to.slot);
  }
  return out;
}
