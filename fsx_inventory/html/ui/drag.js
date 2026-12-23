// SPDX-License-Identifier: Apache-2.0
// Dragging across both panels: press, drag past a threshold, release on a
// tile of either grid, or on the Use or Give button. A press without a
// drag is a click (lib/panels.js says what it does). The ghost
// follows the pointer and leans into the motion, then glides into its
// target. Pointer moves are folded into one animation frame each; the
// window listeners exist only while a drag is under way.

import { idleDrag, movePointer } from '../lib/grid.js';
import { ghostTransform, nextTilt } from '../lib/ghost.js';
import { dropProblem, enterAt, offerAt, pickable, pressAt, quantityFor, releaseAt } from '../lib/panels.js';
import { itemImage } from '../lib/item-images.js';
import { stackMass } from '../lib/weights.js';
import { lasting, sound } from './look.js';
import { el, panels, reducedMotion, S, set } from './state.js';
import { atOf, atPoint, money, render, tileOf } from './view.js';

let frame = 0; // the requested animation frame while dragging
let pointer = null; // the latest pointer position while dragging
let motion = { tilt: 0, x: 0, t: 0, size: 0 };
let tracking = false; // window pointer listeners attached
let landing = null; // the ghost's flight into its slot after a drop
let hooks = { act: () => {}, amount: () => null, hideTip: () => {} };

function track(on) {
  if (on === tracking) return;
  tracking = on;
  const method = on ? 'addEventListener' : 'removeEventListener';
  window[method]('pointermove', onPointerMove);
  window[method]('pointerup', onPointerUp);
  window[method]('pointercancel', cancelDrag);
}

/** How many units the current drag carries, for the ghost's badge. */
function carried(from, mode) {
  const source = pickable(panels(), from);
  const shop = from.side === 'panel' && S.info.kind === 'shop';
  return quantityFor(source, mode === 'pick' ? 'all' : mode, hooks.amount(), undefined, shop);
}

function startGhost() {
  landing?.cancel();
  landing = null;
  const from = S.drag.from;
  const source = pickable(panels(), from);
  const tile = tileOf(from);
  if (!source || !tile) return;
  const n = carried(from, S.drag.mode);
  const offer = from.side === 'panel' ? offerAt(S.info, from.slot) : null;
  set(el.ghost, 'item', source.itemId);
  set(el.ghost, 'label', source.label);
  set(el.ghost, 'quantity', n);
  set(el.ghost, 'icon', S.items.get(source.itemId)?.icon);
  set(el.ghost, 'image', itemImage(source.itemId));
  set(el.ghost, 'weight', offer ? null : stackMass({ ...source, quantity: n }, S.items));
  set(el.ghost, 'note', offer ? money(offer.unitPrice, offer.currency) : null);
  el.ghost.hidden = false;
  motion = { tilt: 0, x: S.drag.x, t: performance.now(), size: el.ghost.offsetWidth };
  el.ghost.style.transform = ghostTransform(S.drag.x, S.drag.y, motion.size, 0, reducedMotion.matches);
  el.ghost.classList.add('is-dragging');
  sound('pick');
}

export function stopGhost() {
  el.ghost.hidden = true;
  el.ghost.classList.remove('is-dragging');
  if (frame) cancelAnimationFrame(frame);
  frame = 0;
  pointer = null;
}

/**
 * After a release, the ghost glides from the pointer into `at` and
 * straightens, or back to where it came from. Nothing to land on, or
 * reduced motion: it simply goes.
 */
function landGhost(at) {
  const tile = !at || el.ghost.hidden ? null : tileOf(at);
  const ms = lasting(130);
  if (!tile || ms === 0) {
    stopGhost();
    return;
  }
  if (frame) cancelAnimationFrame(frame);
  frame = 0;
  pointer = null;
  const r = tile.getBoundingClientRect();
  const left = Math.round(r.left + r.width / 2 - motion.size / 2);
  const top = Math.round(r.top + r.height / 2 - motion.size / 2);
  const flight = el.ghost.animate([
    { transform: el.ghost.style.transform, opacity: 1 },
    { transform: `translate3d(${left}px, ${top}px, 0) perspective(40rem) rotateY(0deg) rotateZ(0deg) scale(1)`, opacity: 0.35 },
  ], { duration: ms, easing: 'cubic-bezier(0.2, 0, 0, 1)' });
  landing = flight;
  flight.finished.then(() => {
    if (landing !== flight) return; // a new drag took the ghost
    landing = null;
    stopGhost();
  }, () => {});
}

/** Where a release sends the ghost: the target if it can go there, else home. */
function landingAt(action, from) {
  if (!action || action.type !== 'drop') return from;
  if (action.mode === 'pick') return action.to;
  return dropProblem(panels(), action.from, action.to, action.mode === 'all') ? action.from : action.to;
}

/** One animation frame of a drag: read (hit-test) first, then write. */
function onFrame(now) {
  frame = 0;
  if (!pointer) return;
  const { x, y } = pointer;
  const before = S.drag.phase;
  S.drag = movePointer(S.drag, { x, y });
  const over = atPoint(x, y);
  aim(S.drag.phase === 'drag' ? controlAt(x, y) : null);
  if (S.drag.phase === 'drag') {
    if (before !== 'drag') {
      hooks.hideTip();
      startGhost();
    }
    motion.tilt = nextTilt(motion.tilt, x - motion.x, now - motion.t, reducedMotion.matches);
    motion.x = x;
    motion.t = now;
    el.ghost.style.transform = ghostTransform(x, y, motion.size, motion.tilt, reducedMotion.matches);
    if (motion.tilt !== 0) frame = requestAnimationFrame(onFrame); // let the lean settle
  }
  const moved = (over?.side !== S.hover?.side) || (over?.slot !== S.hover?.slot);
  if (moved || before !== S.drag.phase) {
    S.hover = over;
    render();
  }
}

function onPointerMove(event) {
  pointer = { x: event.clientX, y: event.clientY };
  if (!frame) frame = requestAnimationFrame(onFrame);
}

/** The Use or Give button under the pointer that takes the dragged stack, or null. */
function controlAt(x, y) {
  if (S.drag.from?.side !== 'bag') return null;
  const button = document.elementFromPoint(x, y)?.closest('#use, #give');
  return button && !button.hasAttribute('disabled') ? button : null;
}

function aim(button) {
  for (const b of [el.use, el.give]) b.classList.toggle('is-target', b === button);
}

function onPointerUp(event) {
  if (S.drag.phase !== 'press' && S.drag.phase !== 'drag') return;
  const from = S.drag.from;
  const button = S.drag.phase === 'drag' ? controlAt(event.clientX, event.clientY) : null;
  const step = button ? { drag: idleDrag(), action: { type: button.id, at: from } } : releaseAt(S.drag, atPoint(event.clientX, event.clientY));
  aim(null);
  S.drag = step.drag;
  landGhost(landingAt(step.action, from));
  S.hover = null;
  track(false);
  hooks.act(step.action);
  render();
}

export function cancelDrag() {
  S.drag = idleDrag();
  S.hover = null;
  aim(null);
  stopGhost();
  track(false);
  render();
}

/** The pointer goes down on a tile: may become a drag or a click. */
function press(at, point, mods, pointerEvent) {
  const step = pressAt(S.drag, panels(), at, point, mods);
  S.drag = step.drag;
  if (S.drag.phase === 'press' && pointerEvent) {
    // Keep the pointer's moves and release even if it leaves the frame.
    try { pointerEvent.target.setPointerCapture(pointerEvent.pointerId); } catch { /* window listeners still apply */ }
  }
  track(S.drag.phase !== 'idle');
  return step;
}

/** Keyboard: Enter on a tile picks it, Enter on another places it. */
export function pressKey(at, mods) {
  const step = enterAt(S.drag, panels(), at, mods);
  S.drag = step.drag;
  return step;
}

/**
 * Wire the grids. `act(action)` runs a drag's outcome; `amount()` reads
 * the typed amount; `hideTip()` puts the tooltip away.
 */
export function initDrag(h) {
  hooks = { ...hooks, ...h };
  for (const grid of [el.grid, el.otherGrid]) {
    grid.addEventListener('pointerdown', (event) => {
      if (event.button !== 0) return;
      if (S.drag.phase === 'picked') hooks.act({ type: 'cancel' }); // picked with Enter: a click puts it back
      if (S.drag.phase !== 'idle') cancelDrag();
      const at = atOf(event.target);
      if (!at) return;
      hooks.hideTip();
      const step = press(at, { x: event.clientX, y: event.clientY },
        { shift: event.shiftKey, ctrl: event.ctrlKey, alt: event.altKey }, event);
      if (at.side === 'bag' && pickable(panels(), at)) S.selected = at;
      hooks.act(step.action);
      render();
    });
  }
}
