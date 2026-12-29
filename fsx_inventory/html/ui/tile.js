// SPDX-License-Identifier: Apache-2.0
// <inv-tile>: one slot. Attributes: slot-number, item, label, quantity,
// weight (grams), hotkey, icon, image, note (a price), condition (0-100),
// ammo, rarity (a colour), locked, dim, and state: empty, pending, picked,
// held, target, invalid or ghost. Styled by css/tile.css; sizes are in em.

import { initials, pattern } from 'fsx-lib/lib/text.js';
import { tileText, wear } from 'fsx-lib/lib/tile.js';
import { iconFor, TINTS } from 'fsx-lib/lib/icons.js';
import { iconElement } from 'fsx-lib/components/icon.js';

const ATTRS = ['slot-number', 'item', 'label', 'quantity', 'weight', 'hotkey', 'icon', 'image', 'note', 'condition', 'ammo', 'rarity', 'locked', 'state'];
export const FAILED = new Set(); // pictures that did not load: not asked for again

function part(tag, name) {
  const node = document.createElement(tag);
  node.className = name;
  return node;
}

class InvTile extends HTMLElement {
  static get observedAttributes() { return ATTRS; }

  connectedCallback() {
    if (!this.$name) this.build();
    if (!this.hasAttribute('role')) this.setAttribute('role', 'gridcell');
    if (!this.hasAttribute('tabindex')) this.setAttribute('tabindex', '-1');
    this.draw();
  }

  build() {
    this.$face = part('div', 't-face');
    this.$light = part('i', 't-light');
    this.$art = part('div', 't-art');
    this.$pic = part('img', 't-pic');
    Object.assign(this.$pic, { alt: '', draggable: false, decoding: 'sync' });
    this.$pic.addEventListener('error', () => {
      const url = this.getAttribute('image');
      if (!url) return;
      FAILED.add(url);
      this.draw();
    });
    this.$count = part('b', 't-count');
    this.$mass = part('span', 't-mass');
    this.$name = part('span', 't-name');
    this.$key = part('span', 't-key');
    this.$wear = part('span', 't-wear');
    this.$bar = part('i', '');
    this.$wear.append(this.$bar);
    this.$face.append(this.$light, this.$art, this.$pic, this.$count, this.$mass, this.$name, this.$key, this.$wear, part('i', 't-lock'), part('i', 't-sweep'));
    this.append(this.$face);
  }

  // Several attributes usually change together: drawn once for them.
  attributeChangedCallback() {
    if (this.queued || !this.$name) return;
    this.queued = true;
    queueMicrotask(() => {
      this.queued = false;
      this.draw();
    });
  }

  /** Settles once the picture can be painted, or there is none. */
  ready() {
    const url = this.getAttribute('image');
    if (!url || FAILED.has(url) || !this.$pic) return Promise.resolve();
    this.draw();
    return this.$pic.decode().catch(() => {});
  }

  /** A short shake for a refused move. */
  flash() {
    if (matchMedia('(prefers-reduced-motion: reduce)').matches) return;
    const to = (x) => ({ transform: `translateX(${x}em)` });
    this.$face.animate([to(0), to(-0.3), to(0.3), to(-0.15), to(0)], { duration: 260, easing: 'ease-out' });
  }

  /** A small settle after something landed here. */
  land() {
    if (matchMedia('(prefers-reduced-motion: reduce)').matches) return;
    this.$face.animate([{ transform: 'scale(0.9)' }, { transform: 'scale(1.04)', offset: 0.6 }, { transform: 'scale(1)' }], { duration: 220, easing: 'ease-out' });
  }

  draw() {
    const a = Object.fromEntries(ATTRS.map((name) => [name, this.getAttribute(name)]));
    const text = tileText(a);
    this.$count.textContent = text.ammo === null ? text.quantity : String(text.ammo);
    this.$count.classList.toggle('is-ammo', text.ammo !== null);
    this.$count.classList.toggle('is-none', text.ammo === 0);
    this.$mass.textContent = text.note || text.weight;
    this.$mass.classList.toggle('is-price', text.note !== '');
    this.$name.textContent = text.name;
    this.$key.textContent = text.hotkey;
    this.$wear.hidden = text.condition === null;
    this.toggleAttribute('broken', text.condition === 0);
    if (text.condition !== null) {
      this.$wear.dataset.look = wear(text.condition);
      this.$bar.style.transform = `scaleX(${text.condition / 100})`;
    }
    if (a.rarity && !text.empty) this.style.setProperty('--rare', a.rarity);
    else this.style.removeProperty('--rare');
    this.drawArt(text.empty ? null : a);
    this.setAttribute('aria-label', this.spoken(a, text));
  }

  spoken(a, text) {
    const slot = `Slot ${a['slot-number'] ?? ''}${text.hotkey ? `, key ${text.hotkey}` : ''}`;
    if (text.empty) return `${slot}, empty`;
    const rest = [text.name, a.quantity, text.note || text.weight, text.ammo === null ? '' : `${text.ammo} rounds`,
      text.condition === null ? '' : text.condition === 0 ? 'broken' : `condition ${text.condition} %`, a.state === 'pending' ? 'waiting for the server' : ''];
    return [slot, ...rest.filter(Boolean)].join(', ');
  }

  /** The picture, else a drawn icon, else the initials; only when it changed. */
  drawArt(a) {
    const url = a?.image && !FAILED.has(a.image) ? a.image : null;
    const key = a ? `${a.item}|${a.icon ?? ''}|${a.label ?? ''}|${url ?? ''}` : '';
    if (key === this.artKey) return;
    this.artKey = key;
    this.$pic.hidden = url === null;
    this.$art.replaceChildren();
    if (url) {
      this.$pic.src = url;
      return;
    }
    this.$pic.removeAttribute('src');
    if (!a) return;
    const icon = iconFor(a.icon) ?? iconFor(a.item);
    if (icon) {
      this.$art.append(iconElement(icon.name));
      return;
    }
    const mono = part('span', 't-mono');
    mono.textContent = initials(a.label ?? a.item);
    mono.style.background = TINTS[pattern(a.item, TINTS.length)].fill;
    this.$art.append(mono);
  }
}

customElements.define('inv-tile', InvTile);
