// SPDX-License-Identifier: Apache-2.0
// The tools over the boards: search and categories, sorting, taking
// everything and storing what is already there. Pure: the tools only plan
// moves; the page sends them like any other move, and the server decides.

import { HOTBAR, MAX_MOVE, stackAt } from './grid.js';
import { planDrop, quickMove } from './panels.js';
import { applyStep, panelKey } from './predict.js';

export const MAX_PLAN = 90; // moves one tool asks for at most
const OTHER = 'other';
const PREFIXES = [['weapon_', 'weapons'], ['ammo_', 'ammo'], ['att_', 'attachments']];

/** @typedef {{ from: import('./panels.js').At, to: import('./panels.js').At, quantity: number }} Planned */

const fold = (text) => String(text ?? '').toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g, '').trim();

/** An item's category: its own, or by the start of its ID, or `other`. */
export function categoryOf(itemId, items, list) {
  const own = items.get(itemId)?.category ?? PREFIXES.find(([start]) => itemId.startsWith(start))?.[1];
  return list.some((c) => c.id === own) ? own : OTHER;
}

/** Whether `stack` fits the search text and the category (null: any). */
export function fits(stack, { text = '', category = null }, items, list) {
  if (category !== null && categoryOf(stack.itemId, items, list) !== category) return false;
  const want = fold(text);
  if (!want) return true;
  const entry = items.get(stack.itemId);
  const words = fold([stack.label, stack.itemId.replaceAll('_', ' '), entry?.rarity, stack.serial].filter(Boolean).join(' '));
  return want.split(/\s+/).every((w) => words.includes(w));
}

/** The categories with something in either container, in the order of `list`, and always `other`. */
export function presentCategories(boxes, items, list) {
  const found = new Set(boxes.flatMap((box) => Object.values(box.stacks).map((s) => categoryOf(s.itemId, items, list))));
  if (!found.size) return [];
  const known = list.filter((c) => found.has(c.id) || c.id === OTHER);
  return known.some((c) => c.id === OTHER) ? known : [...known, { id: OTHER, label: 'Other' }];
}

const boxOf = (state, side) => (side === 'bag' ? state.bag : state.panel);
const limitOf = (stack, items) => Math.min(items.get(stack.itemId)?.stack ?? MAX_MOVE, MAX_MOVE);

/** Follows a plan on a copy of the state, so each move sees the ones before it. */
function planner(state, items) {
  let now = state;
  const plan = [];
  return {
    plan,
    get state() { return now; },
    get full() { return plan.length >= MAX_PLAN; },
    /** Whether the move goes; a refused one leaves everything as it was. */
    move(from, to, quantity) {
      const step = planDrop(now, from, to, quantity, items);
      if ('error' in step || !step.step) return false;
      const next = applyStep(now, { ...step.step, seq: 0, name: step.name, panel: panelKey(now.info), at: 0 }, items);
      if (next === now) return false;
      now = next;
      plan.push({ from, to: step.step.to, quantity: step.step.quantity });
      return true;
    },
  };
}

/** The slots sorting leaves alone: locked ones, and the bag's quick slots. */
function fixedSlots(side, locked) {
  return side === 'bag' ? new Set([...Array.from({ length: HOTBAR }, (_, i) => i + 1), ...locked]) : new Set();
}

/** Join loose stacks of the same item. */
function merge(p, side, free, items) {
  const loose = () => free.map((slot) => stackAt(boxOf(p.state, side), slot)).filter((s) => s && !s.unique);
  for (const { slot } of loose()) {
    const into = stackAt(boxOf(p.state, side), slot);
    if (!into) continue; // it went into an earlier one
    for (const from of loose()) {
      const now = stackAt(boxOf(p.state, side), slot);
      const room = limitOf(now, items) - now.quantity;
      if (room <= 0 || p.full) break;
      if (from.slot > slot && from.itemId === now.itemId) p.move({ side, slot: from.slot }, { side, slot }, Math.min(room, from.quantity));
    }
  }
}

/** Put the stacks in order through a free slot, each move onto an empty one. */
function arrange(p, side, free, compare) {
  const box = () => boxOf(p.state, side);
  const order = free.map((slot) => stackAt(box(), slot)).filter(Boolean).sort(compare);
  const where = new Map(order.map((s, i) => [i, s.slot])); // place in the order -> its slot now
  const holder = new Map(order.map((s, i) => [s.slot, i])); // slot -> which of the order it holds
  const go = (index, to) => {
    const from = where.get(index);
    if (!p.move({ side, slot: from }, { side, slot: to }, stackAt(box(), from).quantity)) return false;
    holder.delete(from);
    holder.set(to, index);
    where.set(index, to);
    return true;
  };
  for (;;) {
    const wrong = order.findIndex((_, i) => where.get(i) !== free[i]);
    if (wrong < 0 || p.full) return true;
    const hole = free.findIndex((slot, i) => i < order.length && !holder.has(slot));
    if (hole >= 0) {
      if (!go(hole, free[hole])) return false;
      continue;
    }
    const spare = free.find((slot) => !holder.has(slot));
    if (spare === undefined || !go(holder.get(free[wrong]), spare)) return false;
  }
}

/**
 * The moves that join loose stacks and order a container by category, name
 * and amount: `{ plan }`, or `{ error }`. The quick slots and locked slots
 * of the bag stay as they are.
 */
export function sortPlan(state, side, items, categories = [], locked = []) {
  const box = boxOf(state, side);
  const fixed = fixedSlots(side, locked);
  const free = Array.from({ length: box.slotLimit }, (_, i) => i + 1).filter((slot) => !fixed.has(slot));
  const rank = new Map(categories.map((c, i) => [c.id, i]));
  const place = (s) => rank.get(categoryOf(s.itemId, items, categories)) ?? categories.length;
  const compare = (a, b) => place(a) - place(b) || a.label.localeCompare(b.label) || a.itemId.localeCompare(b.itemId)
    || b.quantity - a.quantity || (b.condition ?? 0) - (a.condition ?? 0) || a.slot - b.slot;
  const p = planner(state, items);
  merge(p, side, free, items);
  const done = arrange(p, side, free, compare);
  return done || p.plan.length ? { plan: p.plan } : { error: 'NO_SORT_ROOM' };
}

/** Quick moves of `slots` of `side` to the other container, as far as they fit. */
function across(state, side, slots, items) {
  const p = planner(state, items);
  let blocked = null;
  for (const slot of slots) {
    // Twice at most: onto a stack with some room, the rest onto a free slot.
    for (let part = 0; part < 2 && !p.full; part += 1) {
      const at = { side, slot };
      if (!stackAt(boxOf(p.state, side), slot)) break;
      const q = quickMove(p.state, at, items);
      if ('error' in q || !p.move(at, q.to, q.quantity)) {
        blocked = q.error ?? 'NO_CAPACITY';
        break;
      }
    }
  }
  return p.plan.length ? { plan: p.plan, left: blocked !== null } : { error: blocked ?? 'NOTHING_TO_MOVE' };
}

const slotsOf = (box) => Object.keys(box.stacks).map(Number).sort((a, b) => a - b);

/** Everything beside the bag into it. */
export function takeAll(state, items) {
  if (state.info.kind === 'shop' || state.info.empty) return { error: 'NOTHING_TO_MOVE' };
  return across(state, 'panel', slotsOf(state.panel), items);
}

/** What the other container already holds some of, out of the bag; locked slots stay. */
export function storeMatching(state, items, locked = []) {
  if (state.info.kind === 'shop' || state.info.empty) return { error: 'NOTHING_TO_MOVE' };
  const there = new Set(Object.values(state.panel.stacks).map((s) => s.itemId));
  const slots = slotsOf(state.bag).filter((slot) => !locked.includes(slot) && there.has(stackAt(state.bag, slot).itemId));
  if (!slots.length) return { error: 'NOTHING_ALIKE' };
  return across(state, 'bag', slots, items);
}
