// SPDX-License-Identifier: Apache-2.0
// The line icons of the page's own buttons, drawn on a 24 by 24 grid.

const NS = 'http://www.w3.org/2000/svg';
const PATHS = Object.freeze({
  search: 'M10.5 4a6.5 6.5 0 1 0 0 13 6.5 6.5 0 0 0 0-13zM15.5 15.5 20 20',
  sort: 'M4 7h12M4 12h8M4 17h4M18 9v9m0 0 2.6-2.6M18 18l-2.6-2.6',
  take: 'M12 4v10m0 0 4-4m-4 4-4-4M4 19h16',
  store: 'M12 15V5m0 0 4 4m-4-4L8 9M4 19h16',
  look: 'M4 7h9m5 0h2M4 17h2m5 0h9M15.5 4.7a2.3 2.3 0 1 0 0 4.6 2.3 2.3 0 0 0 0-4.6zM8.5 14.7a2.3 2.3 0 1 0 0 4.6 2.3 2.3 0 0 0 0-4.6z',
  keys: 'M3.5 7h17v10h-17zM7 10.5h.01M10.3 10.5h.01M13.6 10.5h.01M17 10.5h.01M8 14h8',
  close: 'M6 6l12 12M18 6 6 18',
});

/** An icon as an SVG element. */
export function lineIcon(name) {
  const svg = document.createElementNS(NS, 'svg');
  svg.setAttribute('viewBox', '0 0 24 24');
  svg.setAttribute('class', 'line-icon');
  svg.setAttribute('aria-hidden', 'true');
  const path = document.createElementNS(NS, 'path');
  path.setAttribute('d', PATHS[name] ?? '');
  svg.append(path);
  return svg;
}

/** Put the icon named in `data-icon` in front of every such button. */
export function drawIcons(root = document) {
  for (const node of root.querySelectorAll('[data-icon]')) node.prepend(lineIcon(node.dataset.icon));
}
