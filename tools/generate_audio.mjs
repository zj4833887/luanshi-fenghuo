import { mkdirSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";

const RATE = 44100;
const TAU = Math.PI * 2;
const OUT = join(process.cwd(), "assets", "audio");
mkdirSync(OUT, { recursive: true });

function buf(seconds) {
  return new Float32Array(Math.floor(seconds * RATE));
}

function rng(seed) {
  let s = seed >>> 0;
  return () => {
    s = (s * 1664525 + 1013904223) >>> 0;
    return s / 4294967296;
  };
}

function writeWav(name, samples) {
  const n = samples.length;
  const data = Buffer.alloc(n * 2);
  for (let i = 0; i < n; i++) {
    const v = Math.max(-1, Math.min(1, samples[i]));
    data.writeInt16LE(Math.round(v * 32767), i * 2);
  }
  const header = Buffer.alloc(44);
  header.write("RIFF", 0);
  header.writeUInt32LE(36 + data.length, 4);
  header.write("WAVE", 8);
  header.write("fmt ", 12);
  header.writeUInt32LE(16, 16);
  header.writeUInt16LE(1, 20);
  header.writeUInt16LE(1, 22);
  header.writeUInt32LE(RATE, 24);
  header.writeUInt32LE(RATE * 2, 28);
  header.writeUInt16LE(2, 32);
  header.writeUInt16LE(16, 34);
  header.write("data", 36);
  header.writeUInt32LE(data.length, 40);
  writeFileSync(join(OUT, name + ".wav"), Buffer.concat([header, data]));
}

function normalize(samples, peak = 0.85) {
  let max = 0;
  for (const v of samples) max = Math.max(max, Math.abs(v));
  if (max < 1e-6) return samples;
  const gain = peak / max;
  for (let i = 0; i < samples.length; i++) samples[i] *= gain;
  return samples;
}

function slash(duration = 0.16, startFreq = 1900, endFreq = 520, seed = 11) {
  const s = buf(duration);
  const r = rng(seed);
  let low = 0;
  for (let i = 0; i < s.length; i++) {
    const t = i / RATE;
    const p = t / duration;
    const env = Math.pow(1 - p, 2.4) * Math.min(t * 260, 1);
    const noise = r() * 2 - 1;
    low += (noise - low) * 0.35;
    const sweep = Math.sin(TAU * (startFreq + (endFreq - startFreq) * p) * t);
    s[i] = (low * 0.55 + sweep * 0.3) * env;
  }
  return normalize(s);
}

function hit(duration = 0.2, seed = 37) {
  const s = buf(duration);
  const r = rng(seed);
  for (let i = 0; i < s.length; i++) {
    const t = i / RATE;
    const env = Math.exp(-26 * t) * Math.min(t * 900, 1);
    const thud = Math.sin(TAU * (150 - 88 * Math.min(t / 0.14, 1)) * t);
    const click = (r() * 2 - 1) * Math.exp(-90 * t);
    s[i] = (thud * 0.85 + click * 0.45) * env;
  }
  return normalize(s);
}

function hitCrit() {
  const s = buf(0.3);
  const r = rng(53);
  for (let i = 0; i < s.length; i++) {
    const t = i / RATE;
    const env = Math.exp(-16 * t) * Math.min(t * 900, 1);
    const thud = Math.sin(TAU * (180 - 110 * Math.min(t / 0.2, 1)) * t);
    const ring =
      Math.sin(TAU * 1240 * t) * Math.exp(-9 * t) * 0.35 +
      Math.sin(TAU * 1860 * t) * Math.exp(-12 * t) * 0.2;
    const click = (r() * 2 - 1) * Math.exp(-70 * t) * 0.5;
    s[i] = (thud * 0.8 + ring + click) * env;
  }
  return normalize(s);
}

function hurt() {
  const s = buf(0.32);
  for (let i = 0; i < s.length; i++) {
    const t = i / RATE;
    const env = Math.exp(-8 * t) * Math.min(t * 400, 1);
    const freq = 320 - 200 * Math.min(t / 0.32, 1);
    s[i] = (Math.sin(TAU * freq * t) + Math.sin(TAU * freq * 1.5 * t) * 0.3) * env * 0.55;
  }
  return normalize(s);
}

function death() {
  const s = buf(0.7);
  const r = rng(71);
  for (let i = 0; i < s.length; i++) {
    const t = i / RATE;
    const env = Math.exp(-4.5 * t) * Math.min(t * 200, 1);
    const freq = 220 - 165 * Math.min(t / 0.7, 1);
    const tone = Math.sin(TAU * freq * t) + Math.sin(TAU * freq * 2.02 * t) * 0.4;
    const noise = (r() * 2 - 1) * Math.exp(-7 * t) * 0.25;
    s[i] = (tone * 0.6 + noise) * env;
  }
  return normalize(s);
}

function enemyDie() {
  const s = buf(0.28);
  const r = rng(83);
  let low = 0;
  for (let i = 0; i < s.length; i++) {
    const t = i / RATE;
    const env = Math.exp(-11 * t) * Math.min(t * 500, 1);
    const noise = r() * 2 - 1;
    low += (noise - low) * 0.12;
    const thud = Math.sin(TAU * (190 - 120 * Math.min(t / 0.28, 1)) * t);
    s[i] = (low * 0.5 + thud * 0.5) * env;
  }
  return normalize(s);
}

function coin() {
  const s = buf(0.22);
  for (let i = 0; i < s.length; i++) {
    const t = i / RATE;
    const first = Math.exp(-26 * t) * Math.min(t * 1200, 1);
    const st = Math.max(t - 0.06, 0);
    const second = Math.exp(-24 * st) * (t >= 0.06 ? 1 : 0);
    s[i] = Math.sin(TAU * 1180 * t) * first * 0.4 + Math.sin(TAU * 1760 * st) * second * 0.32;
  }
  return normalize(s, 0.7);
}

function arpeggio(notes, step, tail, peak = 0.85) {
  const duration = step * notes.length + tail;
  const s = buf(duration);
  for (let i = 0; i < s.length; i++) {
    const t = i / RATE;
    let v = 0;
    for (let n = 0; n < notes.length; n++) {
      const start = n * step;
      if (t < start) continue;
      const local = t - start;
      v += Math.sin(TAU * notes[n] * local) * Math.exp(-14 * local) * 0.22;
    }
    s[i] = v * Math.min(t * 400, 1);
  }
  return normalize(s, peak);
}

function chest() {
  const s = buf(0.5);
  const r = rng(97);
  for (let i = 0; i < s.length; i++) {
    const t = i / RATE;
    const env = Math.exp(-6 * t);
    const creak = Math.sin(TAU * (160 - 70 * Math.min(t / 0.3, 1)) * t) * 0.3;
    const sparkle = (r() * 2 - 1) * Math.exp(-22 * Math.max(t - 0.18, 0)) * 0.18;
    s[i] = (creak + sparkle) * env;
  }
  return normalize(s);
}

function jump() {
  const s = buf(0.14);
  for (let i = 0; i < s.length; i++) {
    const t = i / RATE;
    const env = Math.exp(-18 * t) * Math.min(t * 900, 1);
    const freq = 300 + 400 * Math.min(t / 0.14, 1);
    s[i] = Math.sin(TAU * freq * t) * env * 0.35;
  }
  return normalize(s, 0.6);
}

function whoosh() {
  const s = buf(0.22);
  const r = rng(113);
  let low = 0;
  for (let i = 0; i < s.length; i++) {
    const t = i / RATE;
    const p = t / 0.22;
    const env = Math.sin(Math.PI * p) * 0.9;
    const noise = r() * 2 - 1;
    low += (noise - low) * 0.08;
    s[i] = low * env;
  }
  return normalize(s, 0.7);
}

function blip(freq, duration, decay) {
  const s = buf(duration);
  for (let i = 0; i < s.length; i++) {
    const t = i / RATE;
    s[i] = Math.sin(TAU * freq * t) * Math.exp(-decay * t);
  }
  return normalize(s, 0.6);
}

function roar() {
  const s = buf(1.1);
  const r = rng(131);
  let low = 0;
  for (let i = 0; i < s.length; i++) {
    const t = i / RATE;
    const p = t / 1.1;
    const env = Math.sin(Math.PI * Math.min(p * 1.6, 1)) * Math.pow(1 - p, 1.2);
    const noise = r() * 2 - 1;
    low += (noise - low) * 0.05;
    const growl =
      Math.sin(TAU * (96 - 38 * p) * t) + Math.sin(TAU * (144 - 57 * p) * t) * 0.5;
    s[i] = (growl * 0.6 + low * 0.9) * env;
  }
  return normalize(s, 0.8);
}

function gateHit() {
  const s = buf(0.32);
  const r = rng(149);
  for (let i = 0; i < s.length; i++) {
    const t = i / RATE;
    const env = Math.exp(-14 * t) * Math.min(t * 800, 1);
    const thud = Math.sin(TAU * (110 - 58 * Math.min(t / 0.2, 1)) * t);
    const debris = (r() * 2 - 1) * Math.exp(-40 * t) * 0.3;
    s[i] = (thud * 0.8 + debris) * env;
  }
  return normalize(s);
}

function victory() {
  const s = buf(1.6);
  const notes = [392, 523.25, 659.25, 783.99];
  for (let i = 0; i < s.length; i++) {
    const t = i / RATE;
    let v = 0;
    for (let n = 0; n < notes.length; n++) {
      const start = n * 0.16;
      if (t < start) continue;
      const local = t - start;
      v += Math.sin(TAU * notes[n] * local) * Math.exp(-3.2 * local) * 0.22;
      v += Math.sin(TAU * notes[n] * 2 * local) * Math.exp(-5 * local) * 0.06;
    }
    s[i] = v * Math.min(t * 300, 1);
  }
  return normalize(s);
}

function defeat() {
  const s = buf(1.4);
  for (let i = 0; i < s.length; i++) {
    const t = i / RATE;
    const env = Math.exp(-2.2 * t) * Math.min(t * 200, 1);
    const freq = 320 - 238 * (t / 1.4);
    s[i] = (Math.sin(TAU * freq * t) + Math.sin(TAU * freq * 0.5 * t) * 0.4) * env * 0.4;
  }
  return normalize(s);
}

function arrow() {
  const s = buf(0.12);
  const r = rng(167);
  let low = 0;
  for (let i = 0; i < s.length; i++) {
    const t = i / RATE;
    const p = t / 0.12;
    const env = Math.sin(Math.PI * p);
    const noise = r() * 2 - 1;
    low += (noise - low) * 0.5;
    s[i] = low * env * 0.35;
  }
  return normalize(s, 0.65);
}

function music() {
  const duration = 32;
  const s = buf(duration);
  const notes = [146.83, 174.61, 196.0, 220.0, 261.63, 293.66, 349.23, 392.0];
  const pattern = [0, 2, 4, 3, 2, 5, 4, 2, 0, 4, 5, 7, 5, 4, 2, 0];
  const step = duration / pattern.length;
  for (let p = 0; p < pattern.length; p++) {
    const freq = notes[pattern[p]];
    const start = p * step;
    for (let i = 0; i < step * 2.2 * RATE; i++) {
      const idx = Math.floor(start * RATE) + i;
      if (idx >= s.length) break;
      const t = i / RATE;
      const env = Math.exp(-3.4 * t) * Math.min(t * 180, 1);
      const pluck =
        Math.sin(TAU * freq * t) * 0.5 +
        Math.sin(TAU * freq * 2 * t) * 0.18 +
        Math.sin(TAU * freq * 3.01 * t) * 0.08;
      s[idx] += pluck * env * 0.3;
    }
  }
  for (let i = 0; i < s.length; i++) {
    const t = i / RATE;
    const swell = 0.5 + 0.5 * Math.sin(TAU * t / 8);
    s[i] += (Math.sin(TAU * 73.42 * t) * 0.12 + Math.sin(TAU * 110 * t) * 0.06) * (0.4 + 0.6 * swell);
    s[i] += Math.sin(TAU * 55 * t) * 0.05 * (0.5 + 0.5 * Math.sin(TAU * t / 4));
  }
  return normalize(s, 0.6);
}

const files = {
  slash: slash(),
  slash_heavy: slash(0.26, 420, 120, 23),
  hit: hit(),
  hit_crit: hitCrit(),
  hurt: hurt(),
  death: death(),
  enemy_die: enemyDie(),
  coin: coin(),
  pickup: arpeggio([523.25, 659.25, 783.99, 1046.5], 0.075, 0.2),
  chest: chest(),
  jump: jump(),
  dash: whoosh(),
  ui_click: blip(880, 0.07, 60),
  ui_confirm: arpeggio([660, 990], 0.05, 0.12),
  boss_roar: roar(),
  gate_hit: gateHit(),
  victory: victory(),
  defeat: defeat(),
  arrow: arrow(),
  music_battle: music(),
};

for (const [name, samples] of Object.entries(files)) {
  writeWav(name, samples);
  console.log(`${name}.wav  ${(samples.length / RATE).toFixed(2)}s`);
}
console.log(`输出目录：${OUT}`);
