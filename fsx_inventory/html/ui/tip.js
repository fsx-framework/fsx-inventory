// SPDX-License-Identifier: Apache-2.0
// The card about the stack under the pointer. It takes no pointer and no
// focus; text goes in with textContent only.

import { formatMass } from 'fsx-lib/lib/text.js';
import { placeBeside } from 'fsx-lib/lib/popover.js';
import { offerAt, pickable } from '../lib/panels.js';
import { tooltipContent } from '../lib/weights.js';
import { el, panels, S } from './state.js';
import { atOf, money, tileOf } from './view.js';

const DELAY_MS = 260;
let shownAt = null;
let timer = null;
let blocked = () => false;

const same = (a, b) => a !== null && b !== null && a.side === b.side && a.slot === b.slot;

function line(tag, className, text) {
  const node = document.createElement(tag);
  if (className) node.className = className;
  node.textContent = text;
  return node;
}

export function hideTip() {
  clearTimeout(timer);
  timer = null;
  shownAt = null;
  el.tip.hidden = true;
}

function fill(content, entry) {
  const rare = entry?.rarity ? S.rarities.get(entry.rarity) : null;
  const rows = document.createElement('dl');
  for (const [name, value] of content.rows) rows.append(line('dt', '', name), line('dd', '', value));
  const kind = rare ? line('p', 'tip-rare', rare.label) : null;
  if (rare?.colour) kind.style.color = rare.colour;
  el.tip.replaceChildren(...[
    line('h3', '', content.heading), kind, entry?.text ? line('p', 'tip-text', entry.text) : null, rows,
  ].filter(Boolean));
}

function show(at) {
  timer = null;
  const source = pickable(panels(), at);
  const tile = tileOf(at);
  if (!source || !tile || S.drag.phase !== 'idle' || blocked()) return;
  const offer = at.side === 'panel' ? offerAt(S.info, at.slot) : null;
  const stack = offer ? { ...source, quantity: 1 } : source;
  const extra = offer ? [['Price', money(offer.unitPrice, offer.currency)], ['Most per order', String(offer.maxQuantity)]] : [];
  fill(tooltipContent(stack, S.items, formatMass, extra), S.items.get(source.itemId));
  el.tip.hidden = false;
  const { width, height } = el.tip.getBoundingClientRect();
  const spot = placeBeside(tile.getBoundingClientRect(), { width, height }, { width: innerWidth, height: innerHeight });
  el.tip.style.transform = `translate3d(${Math.round(spot.x)}px, ${Math.round(spot.y)}px, 0)`;
}

function onOver(event) {
  const at = atOf(event.target);
  if (same(at, shownAt)) return;
  hideTip();
  if (!at || !pickable(panels(), at) || S.drag.phase !== 'idle') return;
  shownAt = at;
  timer = setTimeout(() => show(at), DELAY_MS);
}

/** `busy()` says that something else is open over the boards. */
export function initTip(busy) {
  blocked = busy;
  for (const grid of [el.grid, el.otherGrid]) {
    grid.addEventListener('pointerover', onOver);
    grid.addEventListener('pointerleave', () => hideTip());
  }
}
