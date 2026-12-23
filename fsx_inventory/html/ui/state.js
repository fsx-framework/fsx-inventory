// SPDX-License-Identifier: Apache-2.0
// The page's elements and its one state object, shared by the ui modules.
// `base` is what the server confirmed; `bag`, `panel` and `info` are that with
// the moves on their way drawn on it (`refresh`).

import { emptyBag, idleDrag, markSlots } from '../lib/grid.js';
import { normalizeLook } from '../lib/look.js';
import { normalizePanel } from '../lib/panels.js';
import { lateSlots, replay } from '../lib/predict.js';

export const LATE_MS = 700; // a move without an answer for longer shows that it waits

const $ = (id) => document.getElementById(id);

export const el = {
  app: $('app'),
  deck: $('deck'),
  bag: $('bag'),
  grid: $('grid'),
  weight: $('weight'),
  slots: $('slots'),
  status: $('status'),
  other: $('other'),
  otherGrid: $('other-grid'),
  otherWeight: $('other-weight'),
  otherSlots: $('other-slots'),
  otherNote: $('other-note'),
  bagTitle: $('bag-title'),
  otherTitle: $('other-title'),
  controls: $('controls'),
  toolbar: $('toolbar'),
  searchBox: $('search-box'),
  search: $('search'),
  categories: $('categories'),
  sortBag: $('sort-bag'),
  sortOther: $('sort-other'),
  take: $('take'),
  store: $('store'),
  lookToggle: $('look-toggle'),
  drawer: $('drawer'),
  drawerBody: $('drawer-body'),
  drawerClose: $('drawer-close'),
  drawerReset: $('drawer-reset'),
  selection: $('selection'),
  amount: $('amount'),
  use: $('use'),
  give: $('give'),
  close: $('close'),
  ghost: $('ghost'),
  tip: $('tip'),
  menu: $('menu'),
  splitLayer: $('split-layer'),
  split: $('split'),
  splitWhat: $('split-what'),
  splitOut: $('split-out'),
  range: $('split-range'),
  splitAmount: $('split-amount'),
  chooseLayer: $('choose-layer'),
  chooser: $('chooser'),
  confirmLayer: $('confirm-layer'),
  confirm: $('confirm'),
  hotbar: $('hotbar'),
  changes: $('changes'),
  help: $('help'),
  helpToggle: $('help-toggle'),
  toasts: $('toasts'),
};

const blank = normalizePanel({ kind: 'ground', empty: true });

export const S = {
  base: Object.freeze({ bag: emptyBag(), panel: blank.box, info: blank.info }),
  queue: [], // the moves on their way, oldest first
  seq: 0, // the last move's number
  wait: null, // { bag: [slots], panel: [slots], settled }: a gift or a purchase
  bag: emptyBag(),
  panel: blank.box,
  info: blank.info,
  items: new Map(),
  currencies: {},
  closeKeys: [],
  owner: null,
  drag: idleDrag(),
  hover: null, // { side, slot } under the pointer while dragging
  selected: null, // { side: 'bag', slot } chosen for Use and Give
  using: false,
  look: normalizeLook(null),
  filter: { text: '', category: null },
  categories: [], // [{ id, label }], in the order of sorting
  rarities: new Map(), // id -> { label, colour }
  locked: [], // the bag's locked slots
};

/** Draw the moves on their way on what the server confirmed. */
export function refresh() {
  const shown = replay(S.base, S.queue, S.items);
  const late = lateSlots(S.queue, performance.now(), LATE_MS);
  S.bag = markSlots(shown.bag, [...(S.wait?.bag ?? []), ...late.bag]);
  S.panel = markSlots(shown.panel, [...(S.wait?.panel ?? []), ...late.panel]);
  S.info = shown.info;
}

/** The panels as the pure functions take them. */
export function panels() {
  return { bag: S.bag, panel: S.panel, info: S.info };
}

/** Set an attribute only when it changes; null removes it. */
export function set(node, name, value) {
  if (value === null || value === undefined) {
    if (node.hasAttribute(name)) node.removeAttribute(name);
  } else if (node.getAttribute(name) !== String(value)) {
    node.setAttribute(name, String(value));
  }
}

/** A duration token in milliseconds (0 for reduced motion). */
export function durationOf(token) {
  const ms = Number.parseFloat(getComputedStyle(document.documentElement).getPropertyValue(token));
  return Number.isFinite(ms) ? ms : 0;
}

export const reducedMotion = matchMedia('(prefers-reduced-motion: reduce)');
