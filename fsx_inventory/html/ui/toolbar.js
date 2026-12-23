// SPDX-License-Identifier: Apache-2.0
// Search, categories and the buttons that move many stacks at once.

import { presentCategories, sortPlan, storeMatching, takeAll } from '../lib/tools.js';
import { el, panels, S } from './state.js';
import { render } from './view.js';

let hooks = { run: () => {}, refuse: () => {} };
let drawn = ''; // the categories the chips stand for

function choose(category) {
  S.filter = { ...S.filter, category };
  render();
  drawTools();
}

function chip(label, id) {
  const button = document.createElement('button');
  button.type = 'button';
  button.className = 'chip';
  button.dataset.id = id ?? '';
  button.textContent = label;
  button.addEventListener('click', () => choose(id));
  return button;
}

/** The chips of what is there now, and which buttons make sense. */
export function drawTools() {
  const look = S.look;
  const list = look['tools.categories'] ? presentCategories([S.bag, S.panel], S.items, S.categories) : [];
  const key = list.map((c) => `${c.id}:${c.label}`).join('|');
  if (key !== drawn) {
    drawn = key;
    el.categories.replaceChildren(...(list.length > 1 ? [chip('All', null), ...list.map((c) => chip(c.label, c.id))] : []));
  }
  if (S.filter.category !== null && !list.some((c) => c.id === S.filter.category)) {
    S.filter = { ...S.filter, category: null };
    render();
  }
  for (const node of el.categories.children) node.setAttribute('aria-pressed', String(node.dataset.id === (S.filter.category ?? '')));
  const holds = S.info.kind !== 'shop' && S.info.kind !== 'person' && !S.info.empty;
  el.sortBag.hidden = !look['tools.sort'];
  el.sortOther.hidden = !look['tools.sort'] || !holds;
  el.take.hidden = !look['tools.all'] || !holds;
  el.store.hidden = !look['tools.all'] || !holds;
  el.take.disabled = S.panel.slotsUsed === 0;
}

/** Empty the search: the screen opened again. */
export function clearSearch() {
  S.filter = { text: '', category: null };
  el.search.value = '';
}

function sort(side) {
  const out = sortPlan(panels(), side, S.items, S.categories, S.locked);
  if ('error' in out) hooks.refuse(out.error);
  else hooks.run(out.plan);
}

function many(out) {
  if ('error' in out) hooks.refuse(out.error);
  else hooks.run(out.plan);
}

/** `run(plan)` sends a list of moves; `refuse(code)` says why there is none. */
export function initTools(h) {
  hooks = { ...hooks, ...h };
  el.search.addEventListener('input', () => {
    S.filter = { ...S.filter, text: el.search.value };
    render();
  });
  el.sortBag.addEventListener('click', () => sort('bag'));
  el.sortOther.addEventListener('click', () => sort('panel'));
  el.take.addEventListener('click', () => many(takeAll(panels(), S.items)));
  el.store.addEventListener('click', () => many(storeMatching(panels(), S.items, S.locked)));
}
