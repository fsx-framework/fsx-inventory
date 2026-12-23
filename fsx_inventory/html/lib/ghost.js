// SPDX-License-Identifier: Apache-2.0
// The drag ghost's motion: it follows the pointer and leans into the
// direction it moves, like a card held by one corner, then settles. Pure:
// the page calls these once per animation frame while dragging.

const MAX_TILT = 14; // degrees
const SETTLE = 0.2; // share of the way to the target tilt per frame

/**
 * The next lean, in degrees, after the pointer moved `dx` pixels in `dt`
 * milliseconds: towards a target proportional to the horizontal speed,
 * eased so it never snaps. With `still` (reduced motion) it stays flat.
 */
export function nextTilt(tilt, dx, dt, still = false) {
  if (still) return 0;
  const speed = dt > 0 ? dx / dt : 0; // pixels per millisecond
  const target = Math.max(-MAX_TILT, Math.min(MAX_TILT, speed * 9));
  const next = tilt + (target - tilt) * SETTLE;
  return Math.abs(next) < 0.05 ? 0 : next;
}

/**
 * The ghost's transform with its centre at the pointer (x, y), its size
 * `size` pixels, a resting lean of -4 degrees and the motion `tilt`.
 */
export function ghostTransform(x, y, size, tilt, still = false) {
  const left = Math.round(x - size / 2);
  const top = Math.round(y - size / 2);
  if (still) return `translate3d(${left}px, ${top}px, 0)`;
  const lean = (-4 + tilt * 0.35).toFixed(2);
  const turn = tilt.toFixed(2);
  return `translate3d(${left}px, ${top}px, 0) perspective(40rem) rotateY(${turn}deg) rotateZ(${lean}deg) scale(1.06)`;
}
