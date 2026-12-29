// SPDX-License-Identifier: Apache-2.0
// Puts the look (lib/look.js) on the page: its properties, the attributes
// the styles choose by, the colour, and the scale that makes it fit.

import { pageAccent } from 'fsx-lib/theme.js';
import { fitScale, lookFlags, lookProperties, normalizeLook } from '../lib/look.js';
import { play } from '../lib/sound.js';
import { el, reducedMotion, S } from './state.js';

/** The boards as they are on the screen, turned: their outer edges. */
function outline() {
  const rects = [el.bag, el.other].map((node) => node.getBoundingClientRect());
  return { left: Math.min(...rects.map((r) => r.left)), right: Math.max(...rects.map((r) => r.right)) };
}

/** Scale the deck until both boards fit the screen. */
export function fit() {
  if (el.app.hidden) return;
  const root = document.documentElement;
  const size = (px) => root.style.setProperty('--em', `${px}px`);
  root.style.setProperty('--em', '1rem');
  const one = Number.parseFloat(getComputedStyle(root).fontSize);
  const width = [el.bag, el.controls, el.other].reduce((sum, node) => sum + node.offsetWidth, 0) + 6 * one;
  const height = Math.max(el.bag.offsetHeight, el.other.offsetHeight) + el.toolbar.offsetHeight + el.status.offsetHeight + 1.5 * one;
  const view = { width: el.deck.clientWidth, height: el.deck.clientHeight };
  let em = one * fitScale({ width, height }, view, S.look['look.layout']);
  size(em);
  // Look at the boards from between them, so both turn alike.
  el.deck.style.perspectiveOrigin = `${(el.bag.offsetLeft + el.other.offsetLeft + el.other.offsetWidth) / 2}px 50%`;
  // A turned board reaches further than its box: measure and correct.
  const deck = el.deck.getBoundingClientRect();
  const at = outline();
  const over = Math.max(deck.left - at.left, at.right - deck.right) + one;
  if (over > 0) {
    em *= Math.max(0.5, 1 - (2 * over) / view.width);
    size(em);
  }
}

/** Take a look from the settings: `{ size, look, tile, effects, sound, tools }`. */
export function setLook(raw) {
  S.look = normalizeLook(raw);
  const root = document.documentElement;
  for (const [name, value] of Object.entries(lookProperties(S.look))) root.style.setProperty(name, value);
  const { layout, ...flags } = lookFlags(S.look);
  el.deck.dataset.layout = layout;
  Object.assign(document.body.dataset, flags);
  pageAccent(S.look['look.accent']);
  el.searchBox.hidden = !S.look['tools.search'];
  el.categories.hidden = !S.look['tools.categories'];
  if (!S.look['tools.search']) S.filter = { ...S.filter, text: '' };
  if (!S.look['tools.categories']) S.filter = { ...S.filter, category: null };
}

/** Milliseconds of an effect that takes `ms` at normal speed; 0 for none. */
export function lasting(ms) {
  if (reducedMotion.matches || S.look['effects.performance']) return 0;
  return Math.round((ms * 100) / S.look['effects.speed']);
}

export function sound(name) {
  if (S.look['sound.enabled']) play(name, S.look['sound.volume'], window);
}
