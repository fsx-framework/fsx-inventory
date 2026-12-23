// SPDX-License-Identifier: Apache-2.0
// The screen's sounds, made on the spot from short tones: nothing to load.
// Each is a list of [start ms, frequency, end frequency, length ms, level].

export const SOUNDS = Object.freeze({
  open: [[0, 320, 520, 90, 0.5], [55, 520, 780, 120, 0.35]],
  close: [[0, 620, 340, 110, 0.4]],
  pick: [[0, 760, 900, 45, 0.45]],
  drop: [[0, 300, 170, 70, 0.8], [8, 900, 700, 25, 0.2]],
  swap: [[0, 300, 190, 60, 0.7], [60, 380, 240, 70, 0.6]],
  tick: [[0, 1100, 1000, 22, 0.25]],
  refuse: [[0, 200, 150, 90, 0.7], [95, 170, 120, 120, 0.7]],
});

let audio = null;

/** Play a sound at `volume` (0 to 100); silent where the browser has no audio. */
export function play(name, volume, win = globalThis) {
  const tones = SOUNDS[name];
  if (!tones || !(volume > 0) || typeof win.AudioContext !== 'function') return false;
  audio ??= new win.AudioContext();
  if (audio.state === 'suspended') audio.resume();
  for (const [start, from, to, length, level] of tones) {
    const t = audio.currentTime + start / 1000;
    const end = t + length / 1000;
    const tone = audio.createOscillator();
    const gain = audio.createGain();
    tone.type = 'triangle';
    tone.frequency.setValueAtTime(from, t);
    tone.frequency.exponentialRampToValueAtTime(to, end);
    gain.gain.setValueAtTime(0.0001, t);
    gain.gain.exponentialRampToValueAtTime(Math.max(0.0002, (level * volume) / 400), t + 0.006);
    gain.gain.exponentialRampToValueAtTime(0.0001, end);
    tone.connect(gain).connect(audio.destination);
    tone.start(t);
    tone.stop(end + 0.02);
  }
  return true;
}
