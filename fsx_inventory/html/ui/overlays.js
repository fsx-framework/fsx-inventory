// SPDX-License-Identifier: Apache-2.0
// What floats over the boards: a bag stack's context menu,
// the amount dialog (Split… and Alt-drag), the chooser of whom to give to
// and the confirmation of a shop's new terms. Each takes focus only while
// it is open and hands it back to the tile it came from.

import { rangeFill } from 'fsx-lib/lib/meter.js';
import { placeAt } from 'fsx-lib/lib/popover.js';
import { stackAt } from '../lib/grid.js';
import { contextMenu, splitPlan } from '../lib/actions.js';
import { pickable } from '../lib/panels.js';
import { moveAmount } from '../lib/grid.js';
import { totalOf } from '../lib/money.js';
import { el, panels, S } from './state.js';
import { hideTip, initTip } from './tip.js';
import { money, tileOf } from './view.js';

let hooks = { menu: () => {}, amount: () => {}, choose: () => {}, confirm: () => {}, refuse: () => {} };
let menuAt = null;
let dialog = null; // { from, to, min, max, start } while the amount dialog is open
let choosing = null; // the chooser's token while it is open
let confirming = null; // the confirmation's token while it is open

const view = () => ({ width: innerWidth, height: innerHeight });

// ------------------------------------------------------------ context menu

function onOutsideMenu(event) {
  if (!event.composedPath().includes(el.menu)) closeMenu();
}

/** The context menu of a bag stack at a point. */
export function openMenu(at, point) {
  if (at.side !== 'bag') return;
  const spec = contextMenu(S.bag, at.slot, S.items, {
    ground: S.info.kind === 'ground' && (S.info.droppable || !S.info.empty),
    lock: S.look['tools.locks'] ? S.locked.includes(at.slot) : null,
  });
  if (!spec) return;
  hideTip();
  menuAt = at;
  el.menu.setAttribute('heading', spec.heading);
  el.menu.items = spec.items;
  el.menu.hidden = false;
  const box = el.menu.getBoundingClientRect();
  const spot = placeAt(point, { width: box.width, height: box.height }, view());
  el.menu.style.transform = `translate3d(${Math.round(spot.x)}px, ${Math.round(spot.y)}px, 0)`;
  window.addEventListener('pointerdown', onOutsideMenu, true);
  requestAnimationFrame(() => el.menu.focus());
}

export function closeMenu() {
  if (!menuAt) return;
  const at = menuAt;
  menuAt = null;
  el.menu.hidden = true;
  window.removeEventListener('pointerdown', onOutsideMenu, true);
  if (!el.app.hidden) tileOf(at)?.focus();
}

// ------------------------------------------------------------ amount dialog

function showAmount(value) {
  const n = Math.max(dialog.min, Math.min(dialog.max, Math.trunc(Number(value)) || dialog.min));
  el.range.value = String(n);
  if (document.activeElement !== el.splitAmount) el.splitAmount.value = String(n);
  el.range.style.setProperty('--fill', String(rangeFill(n, dialog.min, dialog.max)));
  el.splitOut.textContent = dialog.total ? `${n} of ${dialog.total}` : String(n);
  return n;
}

function openDialog(plan, heading, what, confirmLabel) {
  dialog = plan;
  el.split.setAttribute('heading', heading);
  el.split.setAttribute('confirm-label', confirmLabel);
  el.splitWhat.textContent = what;
  for (const input of [el.range, el.splitAmount]) {
    input.min = String(plan.min);
    input.max = String(plan.max);
  }
  el.splitAmount.value = String(plan.start);
  showAmount(plan.start);
  hideTip();
  el.splitLayer.hidden = false;
  requestAnimationFrame(() => el.range.focus());
}

/** Split… from the context menu: part of the stack to the lowest empty slot. */
export function openSplit(slot) {
  const plan = splitPlan(S.bag, slot);
  if ('error' in plan) return hooks.refuse(plan.error, { side: 'bag', slot });
  const stack = stackAt(S.bag, slot);
  openDialog({ ...plan, from: { side: 'bag', slot }, to: { side: 'bag', slot: plan.to }, total: stack.quantity },
    `Split ${stack.label}`, `Into slot ${plan.to}`, 'Split');
}

/** An Alt-drag dropped on `to`: choose how many go there. */
export function openAmount(from, to) {
  const source = pickable(panels(), from);
  if (!source) return;
  const max = moveAmount(source, 'all');
  const shop = from.side === 'panel' && S.info.kind === 'shop';
  openDialog({ from, to, min: 1, max, start: shop ? 1 : moveAmount(source, 'half'), total: shop ? 0 : source.quantity },
    `${shop ? 'Buy' : 'Move'} ${source.label}`, to.side === 'bag' ? `To your bag, slot ${to.slot}` : `To ${S.info.label}`,
    shop ? 'Buy' : 'Move');
}

function closeAmount() {
  if (!dialog) return;
  const { from } = dialog;
  dialog = null;
  el.splitLayer.hidden = true;
  if (!el.app.hidden) tileOf(from)?.focus();
}

function confirmAmount() {
  const target = dialog;
  if (!target) return;
  const n = showAmount(el.range.value);
  closeAmount();
  hooks.amount(target.from, target.to, n);
}

// ------------------------------------------------------------ give to

/** The chooser of the players in reach: `{ token, choices }`. */
export function openChooser(chooser) {
  if (!chooser || typeof chooser.token !== 'string' || !Array.isArray(chooser.choices)) return;
  const items = chooser.choices
    .filter((c) => Number.isInteger(c?.value) && typeof c?.label === 'string')
    .slice(0, 8)
    .map((c) => ({ label: c.label, value: c.value, description: null, disabled: false }));
  if (!items.length) return;
  hideTip();
  closeMenu();
  choosing = chooser.token;
  el.chooser.setAttribute('heading', 'Give to');
  el.chooser.items = items;
  el.chooseLayer.hidden = false;
  requestAnimationFrame(() => el.chooser.focus());
}

export function closeChooser() {
  const token = choosing;
  choosing = null;
  el.chooseLayer.hidden = true;
  return token;
}

// ------------------------------------------------------------ new terms

/** The shop's terms changed: `{ token, offer, quantity }` to confirm. */
export function openConfirm(c) {
  if (!c || typeof c.token !== 'string' || !c.offer) return;
  const total = totalOf(c.offer.unitPrice, c.quantity);
  const each = money(c.offer.unitPrice, c.offer.currency);
  const sum = total ? money(total, c.offer.currency) : each;
  confirming = c.token;
  el.confirm.setAttribute('heading', 'The price changed');
  el.confirm.setAttribute('text', `Buy ${c.quantity} ${c.offer.label} for ${sum}, at ${each} each?`);
  el.confirm.setAttribute('confirm-label', `Buy for ${sum}`);
  el.confirmLayer.hidden = false;
  requestAnimationFrame(() => el.confirm.focus());
}

export function closeConfirm() {
  const token = confirming;
  confirming = null;
  el.confirmLayer.hidden = true;
  return token;
}

/** Whether an overlay that owns the keyboard is open. */
export function overlayOpen() {
  return menuAt !== null || dialog !== null || choosing !== null || confirming !== null;
}

/** Put every overlay away. */
export function closeOverlays() {
  hideTip();
  closeMenu();
  closeAmount();
  closeChooser();
  closeConfirm();
}

/**
 * Wire the overlays. `menu(value, at)` runs a context menu choice;
 * `amount(from, to, n)` a confirmed amount; `choose(token, value)` a
 * recipient; `confirm(token)` new terms; `refuse(code, at)` a refusal.
 */
export function initOverlays(h) {
  hooks = { ...hooks, ...h };
  initTip(overlayOpen);
  el.menu.addEventListener('fsx-choose', (event) => {
    const at = menuAt;
    closeMenu();
    if (at) hooks.menu(event.detail.value, at);
  });
  el.menu.addEventListener('fsx-cancel', () => closeMenu());
  el.range.addEventListener('input', () => {
    el.splitAmount.value = el.range.value;
    showAmount(el.range.value);
  });
  el.splitAmount.addEventListener('input', () => {
    if (dialog && el.splitAmount.value !== '') showAmount(el.splitAmount.value);
  });
  el.splitAmount.addEventListener('change', () => {
    if (dialog) el.splitAmount.value = String(showAmount(el.splitAmount.value));
  });
  el.splitLayer.addEventListener('keydown', (event) => {
    if (event.key === 'Enter' && dialog && event.target !== el.split) {
      event.preventDefault();
      confirmAmount();
    }
  });
  el.split.addEventListener('fsx-choose', (event) => (event.detail.value === 'confirm' ? confirmAmount() : closeAmount()));
  el.split.addEventListener('fsx-cancel', () => closeAmount());
  el.splitLayer.addEventListener('pointerdown', (event) => {
    if (event.target === el.splitLayer) closeAmount();
  });
  el.chooser.addEventListener('fsx-choose', (event) => {
    const token = closeChooser();
    if (token) hooks.choose(token, event.detail.value);
  });
  el.chooser.addEventListener('fsx-cancel', () => hooks.choose(closeChooser(), null));
  el.chooseLayer.addEventListener('pointerdown', (event) => {
    if (event.target === el.chooseLayer) hooks.choose(closeChooser(), null);
  });
  el.confirm.addEventListener('fsx-choose', (event) => {
    const token = closeConfirm();
    if (token && event.detail.value === 'confirm') hooks.confirm(token);
  });
  el.confirm.addEventListener('fsx-cancel', () => closeConfirm());
}
