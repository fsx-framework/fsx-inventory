// SPDX-License-Identifier: Apache-2.0
// The player's own settings. The client script says what may be set
// (settings.json, less what the owner locked) and keeps the choices; this
// draws them and asks for each change, which comes back as a new look.

import { post } from 'fsx-lib/lib/nui.js';
import { rangeFill } from 'fsx-lib/lib/meter.js';
import { fit, lasting, sound } from './look.js';
import { el, S } from './state.js';

const SWATCHES = ['#cb0219', '#e2622b', '#d9a521', '#3fa35b', '#1f9e9a', '#2f7fe0', '#7b5be0', '#d2559b', '#f5f5f6'];
let sending = null; // the last change of a slider, sent once per moment

function part(tag, className, text) {
  const node = document.createElement(tag);
  if (className) node.className = className;
  if (text !== undefined) node.textContent = text;
  return node;
}

async function ask(change) {
  const reply = await post('setting', change);
  if (reply.ok && change.all) draw(reply.view);
}

function later(key, value) {
  if (sending) clearTimeout(sending.timer);
  if (sending && sending.key !== key) ask({ key: sending.key, value: sending.value });
  sending = { key, value, timer: setTimeout(() => {
    sending = null;
    ask({ key, value });
  }, 40) };
}

function slider(def) {
  const row = part('label', 'set');
  const out = part('output', '');
  const input = part('input', 'fsx-range');
  Object.assign(input, { type: 'range', min: def.min, max: def.max, step: def.step ?? 1, value: def.value });
  const unit = def.unit ? (/^[%\u00b0]$/.test(def.unit) ? def.unit : ` ${def.unit}`) : '';
  const show = () => {
    out.textContent = `${input.value}${unit}`;
    input.style.setProperty('--fill', String(rangeFill(Number(input.value), def.min, def.max)));
  };
  input.addEventListener('input', () => {
    show();
    later(def.key, Number(input.value));
  });
  input.addEventListener('change', () => { if (def.key.startsWith('sound.')) setTimeout(() => sound('drop'), 90); });
  show();
  row.append(part('span', '', def.label), out, input);
  return row;
}

function toggle(def) {
  const row = part('label', 'set');
  const input = part('input', 'switch');
  input.type = 'checkbox';
  input.checked = def.value === true;
  input.addEventListener('change', () => ask({ key: def.key, value: input.checked }));
  row.append(part('span', '', def.label), input);
  return row;
}

/** A row of buttons, one of them pressed. */
function picks(def, choices, make) {
  const row = part('div', 'set set-wide');
  const list = part('div', 'picks');
  list.setAttribute('role', 'group');
  list.setAttribute('aria-label', def.label);
  const buttons = choices.map((choice) => {
    const button = make(choice);
    button.type = 'button';
    button.setAttribute('aria-pressed', String(choice.value === def.value));
    button.addEventListener('click', () => {
      for (const b of buttons) b.setAttribute('aria-pressed', String(b === button));
      ask({ key: def.key, value: choice.value });
    });
    return button;
  });
  list.append(...buttons);
  row.append(part('span', '', def.label), list);
  return row;
}

const options = (def) => picks(def, def.options ?? [], (o) => part('button', 'pick', o.label));

function colours(def) {
  const own = def.auto ? [{ value: '', label: 'Server' }] : [];
  return picks(def, [...own, ...SWATCHES.map((value) => ({ value }))], (c) => {
    if (c.label) return part('button', 'pick', c.label);
    const button = part('button', 'pick swatch');
    button.style.background = c.value;
    button.setAttribute('aria-label', c.value);
    return button;
  });
}

const ROWS = Object.freeze({ number: slider, boolean: toggle, select: options, colour: colours });

function draw(view) {
  const groups = Array.isArray(view?.groups) ? view.groups : [];
  el.drawerBody.replaceChildren(...groups.flatMap((g) => {
    const rows = g.settings.filter((s) => ROWS[s.type]).map((s) => ROWS[s.type](s));
    return rows.length ? [part('h3', '', g.label), ...rows] : [];
  }));
}

export async function openDrawer() {
  const reply = await post('setting', {});
  if (!reply.ok || el.app.hidden) return;
  draw(reply.view);
  el.drawer.hidden = false;
  el.app.classList.add('has-drawer');
  fit();
  const ms = lasting(220);
  if (ms) el.drawer.animate([{ transform: 'translateX(100%)' }, { transform: 'none' }], { duration: ms, easing: 'cubic-bezier(0.22, 1, 0.36, 1)' });
}

export function closeDrawer() {
  if (el.drawer.hidden) return;
  el.drawer.hidden = true;
  el.app.classList.remove('has-drawer');
  fit();
}

export function initDrawer() {
  el.lookToggle.addEventListener('click', () => (el.drawer.hidden ? openDrawer() : closeDrawer()));
  el.drawerClose.addEventListener('click', () => closeDrawer());
  el.drawerReset.addEventListener('click', () => ask({ all: true }));
}
