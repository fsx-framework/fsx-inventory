// SPDX-License-Identifier: Apache-2.0
// What a player can do with one stack in the bag from its context menu.
// Pure. Use shows only for items the catalog gives a use; Give goes to the
// nearest player in reach; a split is a move of part of the stack into
// an empty slot; Drop shows beside the ground; a weapon also offers to
// take each attachment off, to unload it and to copy its serial.

import { dropProblem, firstEmptySlot, isPending, MAX_MOVE, stackAt } from './grid.js';

/** @typedef {{ label: string, value: string, description: string|null, disabled: boolean }} Action */

/**
 * The split of the stack in `slot`: the amounts it allows (1 up to one
 * less than the stack, at most 100), where it goes (the lowest empty
 * slot) and where the amount starts (half). `{ error }` when it cannot
 * be split now.
 * @returns {{ from: number, to: number, min: number, max: number, start: number } | { error: string }}
 */
export function splitPlan(bag, slot) {
  const stack = stackAt(bag, slot);
  if (!stack) return { error: 'EMPTY_SLOT' };
  if (stack.quantity < 2) return { error: 'SINGLE_ITEM' };
  const to = firstEmptySlot(bag, slot);
  if (to === null) return { error: 'NO_EMPTY_SLOT' };
  const problem = dropProblem(bag, slot, to);
  if (problem) return { error: problem };
  const max = Math.min(stack.quantity - 1, MAX_MOVE);
  return { from: slot, to, min: 1, max, start: Math.max(1, Math.min(max, Math.floor(stack.quantity / 2))) };
}

const WHY = Object.freeze({
  SINGLE_ITEM: 'There is only one.',
  NO_EMPTY_SLOT: 'No empty slot for the other part.',
  BUSY: 'Wait for the answer.',
});

/**
 * The context menu of bag slot `slot`: a heading and its actions, or null.
 * `items` maps an item ID to its catalog entry; `ground` says that the
 * second panel is ground that takes items; `lock` whether the slot is
 * locked, null where slots cannot be.
 * @returns {{ heading: string, items: Action[] } | null}
 */
export function contextMenu(bag, slot, items = new Map(), { ground = false, lock = null } = {}) {
  const stack = stackAt(bag, slot);
  const locking = lock === null ? [] : [{
    label: lock ? 'Unlock slot' : 'Lock slot', value: 'lock', description: lock ? null : 'Sorting and storing leave it alone', disabled: false,
  }];
  if (!stack) return locking.length ? { heading: `Slot ${slot}`, items: locking } : null;
  const plan = splitPlan(bag, slot);
  const blocked = 'error' in plan;
  const busy = isPending(bag, slot);
  const actions = [];
  if (items.get(stack.itemId)?.usable) {
    actions.push({ label: 'Use', value: 'use', description: busy ? WHY.BUSY : null, disabled: busy });
  }
  if (items.get(stack.itemId)?.bag && stack.instanceId) {
    actions.push({ label: 'Open', value: 'open', description: busy ? WHY.BUSY : null, disabled: busy });
  }
  (items.get(stack.itemId)?.buttons ?? []).forEach((label, i) => {
    actions.push({ label, value: `button:${i + 1}`, description: busy ? WHY.BUSY : null, disabled: busy });
  });
  actions.push({ label: 'Give', value: 'give', description: busy ? WHY.BUSY : 'To the nearest player', disabled: busy });
  actions.push({
    label: 'Split\u2026',
    value: 'split',
    description: blocked ? (WHY[plan.error] ?? 'Not possible right now.') : `Part of it to slot ${plan.to}`,
    disabled: blocked,
  });
  if (ground && lock !== true) actions.push({ label: 'Drop', value: 'drop', description: busy ? WHY.BUSY : 'On the ground here', disabled: busy });
  for (const id of stack.attachments ?? []) {
    actions.push({ label: `Remove ${items.get(id)?.label ?? id}`, value: `detach:${id}`, description: busy ? WHY.BUSY : 'Back into your bag', disabled: busy });
  }
  if (stack.unique && stack.ammo > 0) {
    actions.push({ label: 'Unload', value: 'unload', description: busy ? WHY.BUSY : `${stack.ammo} rounds back into your bag`, disabled: busy });
  }
  if (stack.serial) actions.push({ label: 'Copy serial', value: 'serial', description: stack.serial, disabled: false });
  return { heading: stack.label, items: [...actions, ...locking] };
}
