// The shot of the automatic shotgun (v1.02, Henry: "sie ballert zu wenig"): four takes, so
// that held fire never repeats itself. The old one was a single thump that was over after a
// tenth of a second, with four fifths of its energy below 120 Hz, where small speakers and
// headphones give nothing back. Each take now has five layers:
//   crack - an ElevenLabs shotgun take (a different one each time)
//   body  - the .600 and the .50 the game has, without their highs: the chest of the shot
//   thump - a tone that falls from 150 to 48 Hz: the blow in the stomach
//   bolt  - the click of the action, right after the shot
//   tail  - the roll of the pump shotgun, under the shots that follow (one every 0.3 s)
// All of it is driven into a soft clipper, which makes it dense instead of just high.
//   node tools/make_autoshotgun_sounds.js <folder with a.wav .. d.wav> <sounds folder> [<output folder>]
const path = require('path');
const wav = require('./wav_lib.js');

const [raw, dir, out = dir] = process.argv.slice(2);
const RATE = 48000;

function resample(x, step) {
  const y = new Float32Array(Math.floor(x.length / step));
  for (let i = 0; i < y.length; i++) {
    const at = i * step, a = Math.floor(at), b = Math.min(x.length - 1, a + 1);
    y[i] = x[a] + (x[b] - x[a]) * (at - a);
  }
  return y;
}
// Mono, 48 kHz, from the moment the shot begins, played at `pitch`, peak 1.
function load(folder, name, pitch = 1) {
  const sound = wav.read(path.join(folder, name + '.wav'));
  const x = wav.mono(sound);
  const top = wav.peak(x);
  let start = 0;
  while (start < x.length && Math.abs(x[start]) < top * 0.06) start++;
  const y = resample(x.subarray(Math.max(0, start - 24)), sound.rate * pitch / RATE);
  const p = wav.peak(y) || 1;
  return y.map(v => v / p);
}
function lowpass(x, cutoff, poles = 2) {
  const a = Math.exp(-2 * Math.PI * cutoff / RATE);
  for (let p = 0; p < poles; p++) {
    let s = 0;
    x = x.map(v => (s = (1 - a) * v + a * s));
  }
  return x;
}
function highpass(x, cutoff) {
  const low = lowpass(x, cutoff, 1);
  return x.map((v, i) => v - low[i]);
}
// Falls by 60 dB in `seconds`.
function decay(x, seconds) { return x.map((v, i) => v * Math.pow(10, -3 * i / (seconds * RATE))); }
function thump(from, to, seconds) {
  let phase = 0;
  return decay(Float32Array.from({ length: Math.floor(seconds * RATE) }, (_, i) => {
    phase += 2 * Math.PI * (to + (from - to) * Math.exp(-i / RATE / 0.035)) / RATE;
    return Math.sin(phase) * Math.min(1, i / 48);
  }), seconds);
}

const LENGTH = 1.05, DRIVE = 2.6, FADE = 0.3;
// [take, its pitch, pitch of the body, thump from / to, delay of the bolt, level that makes all four equally loud]
const TAKES = [['a', 0.94, 1.1, 150, 48, 0.085, 0.89], ['b', 0.9, 1.16, 160, 51, 0.092, 0.75], ['c', 0.92, 1.06, 144, 46, 0.08, 0.84], ['d', 0.88, 1.12, 155, 49, 0.088, 0.79]];
TAKES.forEach(([take, pitch, deep, from, to, late, level], n) => {
  const mix = new Float32Array(Math.floor(LENGTH * RATE));
  const add = (x, gain, delay = 0) => {
    const at = Math.floor(delay * RATE);
    for (let i = 0; i < x.length && at + i < mix.length; i++) mix[at + i] += x[i] * gain;
  };
  add(highpass(load(raw, take, pitch), 140), 1.0);
  add(decay(lowpass(load(dir, 'nitro', deep), 1500), 1.2), 1.25, 0.002);
  add(decay(lowpass(load(dir, 'fifty', deep * 1.05), 900), 0.9), 0.8, 0.004);
  add(thump(from, to, 0.45), 1.0, 0.002);
  add(highpass(load(dir, 'click', 0.8), 900), 0.14, late);
  add(decay(highpass(load(dir, 'shotgun', 0.95), 90), 1.6), 0.5, 0.03);
  let y = highpass(mix.map(v => Math.tanh(v * DRIVE)), 28);
  const fade = Math.floor(FADE * RATE);
  for (let i = 0; i < fade; i++) y[y.length - 1 - i] *= i / fade;
  const p = wav.peak(y);
  y = y.map(v => v / p * level);
  const name = `autoshotgun_${n + 1}.wav`;
  wav.write(path.join(out, name), { rate: RATE, channels: [y] });
  console.log(name, LENGTH + ' s');
});
