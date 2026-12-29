// SPDX-License-Identifier: Apache-2.0
// How the screen looks, from the settings of settings.json: checked values
// with a default for each, the style they turn into, and the scale that
// makes the boards fit any screen. Pure.

const COLOUR = /^#[0-9a-f]{6}$/i;

const NUMBERS = Object.freeze({
  'size.columns': [5, 4, 10], 'size.rows': [5, 3, 8], 'size.tile': [115, 60, 150], 'size.gap': [8, 0, 24], 'size.text': [100, 80, 140],
  'look.opacity': [74, 0, 100], 'look.corners': [10, 0, 28], 'look.tilt': [7, 0, 25], 'look.lean': [2, 0, 20], 'look.backdrop': [45, 0, 100],
  'tile.picture': [70, 40, 100], 'effects.speed': [100, 50, 200], 'sound.volume': [35, 0, 100],
  'hotbar.bottom': [8.5, 0, 90],
});
const CHOICES = Object.freeze({
  'look.layout': ['centre', 'edges', 'side'],
  'look.tile': ['glass', 'solid', 'clear', 'outline'],
  'tile.rarity': ['light', 'line', 'off'],
  'effects.open': ['rise', 'unfold', 'slide', 'zoom', 'fade', 'off'],
  'effects.hover': ['lift', 'light', 'turn', 'off'],
});
const SWITCHES = Object.freeze({
  'tile.names': true, 'tile.weights': true, 'effects.performance': false, 'sound.enabled': true,
  'tools.search': true, 'tools.categories': true, 'tools.sort': true, 'tools.all': true, 'tools.locks': true,
});

const at = (raw, key) => key.split('.').reduce((v, step) => (v !== null && typeof v === 'object' ? v[step] : undefined), raw);

/**
 * The look as one frozen object keyed like settings.json. What is missing
 * or makes no sense takes its default.
 */
export function normalizeLook(raw) {
  const out = {};
  for (const [key, [fallback, min, max]] of Object.entries(NUMBERS)) {
    const v = at(raw, key);
    out[key] = typeof v === 'number' && v >= min && v <= max ? v : fallback;
  }
  for (const [key, list] of Object.entries(CHOICES)) out[key] = list.includes(at(raw, key)) ? at(raw, key) : list[0];
  for (const [key, fallback] of Object.entries(SWITCHES)) out[key] = typeof at(raw, key) === 'boolean' ? at(raw, key) : fallback;
  const accent = at(raw, 'look.accent');
  out['look.accent'] = COLOUR.test(accent ?? '') ? accent : '';
  return Object.freeze(out);
}

const px = (n) => `${+(n / 16).toFixed(4)}em`;

/** The custom properties of a look. Lengths are in em, so one font size scales the screen. */
export function lookProperties(look) {
  const flat = look['effects.performance'];
  return {
    '--tile': px(look['size.tile']),
    '--gap': px(look['size.gap']),
    '--rows': String(look['size.rows']),
    '--text': String(look['size.text'] / 100),
    '--sheet': String(look['look.opacity'] / 100),
    '--corner': px(look['look.corners']),
    '--tilt': `${flat ? 0 : look['look.tilt']}deg`,
    '--lean': `${flat ? 0 : look['look.lean']}deg`,
    '--shade': String(look['look.backdrop'] / 100),
    '--picture': `${look['tile.picture']}%`,
    '--hotbar': `${look['hotbar.bottom']}vh`,
  };
}

/** The attributes that choose a look's styles. */
export function lookFlags(look) {
  const flat = look['effects.performance'];
  return {
    layout: look['look.layout'], tile: look['look.tile'], rarity: look['tile.rarity'],
    hover: flat ? 'off' : look['effects.hover'], names: look['tile.names'] ? 'on' : 'off',
    weights: look['tile.weights'] ? 'on' : 'off', flat: flat ? 'on' : 'off',
  };
}

const MARGIN = 0.94; // the share of the screen the boards may take
const SIDE = 0.55; // and of its width on one side, beside the character

/**
 * The scale that makes a screen of `width` by `height` pixels, measured at
 * scale 1, fit `view`. Never larger than 1.
 */
export function fitScale(size, view, layout = 'centre') {
  if (!(size.width > 0) || !(size.height > 0)) return 1;
  const scale = Math.min(1, (view.width * (layout === 'side' ? SIDE : MARGIN)) / size.width, (view.height * MARGIN) / size.height);
  return Math.max(0.35, Math.floor(scale * 1000) / 1000);
}

/** Grid columns for a container: the setting, or fewer for fewer slots. */
export function columnsFor(slotLimit, look) {
  return Math.max(1, Math.min(slotLimit || 1, look['size.columns']));
}

/** Rows both boards show: what the longer one needs, at most the setting. */
export function rowsFor(limits, look) {
  const need = Math.max(...limits.map((n) => Math.ceil((n || 1) / columnsFor(n, look))));
  return Math.max(1, Math.min(need, look['size.rows']));
}
