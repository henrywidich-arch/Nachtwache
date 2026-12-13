// The sounds of the combine harvester (Harvester), made from arithmetic: the rattle of the
// running reel (a loop), wood and sheet metal breaking under it, and what it does to a body.
// Run: node tools/make_harvester_sounds.js assets/sounds
const path = require('path');
const wav = require('./wav_lib.js');
const out = process.argv[2] || 'assets/sounds';
const RATE = 22050;
let state = 61213;
const dice = () => (state = (state * 1664525 + 1013904223) >>> 0) / 4294967296;
function lowpass(x, cutoff, poles = 2) {
  const k = 1 - Math.exp(-2 * Math.PI * cutoff / RATE);
  let y = x;
  for (let p = 0; p < poles; p++) {
    const next = new Float32Array(y.length);
    let last = 0;
    for (let i = 0; i < y.length; i++) { last += k * (y[i] - last); next[i] = last; }
    y = next;
  }
  return y;
}
function save(name, x, peak) {
  let most = 1e-9;
  for (const v of x) most = Math.max(most, Math.abs(v));
  const y = Float32Array.from(x, (v) => v / most * peak);
  wav.write(path.join(out, name + '.wav'), { rate: RATE, channels: [y] });
  console.log(name, (y.length / RATE).toFixed(2) + ' s');
}
const noise = (n) => Float32Array.from({ length: n }, () => dice() * 2 - 1);
// A blow on metal: a handful of partials that do not fit together.
function clank(y, at, base, strength, decay, wrap) {
  const parts = [1, 2.31, 3.87, 5.13, 6.71].map((f) => [f * base * (0.97 + 0.06 * dice()), dice()]);
  for (let i = 0; i < decay * RATE * 5; i++) {
    const t = i / RATE;
    let v = 0;
    for (const [f, a] of parts) v += a * Math.sin(2 * Math.PI * f * t) * Math.exp(-t / decay * (f / base) ** 0.5);
    const k = at + i;
    if (wrap) y[k % y.length] += v * strength; else if (k < y.length) y[k] += v * strength;
  }
}
{ // the reel: six bars a turn, the chain between them, a whirr beneath; four seconds round
  const n = 4 * RATE, y = new Float32Array(n);
  for (let k = 0; k < 4 * 12; k++) clank(y, Math.floor(k * RATE / 12 + dice() * 260), 190 + 60 * (k % 3), 0.5 + 0.4 * dice() + (k % 6 === 0 ? 0.5 : 0), 0.035, true);
  for (let k = 0; k < 4 * 48; k++) clank(y, Math.floor(k * RATE / 48 + dice() * 60), 1250, 0.12 + 0.1 * dice(), 0.006, true);
  const hiss = lowpass(noise(n), 1500, 1);
  const deep = lowpass(hiss, 240, 2);
  for (let i = 0; i < n; i++) {
    const t = i / RATE;
    y[i] += hiss[i] * 0.25 * (0.6 + 0.4 * Math.sin(2 * Math.PI * 12 * t)) + deep[i] * 2.2 + 0.12 * Math.sin(2 * Math.PI * 92 * t);
  }
  const lap = 2200, z = new Float32Array(n - lap);
  for (let i = 0; i < z.length; i++) z[i] = i < lap ? y[i] * i / lap + y[n - lap + i] * (1 - i / lap) : y[i];
  save('harvester_reel', z, 0.7);
}
{ // boards that splinter
  const n = Math.floor(1.1 * RATE), y = new Float32Array(n);
  for (let k = 0; k < 16; k++) {
    const at = Math.floor((k < 4 ? dice() * 0.06 : dice() ** 1.6 * 0.7) * RATE);
    const tone = 180 + dice() * 900, hold = 0.008 + dice() * 0.03, s = (k < 4 ? 1.2 : 0.6) * dice() + 0.2;
    for (let i = 0; i < hold * RATE * 6 && at + i < n; i++) {
      const t = i / RATE;
      y[at + i] += s * Math.exp(-t / hold) * ((dice() * 2 - 1) * 0.7 + Math.sin(2 * Math.PI * tone * t));
    }
  }
  const low = lowpass(noise(n), 190, 2);
  for (let i = 0; i < n; i++) y[i] = Math.tanh((y[i] + low[i] * 5 * Math.exp(-i / RATE * 9)) * 0.9);
  save('harvester_crash', lowpass(y, 6500, 1), 0.9);
}
{ // sheet metal
  const n = Math.floor(1.2 * RATE), y = new Float32Array(n);
  clank(y, 0, 128, 1.3, 0.16, false);
  for (let k = 0; k < 6; k++) clank(y, Math.floor((0.04 + dice() * 0.5) * RATE), 210 + dice() * 260, 0.5 * dice() + 0.15, 0.07, false);
  const low = lowpass(noise(n), 260, 2);
  for (let i = 0; i < n; i++) y[i] = Math.tanh((y[i] * 0.6 + low[i] * 5 * Math.exp(-i / RATE * 12))) * Math.min(1, (n - i) / 2000);
  save('harvester_clang', y, 0.85);
}
{ // a body in the reel: wet, with the bars striking through it
  const n = Math.floor(1.3 * RATE), y = new Float32Array(n);
  const wet = lowpass(noise(n), 900, 2), mud = lowpass(noise(n), 210, 2);
  for (let i = 0; i < n; i++) {
    const t = i / RATE, beat = Math.max(0, Math.sin(2 * Math.PI * 9 * t)) ** 3;
    y[i] = (wet[i] * 3.4 * (0.25 + beat) + mud[i] * 6 * (0.4 + beat)) * Math.exp(-t * 2.6);
  }
  for (let k = 0; k < 9; k++) { // bones
    const at = Math.floor((0.02 + k * 0.1 + dice() * 0.05) * RATE);
    for (let i = 0; i < 500 && at + i < n; i++) y[at + i] += (dice() * 2 - 1) * Math.exp(-i / 70) * (1.3 - k * 0.11);
  }
  save('harvester_mow', Float32Array.from(y, (v, i) => Math.tanh(v) * Math.min(1, (n - i) / 3000)), 0.9);
}
