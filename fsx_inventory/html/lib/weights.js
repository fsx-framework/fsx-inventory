// SPDX-License-Identifier: Apache-2.0
// Item details from the core's catalog (labels, unit masses, stack limits
// and whether an item has a use), with each item's icon from
// Config.items, and the weights and tooltip the page shows. Pure.

const KEY = /^[a-z][a-z0-9._-]{0,47}$/;
const ICON = /^[a-z][a-z0-9_-]{0,31}$/;
const MAX_UNIT = 1000000; // grams, the core's limit

/** @typedef {{ label: string|null, mass: number|null, stack: number|null, usable: boolean, icon: string|null,
 *   text: string|null, rarity: string|null, category: string|null, bag: boolean, buttons: ReadonlyArray<string> }} Item */

/**
 * Item details from the client, `{ [itemId]: { label, mass, stack,
 * usable, icon, text, rarity, category, buttons } }`, as a Map of frozen entries. Anything malformed is
 * left out or null.
 * @param {unknown} raw
 * @returns {ReadonlyMap<string, Item>}
 */
export function normalizeItems(raw) {
  const out = new Map();
  if (raw === null || typeof raw !== 'object' || Array.isArray(raw)) return out;
  for (const [id, it] of Object.entries(raw).slice(0, 1024)) {
    if (!KEY.test(id) || it === null || typeof it !== 'object') continue;
    out.set(id, Object.freeze({
      label: typeof it.label === 'string' && it.label.trim() ? it.label.trim().slice(0, 96) : null,
      mass: Number.isInteger(it.mass) && it.mass >= 1 && it.mass <= MAX_UNIT ? it.mass : null,
      stack: Number.isInteger(it.stack) && it.stack >= 1 && it.stack <= 100 ? it.stack : null,
      usable: it.usable === true,
      icon: typeof it.icon === 'string' && ICON.test(it.icon) ? it.icon : null,
      text: typeof it.text === 'string' && it.text.trim() ? it.text.trim().slice(0, 240) : null,
      rarity: typeof it.rarity === 'string' && ICON.test(it.rarity) ? it.rarity : null,
      category: typeof it.category === 'string' && ICON.test(it.category) ? it.category : null,
      bag: it.bag === true,
      buttons: Object.freeze((Array.isArray(it.buttons) ? it.buttons : []).filter((b) => typeof b === 'string' && b.trim()).slice(0, 6).map((b) => b.trim().slice(0, 48))),
    }));
  }
  return out;
}

/** Grams of a whole stack, or null when the catalog has no unit mass. */
export function stackMass(stack, items) {
  const unit = stack ? items.get(stack.itemId)?.mass : null;
  return unit ? unit * stack.quantity : null;
}

/**
 * Grams of everything in a container, or null if any item's mass is not
 * known (the core sends a stash's or a pile's limits, not its mass).
 * @param {{ stacks: Readonly<Record<number, { itemId: string, quantity: number }>> }} box
 */
export function boxMass(box, items) {
  let sum = 0;
  for (const stack of Object.values(box.stacks)) {
    const m = stackMass(stack, items);
    if (m === null) return null;
    sum += m;
  }
  return sum;
}

/**
 * The tooltip of a stack: its name, how many, the unit weight and the
 * stack's total ("Not listed" when the catalog has no mass), a unique
 * item's own rows (a weapon's serial, ammo and condition), and extra rows
 * such as a price. `formatMass` turns grams into words.
 * @param {(grams: number) => string} formatMass
 * @returns {{ heading: string, rows: Array<[string, string]> }}
 */
export function tooltipContent(stack, items, formatMass, extra = []) {
  const unit = items.get(stack.itemId)?.mass ?? null;
  const rows = [
    ['Quantity', String(stack.quantity)],
    ['Unit weight', unit ? formatMass(unit) : 'Not listed'],
    ['Stack weight', unit ? formatMass(unit * stack.quantity) : 'Not listed'],
  ];
  if (items.get(stack.itemId)?.usable) rows.push(['Use', 'Yes']);
  const own = Array.isArray(stack.details) ? stack.details.map(([k, v]) => [k, v]) : [];
  return { heading: stack.label, rows: [...rows, ...own, ...extra].slice(0, 12) };
}
