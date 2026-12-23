// SPDX-License-Identifier: Apache-2.0
// The inventory screen's page controller: renders what the server sent
// and turns drags, clicks, the context menu, the control column and keys
// into requests. Messages from client/main.lua are { fsx: 1, type }:
//   open, view, delta, panel, result, chooser, confirm, close   the screen
//   using, hotbar, changes, notice                              the game
// Requests go out through the NUI callbacks move, transfer, drop, buy,
// buyConfirm, give, giveTo, use, strip, swap, toast and close. A move shows
// at once and goes back when the server refuses it (lib/predict.js).
//
// Cost: while the inventory is closed nothing runs (no timer, no
// animation frame, no pointer listener) except the hotbar strip's one
// timer while it shows. While it is open, pointer moves during a drag are
// folded into one animation frame each, and tiles change only when their
// attributes do.

import 'fsx-lib/theme.js';
import 'fsx-lib/index.js';
import { isCloseKey, listen, post } from 'fsx-lib/lib/nui.js';
import { label } from 'fsx-lib/lib/text.js';
import {
  applyDelta, applyView, arrowSlot, emptyBag, idleDrag, stackAt,
} from './lib/grid.js';
import { columnsFor } from './lib/look.js';
import { normalizePanel, parseAmount, pickable, planDrop, quantityFor, quickMove } from './lib/panels.js';
import { panelKey, settle } from './lib/predict.js';
import { normalizeItems } from './lib/weights.js';
import { resultText } from './lib/messages.js';
import { setPictures } from './lib/item-images.js';
import { cancelDrag, initDrag, pressKey } from './ui/drag.js';
import {
  closeOverlays, initOverlays, openAmount, openChooser, openConfirm, openMenu, openSplit, overlayOpen,
} from './ui/overlays.js';
import { changes, hotbar, makeWay, notice, resultToast, toast } from './ui/hud.js';
import { closeDrawer, initDrawer } from './ui/drawer.js';
import { drawIcons } from './ui/icons.js';
import { fit, setLook, sound } from './ui/look.js';
import { hideScreen, showScreen } from './ui/screen.js';
import { el, LATE_MS, panels, refresh, S } from './ui/state.js';
import { FAILED } from './ui/tile.js';
import { hideTip } from './ui/tip.js';
import { clearSearch, drawTools, initTools } from './ui/toolbar.js';
import { atOf, more, render as draw, say, tileOf } from './ui/view.js';

/** Draw the boards and what belongs to them. */
function render() {
  draw();
  drawTools();
}

/** Put away everything transient: overlays, drag, toasts, the selection. */
function settleUi() {
  closeOverlays();
  closeDrawer();
  cancelDrag();
  el.toasts.clear();
  S.selected = null;
  say('');
}

function hide() {
  if (!el.app.hidden) sound('close');
  settleUi();
  hideScreen();
}

function requestClose() {
  hide();
  post('close');
}

// ------------------------------------------------------------ requests

/** The gift or purchase on its way ended before it reached the server. */
function unmark() {
  S.wait = null;
  refresh();
}

/** A refusal: a toast in words, and a short shake of the tile it was about. */
function refuse(code, at) {
  toast(resultText({ ok: false, code }));
  sound('refuse');
  tileOf(at)?.flash();
}

/** Post a request; `failed` runs when it never left this computer. */
function request(name, data, at, failed) {
  post(name, data).then((reply) => {
    if (reply.ok) return;
    failed();
    refresh();
    refuse('NUI_FAILED', at);
    render();
  });
}

/** A planned drop: a move shows at once, a purchase marks its tile. */
function send(plan, at) {
  if ('error' in plan) {
    refuse(plan.error, at);
    return;
  }
  if (!plan.step) {
    S.wait = { bag: [], panel: [at.slot], settled: false };
    say('Waiting for the server\u2026', 'wait');
    refresh();
    render();
    request(plan.name, plan.data, at, () => { S.wait = null; });
    return;
  }
  sound(plan.name === 'swap' ? 'swap' : 'drop');
  enqueue(plan, at);
  refresh();
  render();
  tileOf(plan.step.to)?.land();
}

/** Put a move on its way; the caller draws. */
function enqueue(plan, at) {
  S.seq += 1;
  const { seq } = S;
  S.queue = [...S.queue, Object.freeze({ ...plan.step, seq, name: plan.name, panel: panelKey(S.info), at: performance.now() })];
  setTimeout(() => {
    if (!S.queue.some((step) => step.seq === seq)) return;
    refresh();
    render();
  }, LATE_MS + 20);
  request(plan.name, { ...plan.data, seq }, at, () => { S.queue = S.queue.filter((step) => step.seq < seq); });
}

/** Send the moves of a tool, each planned on what the ones before it leave. */
function runAll(plan) {
  for (const { from, to, quantity } of plan) {
    const one = planDrop(panels(), from, to, quantity, S.items);
    if ('error' in one || !one.step) break;
    enqueue(one, from);
    refresh();
  }
  if (plan.length) sound('swap');
  render();
}

/** Lock or unlock a slot of the bag; the client keeps them per character. */
function toggleLock(slot) {
  S.locked = S.locked.includes(slot) ? S.locked.filter((n) => n !== slot) : [...S.locked, slot].sort((a, b) => a - b);
  post('locks', { owner: S.owner ?? '', slots: S.locked });
  sound('tick');
  render();
}

function amount() {
  return parseAmount(el.amount.value);
}

/** Drop `from` on `to` with the drag's mode, or `n` units after the dialog. */
function drop(from, to, mode, n) {
  const st = panels();
  const source = pickable(st, from);
  const shop = from.side === 'panel' && S.info.kind === 'shop';
  const quantity = n ?? quantityFor(source, mode, amount(), undefined, shop);
  send(planDrop(st, from, to, quantity, S.items), from);
}

/** Ctrl+click: the stack (or half of it) to the other panel. */
function quick(at, half) {
  if (at.side === 'bag' && S.locked.includes(at.slot)) return refuse('LOCKED_SLOT', at);
  const plan = quickMove(panels(), at, S.items, half);
  if ('error' in plan) refuse(plan.error, at);
  else send(planDrop(panels(), at, plan.to, plan.quantity, S.items), at);
}

/** Copy an item's serial. The game's browser has no clipboard of its own, only the copy command. */
function copySerial(at) {
  const serial = pickable(panels(), at)?.serial;
  if (!serial) return false;
  const field = document.createElement('textarea');
  field.value = serial;
  field.className = 'offscreen';
  const back = document.activeElement;
  document.body.append(field);
  field.select();
  const copied = document.execCommand('copy');
  field.remove();
  back?.focus?.({ preventScroll: true });
  toast(copied ? { text: `Copied ${serial}`, tone: 'success' } : { text: 'It could not be copied.', tone: 'error' }, 2000);
  return true;
}

function act(action) {
  if (!action) return;
  if (action.type === 'pick') {
    say('Choose where to put it, then Enter. Esc puts it back.', 'wait');
  } else if (action.type === 'cancel') {
    say('');
  } else if (action.type === 'drop') {
    if (action.mode === 'pick') openAmount(action.from, action.to);
    else drop(action.from, action.to, action.mode);
  } else if (action.type === 'quick' || action.type === 'quick-half') {
    quick(action.at, action.type === 'quick-half');
  } else if (action.at?.side === 'bag') {
    if (action.type === 'use') useSelected(action.at);
    else if (action.type === 'give') giveSelected(action.at);
  }
}

/** The selected bag stack, with the amount to act on. */
function selection() {
  const at = S.selected;
  const stack = at && at.side === 'bag' ? stackAt(S.bag, at.slot) : null;
  if (!stack) return null;
  const n = amount();
  return { at, stack, quantity: Math.min(n ?? stack.quantity, stack.quantity, 100) };
}

function useSelected(at = S.selected) {
  const stack = at ? stackAt(S.bag, at.slot) : null;
  if (!stack || S.bag.version === null) return;
  if (!S.items.get(stack.itemId)?.usable) return refuse('NOT_USABLE', at);
  post('use', { slot: at.slot, itemId: stack.itemId, instanceId: stack.instanceId });
}

/** Take an attachment off a weapon, or its rounds out of it (no attachment). */
function strip(at, attachment) {
  const stack = stackAt(S.bag, at.slot);
  if (stack) post('strip', { slot: at.slot, itemId: stack.itemId, instanceId: stack.instanceId, attachment });
}

function giveSelected(at = S.selected) {
  if (at) S.selected = at;
  const sel = selection();
  if (!sel || S.bag.version === null) return;
  S.wait = { bag: [sel.at.slot], panel: [], settled: false };
  say('Waiting for the server\u2026', 'wait');
  refresh();
  render();
  const { slot: fromSlot, itemId, instanceId } = sel.stack;
  request('give', { fromSlot, itemId, instanceId, quantity: sel.quantity }, sel.at, () => { S.wait = null; });
}

/** Show what the item at `at` holds, as the second board. */
function openItem(at) {
  const stack = stackAt(S.bag, at.slot);
  if (stack) post('openItem', { slot: at.slot, itemId: stack.itemId, instanceId: stack.instanceId });
}

/** One of the item's own buttons (items.lua). */
function pressButton(at, index) {
  const stack = stackAt(S.bag, at.slot);
  if (stack) post('press', { slot: at.slot, itemId: stack.itemId, instanceId: stack.instanceId, index });
}

/** The card of shortcuts, over the deck until it is put away. */
function showHelp(on) {
  el.help.hidden = !on;
}

// ------------------------------------------------------------ input

window.addEventListener('keydown', (event) => {
  if (el.app.hidden || overlayOpen()) return; // the dialogs and menus handle their own keys
  if (event.key === 'Escape' && !el.help.hidden) {
    event.preventDefault();
    showHelp(false);
    return;
  }
  if (event.key === 'Escape' && (!el.drawer.hidden || document.activeElement === el.search)) {
    event.preventDefault();
    if (!el.drawer.hidden) return closeDrawer();
    clearSearch();
    el.search.blur();
    render();
    return;
  }
  if (event.key === 'Escape' && S.drag.phase !== 'idle') {
    event.preventDefault();
    cancelDrag();
    say('');
    return;
  }
  if (document.activeElement === el.search) return; // typing
  if (event.ctrlKey && event.code === 'KeyF' && !el.searchBox.hidden) {
    event.preventDefault();
    el.search.focus();
    return;
  }
  if (isCloseKey(event, S.closeKeys)) {
    event.preventDefault();
    requestClose();
    return;
  }
  if (document.activeElement === el.amount) return; // typing an amount
  if (event.code === 'KeyH' && !event.ctrlKey && !event.altKey) {
    event.preventDefault();
    showHelp(el.help.hidden);
    return;
  }
  if (event.ctrlKey && event.code === 'KeyC') {
    if (copySerial(atOf(document.querySelector('inv-tile:hover')) ?? S.selected)) event.preventDefault();
    return;
  }
  const focused = atOf(document.activeElement);
  if (focused === null) {
    // The screen opens with focus on the bag's grid, not on a tile, so no
    // ring shows until the keyboard is used: the first arrow picks slot 1.
    if (/^(Arrow|Enter$| $)/.test(event.key)) {
      event.preventDefault();
      tileOf({ side: 'bag', slot: 1 })?.focus();
    }
    return;
  }
  if (event.key === 'ContextMenu' || (event.key === 'F10' && event.shiftKey)) {
    event.preventDefault();
    const box = tileOf(focused).getBoundingClientRect();
    openMenu(focused, { x: box.left + box.width / 2, y: box.top + box.height / 2 });
    return;
  }
  if (event.key === 'Enter' || event.key === ' ') {
    event.preventDefault();
    const step = pressKey(focused, { shift: event.shiftKey, ctrl: event.ctrlKey, alt: event.altKey });
    if (focused.side === 'bag' && stackAt(S.bag, focused.slot)) S.selected = focused;
    act(step.action);
    render();
    return;
  }
  const box = focused.side === 'bag' ? S.bag : S.panel;
  const next = arrowSlot(focused.slot, event.key, columnsFor(box.slotLimit, S.look), box.slotLimit);
  if (next !== focused.slot) {
    event.preventDefault();
    hideTip();
    if (S.drag.phase === 'picked') {
      S.hover = { side: focused.side, slot: next };
      render();
    }
    tileOf({ side: focused.side, slot: next })?.focus();
  }
});

for (const grid of [el.grid, el.otherGrid]) {
  grid.addEventListener('scroll', () => {
    hideTip();
    more(grid);
  }, { passive: true });
  grid.addEventListener('contextmenu', (event) => {
    event.preventDefault();
    const at = atOf(event.target);
    if (!at || at.side !== 'bag') return;
    if (S.drag.phase !== 'idle') cancelDrag();
    S.selected = at;
    render();
    openMenu(at, { x: event.clientX, y: event.clientY });
  });
}

el.use.addEventListener('click', () => useSelected());
el.give.addEventListener('click', () => giveSelected());
el.close.addEventListener('click', () => requestClose());
el.helpToggle.addEventListener('click', () => showHelp(el.help.hidden));
window.addEventListener('pointerdown', (event) => {
  if (!el.help.hidden && !el.help.contains(event.target) && !el.helpToggle.contains(event.target)) showHelp(false);
}, true);
el.amount.addEventListener('input', () => {
  const n = parseAmount(el.amount.value);
  if (el.amount.value !== '' && n !== null && String(n) !== el.amount.value) el.amount.value = String(n);
});

drawIcons();
initDrag({ act, amount, hideTip });
initDrawer();
initTools({ run: runAll, refuse });
window.addEventListener('resize', fit);
initOverlays({
  menu(value, at) {
    if (value === 'split') openSplit(at.slot);
    else if (value === 'use') useSelected(at);
    else if (value === 'give') giveSelected(at);
    else if (value === 'drop') quick(at, false);
    else if (value === 'serial') copySerial(at);
    else if (value === 'open') openItem(at);
    else if (value === 'lock') toggleLock(at.slot);
    else if (value.startsWith('button:')) pressButton(at, Number(value.slice(7)));
    else if (value === 'unload') strip(at, '');
    else if (value.startsWith('detach:')) strip(at, value.slice(7));
  },
  amount(from, to, n) {
    drop(from, to, 'pick', n);
  },
  choose(token, value) {
    if (token && value !== null) {
      post('giveTo', { token, choice: value });
    } else {
      unmark(); // the chooser was put away: nothing is given
      say('');
      render();
    }
  },
  confirm(token) {
    post('buyConfirm', { token });
  },
  refuse,
});

// ------------------------------------------------------------ messages

/** Take a change of the confirmed state, and draw it. */
function rebase(change) {
  const before = S.info;
  S.base = Object.freeze({ ...S.base, ...change });
  if (S.wait?.settled) S.wait = null;
  refresh();
  if (S.drag.phase !== 'idle' && before.kind !== S.info.kind) cancelDrag(); // the panel it came from or goes to is gone
}

/** A numbered move's answer. */
function answered(r) {
  const { base, queue, failed } = settle(S.base, S.queue, r);
  S.queue = queue;
  rebase(base);
  if (failed) {
    tileOf(failed.from)?.flash();
    sound('refuse');
  }
}

/** The answer to a gift, a purchase or a use. */
function ended(r) {
  if (r?.pending || !S.wait || r?.kind === 'use') return;
  S.wait = r?.ok ? { ...S.wait, settled: true } : null;
  if (r?.kind === 'purchase') S.wait = null;
  refresh();
}

function openWith(message) {
  settleUi();
  makeWay();
  showHelp(false);
  if (message.items) S.items = normalizeItems(message.items); // sent once, and after a change
  S.currencies = message.currencies && typeof message.currencies === 'object' ? message.currencies : {};
  S.closeKeys = Array.isArray(message.closeKeys) ? message.closeKeys.filter((k) => typeof k === 'string') : [];
  S.owner = label(message.view?.owner, 64);
  S.locked = (Array.isArray(message.locked) ? message.locked : []).filter((n) => Number.isInteger(n) && n >= 1 && n <= 64);
  S.queue = [];
  S.wait = null;
  S.drag = idleDrag();
  clearSearch();
  const { info, box } = normalizePanel(message.panel);
  rebase({ bag: applyView(emptyBag(), message.view), panel: box, info });
  el.amount.value = '';
  render();
  showScreen(fit);
  sound('open');
  requestAnimationFrame(() => el.grid.focus({ preventScroll: true }));
}

/** The look and what it names: `{ look, categories, rarities }`. */
function takeLook(message) {
  setLook(message.look);
  S.categories = (Array.isArray(message.categories) ? message.categories : [])
    .filter((c) => typeof c?.id === 'string' && typeof c?.label === 'string').slice(0, 16);
  S.rarities = new Map(Object.entries(message.rarities ?? {})
    .filter(([, r]) => typeof r?.label === 'string')
    .map(([id, r]) => [id, { label: r.label, colour: /^#[0-9a-f]{6}$/i.test(r.colour ?? '') ? r.colour : null }]));
  if (el.app.hidden) return;
  render();
  fit();
}

listen((message) => {
  switch (message.type) {
    case 'look':
      takeLook(message);
      break;
    case 'pictures':
      setPictures(message.pictures);
      FAILED.clear();
      if (!el.app.hidden) render();
      break;
    case 'open':
      openWith(message);
      break;
    case 'view':
      rebase({ bag: applyView(S.base.bag, message.view) });
      render();
      break;
    case 'delta':
      rebase({ bag: applyDelta(S.base.bag, message.delta) });
      render();
      break;
    case 'panel': {
      const { info, box } = normalizePanel(message.panel, S.base.panel);
      rebase({ info, panel: box });
      render();
      break;
    }
    case 'result': {
      const r = message.result;
      if (Number.isInteger(r?.seq)) answered(r);
      else ended(r);
      const said = resultToast(r);
      say(said.tone === 'wait' ? said.text : '', said.tone === 'wait' ? 'wait' : 'ok');
      render();
      break;
    }
    case 'chooser':
      say('');
      openChooser(message.chooser);
      break;
    case 'confirm':
      openConfirm(message.confirm);
      break;
    case 'close':
      hide();
      break;
    case 'using':
      S.using = message.using === true;
      if (!el.app.hidden) render();
      break;
    case 'hotbar':
      hotbar(message.hotbar);
      break;
    case 'changes':
      changes(message.changes);
      break;
    case 'notice':
      notice(message.notice);
      break;
    default:
      break;
  }
});

post('ready');
