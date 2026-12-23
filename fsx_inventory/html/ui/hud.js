// SPDX-License-Identifier: Apache-2.0
// What shows while the inventory is closed: the hotbar strip after a hotbar
// key, and what came into or left the bag. Neither takes the pointer or
// focus. The strip holds one timer while it shows; nothing else runs.
// Notices are toasts: on this page while the inventory is open, and
// fsx_lib's while it is closed.

import { post } from 'fsx-lib/lib/nui.js';
import { label } from 'fsx-lib/lib/text.js';
import { HOTBAR } from '../lib/grid.js';
import { noticeText, resultText } from '../lib/messages.js';
import { itemImage } from '../lib/item-images.js';
import { normalizeItems } from '../lib/weights.js';
import { durationOf, el, reducedMotion, S, set } from './state.js';
import { labelOf, money } from './view.js';

const words = { label: labelOf, money };
let stripTimer = null;

/** Show a toast for a result or a notice: `{ text, tone }`. */
export function toast({ text, tone }, duration = 4000) {
  if (!text || tone === 'ok' || tone === 'wait') return;
  const kind = tone === 'success' ? 'success' : tone === 'warning' ? 'warning' : 'error';
  if (el.app.hidden) post('toast', { text, kind });
  else el.toasts.push({ text, kind, duration });
}

export function notice(n) {
  toast(noticeText(n, words), 5000);
}

export function resultToast(r) {
  const said = resultText(r, words);
  toast(said);
  return said;
}

export { words };

// ------------------------------------------------------------ hotbar

function hideStrip() {
  clearTimeout(stripTimer);
  stripTimer = null;
  el.hotbar.hidden = true;
}

/** Slots 1-5 for a moment: `{ slots, active, items, showMs }`. */
export function hotbar(h) {
  if (!h || typeof h !== 'object' || !el.app.hidden) return;
  const items = normalizeItems(h.items);
  const bySlot = new Map((Array.isArray(h.slots) ? h.slots : []).map((s) => [s?.slot, s]));
  if (el.hotbar.children.length !== HOTBAR) {
    el.hotbar.replaceChildren(...Array.from({ length: HOTBAR }, (_, i) => {
      const tile = document.createElement('inv-tile');
      tile.setAttribute('role', 'presentation');
      tile.setAttribute('slot-number', String(i + 1));
      tile.setAttribute('hotkey', String(i + 1));
      return tile;
    }));
  }
  [...el.hotbar.children].forEach((tile, i) => {
    const stack = bySlot.get(i + 1);
    const ok = stack && typeof stack.itemId === 'string' && Number.isInteger(stack.quantity);
    set(tile, 'item', ok ? stack.itemId : null);
    set(tile, 'label', ok ? (label(stack.label, 96) ?? stack.itemId) : null);
    set(tile, 'quantity', ok ? stack.quantity : null);
    set(tile, 'ammo', ok ? stack.ammo : null);
    set(tile, 'condition', ok ? stack.condition : null);
    set(tile, 'icon', ok ? items.get(stack.itemId)?.icon ?? S.items.get(stack.itemId)?.icon : null);
    set(tile, 'image', ok ? itemImage(stack.itemId) : null);
    set(tile, 'state', i + 1 === h.active ? 'target' : (ok ? null : 'empty'));
  });
  el.hotbar.hidden = false;
  clearTimeout(stripTimer);
  const ms = Number.isInteger(h.showMs) && h.showMs >= 300 && h.showMs <= 10000 ? h.showMs : 1600;
  stripTimer = setTimeout(hideStrip, ms);
}

// ------------------------------------------------------------ changes

const MAX_CHANGES = 5;
const leaving = new WeakMap(); // card -> its timer

function dropCard(card) {
  clearTimeout(leaving.get(card));
  leaving.delete(card);
  card.remove();
}

function leave(card, ms) {
  clearTimeout(leaving.get(card));
  leaving.set(card, setTimeout(() => {
    const out = card.animate([{ opacity: 1 }, { opacity: 0, transform: 'translateY(0.5rem)' }],
      { duration: Math.max(durationOf('--fsx-duration-slow'), 1), easing: 'ease-in', fill: 'forwards' });
    out.finished.then(() => dropCard(card), () => {});
  }, ms));
}

/** What came into (+) or left (-) the bag: `{ showMs, list: [{ itemId, label, delta }] }`. */
export function changes(c) {
  if (!el.app.hidden || !c || !Array.isArray(c.list)) return;
  const ms = Number.isInteger(c.showMs) && c.showMs >= 500 && c.showMs <= 10000 ? c.showMs : 2600;
  for (const it of c.list.slice(0, MAX_CHANGES)) {
    if (typeof it?.itemId !== 'string' || !Number.isInteger(it.delta) || it.delta === 0) continue;
    // More of the same while its card shows: one card, the sum.
    let card = [...el.changes.children].find((n) => n.dataset.item === it.itemId && Math.sign(n.dataset.delta) === Math.sign(it.delta));
    const delta = it.delta + (card ? Number(card.dataset.delta) : 0);
    if (!card) {
      card = document.createElement('div');
      card.className = 'change';
      card.dataset.item = it.itemId;
      const tile = document.createElement('inv-tile');
      tile.setAttribute('role', 'presentation');
      set(tile, 'item', it.itemId);
      set(tile, 'label', label(it.label, 96) ?? it.itemId);
      set(tile, 'icon', S.items.get(it.itemId)?.icon ?? null);
      set(tile, 'image', itemImage(it.itemId));
      const sum = document.createElement('span');
      sum.className = 'change-sum';
      card.append(tile, sum);
      el.changes.append(card);
      if (!reducedMotion.matches) {
        card.animate([{ opacity: 0, transform: 'translateY(0.75rem) scale(0.94)' }, { opacity: 1, transform: 'none' }],
          { duration: Math.max(durationOf('--fsx-duration'), 1), easing: 'cubic-bezier(0.2, 0.8, 0.2, 1)' });
      }
      while (el.changes.children.length > MAX_CHANGES) dropCard(el.changes.firstElementChild);
    }
    card.dataset.delta = String(delta);
    card.dataset.way = delta > 0 ? 'in' : 'out';
    card.querySelector('.change-sum').textContent = delta > 0 ? `+${delta}` : `\u2212${-delta}`;
    leave(card, ms);
  }
}

/** The inventory opened: the strip and the changes give way. */
export function makeWay() {
  for (const card of [...el.changes.children]) dropCard(card);
  hideStrip();
}
