// SPDX-License-Identifier: Apache-2.0
// Drawing the two boards and the control column from the state. Tiles
// are created once per slot count and change only when their attributes
// do; text goes in with textContent only.

import { formatMass } from 'fsx-lib/lib/text.js';
import { hotkeyOf, stackAt } from '../lib/grid.js';
import { columnsFor, rowsFor } from '../lib/look.js';
import { controlState, offerAt, tileState } from '../lib/panels.js';
import { boxMass, stackMass } from '../lib/weights.js';
import { formatMoney } from '../lib/money.js';
import { itemImage } from '../lib/item-images.js';
import { fits } from '../lib/tools.js';
import { el, panels, S, set } from './state.js';

const tiles = { bag: [], panel: [] };

/** The tile of `{ side, slot }`, or null. */
export function tileOf(at) {
  return at ? tiles[at.side]?.[at.slot - 1] ?? null : null;
}

/** The `{ side, slot }` of the tile containing `node`, or null. */
export function atOf(node) {
  const tile = node instanceof Element ? node.closest('inv-tile') : null;
  if (!tile || !(el.grid.contains(tile) || el.otherGrid.contains(tile))) return null;
  const slot = Number.parseInt(tile.dataset.slot, 10);
  const side = tile.dataset.side;
  return Number.isInteger(slot) && (side === 'bag' || side === 'panel') ? { side, slot } : null;
}

export function atPoint(x, y) {
  return atOf(document.elementFromPoint(x, y));
}

export function money(minor, currency) {
  return formatMoney(minor, currency, S.currencies);
}

/** The label of an item: the catalog's, else its ID. */
export function labelOf(itemId) {
  return S.items.get(itemId)?.label ?? itemId;
}

function tilesFor(side, grid, count) {
  if (tiles[side].length !== count) {
    tiles[side] = Array.from({ length: count }, (_, i) => {
      const tile = document.createElement('inv-tile');
      tile.dataset.slot = String(i + 1);
      tile.dataset.side = side;
      return tile;
    });
    grid.replaceChildren(...tiles[side]);
  }
  return tiles[side];
}

const sameAt = (a, b) => a !== null && b !== null && a.side === b.side && a.slot === b.slot;

/** The colour of an item's rarity, or null. */
function rarityOf(itemId) {
  return S.rarities.get(S.items.get(itemId)?.rarity)?.colour ?? null;
}

function renderGrid(side, grid, box) {
  const state = panels();
  const searching = S.filter.text.trim() !== '' || S.filter.category !== null;
  const list = tilesFor(side, grid, box.slotLimit);
  const shop = side === 'panel' && S.info.kind === 'shop';
  list.forEach((tile, i) => {
    const slot = i + 1;
    const offer = shop ? offerAt(S.info, slot) : null;
    const stack = shop ? (offer ? { itemId: offer.itemId, label: offer.label, quantity: 1 } : null)
      : (side === 'panel' && S.info.empty ? null : stackAt(box, slot));
    set(tile, 'slot-number', slot);
    set(tile, 'hotkey', side === 'bag' ? hotkeyOf(slot) : null);
    set(tile, 'item', stack?.itemId);
    set(tile, 'label', stack?.label);
    set(tile, 'quantity', stack?.quantity);
    set(tile, 'ammo', stack?.ammo);
    set(tile, 'condition', stack?.condition);
    set(tile, 'weight', shop ? null : stackMass(stack, S.items));
    set(tile, 'note', offer ? money(offer.unitPrice, offer.currency) : null);
    set(tile, 'icon', stack ? S.items.get(stack.itemId)?.icon : null);
    set(tile, 'image', stack ? itemImage(stack.itemId) : null);
    set(tile, 'rarity', stack ? rarityOf(stack.itemId) : null);
    set(tile, 'locked', side === 'bag' && S.locked.includes(slot) ? '' : null);
    set(tile, 'dim', searching && !(stack && fits(stack, S.filter, S.items, S.categories)) ? '' : null);
    let look = tileState(state, side, slot, S.drag, S.hover);
    if (look === null && S.drag.phase === 'idle' && sameAt(S.selected, { side, slot })) look = 'held';
    set(tile, 'state', look);
  });
  const cols = columnsFor(box.slotLimit, S.look);
  const rows = rowsFor([S.bag.slotLimit, S.panel.slotLimit], S.look);
  grid.style.setProperty('--cols', String(cols));
  grid.style.setProperty('--shown', String(rows));
  grid.dataset.scrolls = Math.ceil(box.slotLimit / cols) > rows ? 'yes' : 'no';
  more(grid);
  grid.classList.toggle('is-dragging', S.drag.phase === 'drag');
}

/** Fade the last row while there is more below it. */
export function more(grid) {
  const below = grid.dataset.scrolls === 'yes' && grid.scrollTop + grid.clientHeight < grid.scrollHeight - 4;
  grid.classList.toggle('has-more', below);
}

/** The weight of a container: a line and the words. */
function renderLoad(node, mass, limit) {
  const share = limit > 0 ? Math.min(1, mass / limit) : 0;
  node.dataset.look = share >= 1 ? 'full' : share >= 0.8 ? 'high' : 'ok';
  node.querySelector('i').style.transform = `scaleX(${share.toFixed(4)})`;
  node.querySelector('.load-text').textContent = limit > 0 ? `${formatMass(mass)} of ${formatMass(limit)}` : formatMass(mass);
}

function title(owner) {
  return owner ? `${owner}\u2019s bag` : 'Your bag';
}

/** One line in place of the weight, where there is none. */
function noteOf(info) {
  if (info.kind === 'shop') return info.offers.length ? 'Drag an item into your bag to buy it.' : 'Nothing is for sale here.';
  if (info.empty) return info.droppable ? 'Drag items here to leave them on the ground.' : 'Nothing can be left on the ground here.';
  return null;
}

function renderPanelHead() {
  const { info } = S;
  const note = noteOf(info);
  el.otherTitle.textContent = info.label;
  el.other.setAttribute('aria-label', info.label);
  el.other.dataset.kind = info.kind;
  el.otherGrid.setAttribute('aria-label', `${info.label} slots`);
  el.otherSlots.textContent = info.kind === 'shop' ? `${info.offers.length} for sale` : info.empty ? '' : `${S.panel.slotsUsed} of ${S.panel.slotLimit}`;
  el.otherNote.hidden = note === null;
  el.otherNote.textContent = note ?? '';
  el.otherWeight.hidden = note !== null;
  if (note === null) renderLoad(el.otherWeight, boxMass(S.panel, S.items) ?? S.panel.mass, S.panel.massLimit);
}

function renderControls() {
  const c = controlState(panels(), S.selected, S.items, S.using);
  el.use.toggleAttribute('disabled', !c.use.enabled);
  el.give.toggleAttribute('disabled', !c.give.enabled);
  el.selection.textContent = c.stack ? (c.stack.quantity > 1 ? `${c.stack.label} \u00d7${c.stack.quantity}` : c.stack.label) : 'Click a stack';
  el.controls.classList.toggle('takes', S.drag.phase === 'drag' && S.drag.from.side === 'bag');
  el.use.title = c.use.reason === 'NOT_USABLE' ? 'This item has no use' : '';
}

export function render() {
  renderGrid('bag', el.grid, S.bag);
  renderGrid('panel', el.otherGrid, S.panel);
  el.bagTitle.textContent = title(S.owner);
  renderLoad(el.weight, S.bag.mass, S.bag.massLimit);
  el.slots.textContent = `${S.bag.slotsUsed} of ${S.bag.slotLimit}`;
  renderPanelHead();
  renderControls();
}

export function say(text, tone = 'ok') {
  el.status.textContent = text;
  el.status.dataset.tone = tone;
}
