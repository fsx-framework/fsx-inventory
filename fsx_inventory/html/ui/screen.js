// SPDX-License-Identifier: Apache-2.0
// Showing and hiding the screen. It is painted in full first, too faint to
// see, and only then comes in: nothing is drawn on the way.

import { el, S } from './state.js';
import { lasting } from './look.js';

const READY_MS = 200; // the longest wait for pictures before the screen shows
const FAINT = '0.01';
const EASE = 'cubic-bezier(0.22, 1, 0.36, 1)';

/** Where the deck, the bag and the other board come from, by effect. */
const FROM = Object.freeze({
  rise: { deck: 'translateY(1.75em) scale(0.98)' },
  zoom: { deck: 'scale(0.9)' },
  slide: { bag: 'translateX(-9em)', other: 'translateX(9em)' },
  unfold: { bag: 'rotateY(65deg)', other: 'rotateY(-65deg)' },
  fade: {},
  off: {},
});

let shown = null; // the opening or closing under way

function stop() {
  for (const node of [el.app, el.deck, el.bag, el.other]) for (const a of node.getAnimations()) a.cancel();
  shown = null;
}

const frame = () => new Promise((done) => { requestAnimationFrame(done); });
const wait = (ms) => new Promise((done) => { setTimeout(done, ms); });

async function painted() {
  const tiles = [...el.deck.querySelectorAll('inv-tile:not([state="empty"])')];
  await Promise.race([Promise.all(tiles.map((tile) => tile.ready())), wait(READY_MS)]);
  await frame();
  await frame();
}

/** Bring the parts in from (or out to) where the effect says. */
function travel(ms, out) {
  const from = FROM[S.look['effects.open']];
  for (const [part, transform] of Object.entries(from)) {
    const node = el[part];
    // A board keeps its own turn: the way there is put in front of it.
    const own = getComputedStyle(node).transform;
    const away = { transform: own === 'none' ? transform : `${transform} ${own}`, offset: out ? 1 : 0 };
    node.animate([away], { duration: ms, easing: out ? 'ease-in' : EASE, fill: out ? 'forwards' : 'none' });
  }
}

export async function showScreen(ready) {
  stop();
  el.ghost.hidden = true;
  const ms = S.look['effects.open'] === 'off' ? 0 : lasting(320);
  const token = {};
  shown = token;
  el.app.style.opacity = ms === 0 ? '' : FAINT;
  el.app.hidden = false;
  ready();
  if (ms === 0) return;
  await painted();
  if (shown !== token) return; // closed or opened again meanwhile
  el.app.style.opacity = '';
  el.app.animate([{ opacity: FAINT }, { opacity: 1 }], { duration: Math.round(ms * 0.6), easing: 'ease-out' });
  travel(ms, false);
}

/** The way back, quicker; the screen is hidden (and unpainted) after it. */
export function hideScreen() {
  stop();
  el.app.style.opacity = '';
  const ms = S.look['effects.open'] === 'off' ? 0 : lasting(150);
  if (ms === 0 || el.app.hidden) {
    el.app.hidden = true;
    return;
  }
  const out = el.app.animate([{ opacity: 0, offset: 1 }], { duration: ms, easing: 'ease-in', fill: 'forwards' });
  travel(ms, true);
  shown = out;
  out.finished.then(() => {
    if (shown !== out) return; // opened again meanwhile
    el.app.hidden = true;
    stop();
  }, () => {});
}
