// 《乱世烽火》音效扩展生成器
//
// 在 tools/generate_audio.mjs 的基础上补齐「打击感 / 反馈 / 手柄」所需的
// 全部音效。所有声音都是纯合成（无外部采样），因此可自由商用。
//
//   node tools/generate_audio_extra.mjs
//
// 输出到 assets/audio/。短促的战斗音控制在 60-300ms，
// 音乐是 16-bit 立体声并且首尾对齐以保证无缝循环。

import { mkdirSync, writeFileSync } from "node:fs";
import { join } from "node:path";

const RATE = 44100;
const MUSIC_RATE = 22050;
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

function writeWav(name, samples, channels = 1, rate = RATE) {
  const frames = Math.floor(samples.length / channels);
  const data = Buffer.alloc(frames * 2 * channels);
  for (let i = 0; i < frames * channels; i++) {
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
  header.writeUInt16LE(channels, 22);
  header.writeUInt32LE(rate, 24);
  header.writeUInt32LE(rate * 2 * channels, 28);
  header.writeUInt16LE(2 * channels, 32);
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

// ---------------------------------------------------------------- helpers

/** Struck-metal ring: a few inharmonic partials with long decay. */
function metalRing(partials, duration, seed) {
  const s = buf(duration);
  const r = rng(seed);
  for (let i = 0; i < s.length; i++) {
    const t = i / RATE;
    let v = 0;
    for (let p = 0; p < partials.length; p++) {
      const [freq, gain, decay] = partials[p];
      v +=
        Math.sin(TAU * freq * t + Math.sin(TAU * freq * 0.5 * t) * 0.4) *
        Math.exp(-decay * t) *
        gain;
    }
    v += (r() * 2 - 1) * Math.exp(-120 * t) * 0.35;
    s[i] = v;
  }
  return s;
}

/** Two-tone wood block used by the UI. */
function woodBlock(freq, duration, seed, tone = 1.6) {
  const s = buf(duration);
  const r = rng(seed);
  for (let i = 0; i < s.length; i++) {
    const t = i / RATE;
    const env = Math.exp(-38 * t) * Math.min(t * 1400, 1);
    const body = Math.sin(TAU * freq * t) * 0.7 + Math.sin(TAU * freq * tone * t) * 0.3;
    s[i] = (body + (r() * 2 - 1) * 0.18) * env;
  }
  return s;
}

// ---------------------------------------------------------------- menu UI

function uiMove() {
  return woodBlock(720, 0.09, 211, 2.1);
}

function uiHover() {
  return woodBlock(1040, 0.05, 223, 1.8);
}

function uiOpen() {
  const s = buf(0.22);
  for (let i = 0; i < s.length; i++) {
    const t = i / RATE;
    const p = t / 0.22;
    const env = Math.sin(Math.PI * p);
    const rise = Math.sin(TAU * (380 + 520 * p) * t);
    const s2 = Math.sin(TAU * (760 + 1040 * p) * t) * 0.3;
    s[i] = (rise + s2) * env * 0.6;
  }
  return s;
}

function uiClose() {
  const s = buf(0.2);
  for (let i = 0; i < s.length; i++) {
    const t = i / RATE;
    const p = t / 0.2;
    const env = Math.sin(Math.PI * p);
    const fall = Math.sin(TAU * (900 - 420 * p) * t);
    const s2 = Math.sin(TAU * (1800 - 840 * p) * t) * 0.3;
    s[i] = (fall + s2) * env * 0.6;
  }
  return s;
}

function uiBack() {
  const s = buf(0.16);
  for (let i = 0; i < s.length; i++) {
    const t = i / RATE;
    const env = Math.exp(-16 * t) * Math.min(t * 800, 1);
    s[i] = (Math.sin(TAU * 520 * t) + Math.sin(TAU * 390 * t) * 0.5) * env * 0.55;
  }
  return s;
}

function uiConfirm() {
  const s = buf(0.26);
  const notes = [587.33, 880];
  for (let i = 0; i < s.length; i++) {
    const t = i / RATE;
    let v = 0;
    for (let n = 0; n < notes.length; n++) {
      const start = n * 0.055;
      if (t < start) continue;
      const local = t - start;
      v += Math.sin(TAU * notes[n] * local) * Math.exp(-16 * local) * 0.34;
      v += Math.sin(TAU * notes[n] * 2 * local) * Math.exp(-22 * local) * 0.1;
    }
    s[i] = v * Math.min(t * 600, 1);
  }
  return s;
}

function uiLocked() {
  const s = buf(0.18);
  for (let i = 0; i < s.length; i++) {
    const t = i / RATE;
    const env = Math.exp(-20 * t) * Math.min(t * 700, 1);
    const thud = Math.sin(TAU * (150 - 40 * Math.min(t / 0.12, 1)) * t);
    const rattle = Math.sin(TAU * 96 * t) * 0.5;
    s[i] = (thud + rattle) * env * 0.6;
  }
  return s;
}

function nodeEnter() {
  const s = buf(0.34);
  for (let i = 0; i < s.length; i++) {
    const t = i / RATE;
    const p = t / 0.34;
    const env = Math.sin(Math.PI * p) * 0.7;
    s[i] =
      (Math.sin(TAU * (300 + 460 * p) * t) +
        Math.sin(TAU * (600 + 920 * p) * t) * 0.25) *
      env;
  }
  return s;
}

// ---------------------------------------------------------------- combat

/** Blade against flesh: wet, low, no metallic ring. */
function hitFlesh() {
  const s = buf(0.19);
  const r = rng(307);
  let low = 0;
  for (let i = 0; i < s.length; i++) {
    const t = i / RATE;
    const env = Math.exp(-24 * t) * Math.min(t * 700, 1);
    const noise = r() * 2 - 1;
    low += (noise - low) * 0.09;
    const thud = Math.sin(TAU * (120 - 66 * Math.min(t / 0.12, 1)) * t);
    s[i] = (low * 0.85 + thud * 0.6) * env;
  }
  return s;
}

/** Blade against blade: bright metallic ring. */
function hitClang() {
  return metalRing(
    [
      [1870, 0.5, 12],
      [2790, 0.34, 15],
      [4130, 0.2, 20],
      [6210, 0.12, 26],
    ],
    0.34,
    311,
  );
}

function spearThrust() {
  const s = buf(0.2);
  const r = rng(313);
  let low = 0;
  for (let i = 0; i < s.length; i++) {
    const t = i / RATE;
    const p = t / 0.2;
    const env = Math.sin(Math.PI * Math.min(p * 1.2, 1)) * Math.exp(-9 * t);
    const noise = r() * 2 - 1;
    low += (noise - low) * 0.22;
    const thrust = Math.sin(TAU * (180 + 520 * p) * t) * Math.exp(-13 * t);
    s[i] = (low * 0.5 + thrust * 0.7) * env;
  }
  return s;
}

function bowRelease() {
  const s = buf(0.18);
  for (let i = 0; i < s.length; i++) {
    const t = i / RATE;
    const env = Math.exp(-16 * t) * Math.min(t * 900, 1);
    const twang = Math.sin(TAU * (420 - 180 * Math.min(t / 0.14, 1)) * t);
    const snap = Math.sin(TAU * 1260 * t) * Math.exp(-48 * t) * 0.4;
    s[i] = (twang + snap) * env * 0.6;
  }
  return s;
}

function arrowImpact() {
  const s = buf(0.16);
  const r = rng(317);
  let low = 0;
  for (let i = 0; i < s.length; i++) {
    const t = i / RATE;
    const env = Math.exp(-30 * t) * Math.min(t * 900, 1);
    const noise = r() * 2 - 1;
    low += (noise - low) * 0.3;
    const thud = Math.sin(TAU * (165 - 90 * Math.min(t / 0.1, 1)) * t);
    s[i] = (low * 0.6 + thud * 0.7) * env;
  }
  return s;
}

function shieldBlock() {
  return metalRing(
    [
      [640, 0.4, 20],
      [1180, 0.28, 26],
      [2040, 0.14, 34],
    ],
    0.26,
    331,
  );
}

function parry() {
  return metalRing(
    [
      [2450, 0.5, 9],
      [3670, 0.34, 13],
      [5300, 0.2, 18],
    ],
    0.42,
    337,
  );
}

function magicCast() {
  const s = buf(0.55);
  const r = rng(347);
  for (let i = 0; i < s.length; i++) {
    const t = i / RATE;
    const p = t / 0.55;
    const env = Math.min(t * 12, 1) * Math.exp(-3.6 * t);
    const shimmer =
      Math.sin(TAU * (620 + 900 * p) * t) * 0.45 +
      Math.sin(TAU * (930 + 1350 * p) * t) * 0.28 +
      Math.sin(TAU * (1240 + 1800 * p) * t) * 0.14;
    const air = (r() * 2 - 1) * 0.1;
    s[i] = (shimmer + air) * env;
  }
  return s;
}

function heal() {
  const s = buf(0.7);
  for (let i = 0; i < s.length; i++) {
    const t = i / RATE;
    const p = t / 0.7;
    const env = Math.sin(Math.PI * Math.min(p * 1.15, 1)) * 0.8;
    const tone =
      Math.sin(TAU * (523.25 + 260 * p) * t) * 0.4 +
      Math.sin(TAU * (659.25 + 330 * p) * t) * 0.3 +
      Math.sin(TAU * (783.99 + 400 * p) * t) * 0.18;
    s[i] = tone * env;
  }
  return s;
}

function buffApply() {
  const s = buf(0.44);
  for (let i = 0; i < s.length; i++) {
    const t = i / RATE;
    const p = t / 0.44;
    const env = Math.min(t * 30, 1) * Math.exp(-5.5 * t);
    s[i] =
      (Math.sin(TAU * (392 + 520 * p) * t) * 0.5 +
        Math.sin(TAU * (784 + 1040 * p) * t) * 0.22) *
      env;
  }
  return s;
}

function debuff() {
  const s = buf(0.42);
  for (let i = 0; i < s.length; i++) {
    const t = i / RATE;
    const p = t / 0.42;
    const env = Math.min(t * 24, 1) * Math.exp(-6.5 * t);
    const wobble = Math.sin(TAU * (240 - 90 * p) * t + Math.sin(TAU * 11 * t) * 1.6);
    const grit = Math.sin(TAU * (77 + 20 * p) * t) * 0.4;
    s[i] = (wobble * 0.55 + grit) * env * 0.7;
  }
  return s;
}

function poisonTick() {
  const s = buf(0.26);
  const r = rng(353);
  let low = 0;
  for (let i = 0; i < s.length; i++) {
    const t = i / RATE;
    const env = Math.exp(-14 * t) * Math.min(t * 400, 1);
    const noise = r() * 2 - 1;
    low += (noise - low) * 0.06;
    const bubble = Math.sin(TAU * (320 + 90 * Math.sin(TAU * 7 * t)) * t) * 0.4;
    s[i] = (low * 0.45 + bubble) * env * 0.6;
  }
  return s;
}

function levelUp() {
  const s = buf(1.1);
  const notes = [392, 523.25, 659.25, 783.99, 1046.5];
  for (let i = 0; i < s.length; i++) {
    const t = i / RATE;
    let v = 0;
    for (let n = 0; n < notes.length; n++) {
      const start = n * 0.11;
      if (t < start) continue;
      const local = t - start;
      v += Math.sin(TAU * notes[n] * local) * Math.exp(-4.2 * local) * 0.26;
      v += Math.sin(TAU * notes[n] * 2 * local) * Math.exp(-7 * local) * 0.08;
    }
    s[i] = v * Math.min(t * 400, 1);
  }
  return s;
}

function coinPickup(a, b, seed) {
  const s = buf(0.2);
  const r = rng(seed);
  for (let i = 0; i < s.length; i++) {
    const t = i / RATE;
    const first = Math.exp(-30 * t) * Math.min(t * 1400, 1);
    const st = Math.max(t - 0.05, 0);
    const second = Math.exp(-28 * st) * (t >= 0.05 ? 1 : 0);
    const sparkle = (r() * 2 - 1) * Math.exp(-60 * t) * 0.12;
    s[i] =
      Math.sin(TAU * a * t) * first * 0.4 +
      Math.sin(TAU * b * st) * second * 0.34 +
      sparkle;
  }
  return normalize(s, 0.72);
}

function goldPickup() {
  const s = buf(0.26);
  const notes = [1046.5, 1318.51, 1567.98];
  for (let i = 0; i < s.length; i++) {
    const t = i / RATE;
    let v = 0;
    for (let n = 0; n < notes.length; n++) {
      const start = n * 0.045;
      if (t < start) continue;
      const local = t - start;
      v += Math.sin(TAU * notes[n] * local) * Math.exp(-22 * local) * 0.24;
    }
    s[i] = v * Math.min(t * 900, 1);
  }
  return s;
}

function chestOpen() {
  const s = buf(0.75);
  const r = rng(367);
  for (let i = 0; i < s.length; i++) {
    const t = i / RATE;
    const creak =
      Math.sin(TAU * (150 - 55 * Math.min(t / 0.35, 1)) * t) *
      Math.exp(-4.4 * t) *
      0.4;
    const hinge = (r() * 2 - 1) * Math.exp(-9 * t) * 0.14;
    const sparkle = t > 0.3 ? (r() * 2 - 1) * Math.exp(-13 * (t - 0.3)) * 0.2 : 0;
    s[i] = creak + hinge + sparkle;
  }
  return s;
}

function rarePickup() {
  const s = buf(1.0);
  const notes = [659.25, 987.77, 1318.51, 1975.53];
  for (let i = 0; i < s.length; i++) {
    const t = i / RATE;
    let v = 0;
    for (let n = 0; n < notes.length; n++) {
      const start = n * 0.075;
      if (t < start) continue;
      const local = t - start;
      v += Math.sin(TAU * notes[n] * local) * Math.exp(-5.5 * local) * 0.24;
      v += Math.sin(TAU * notes[n] * 3 * local) * Math.exp(-9 * local) * 0.05;
    }
    s[i] = v * Math.min(t * 500, 1);
  }
  return s;
}

/** Quieter version of the slash for attacks that hit nothing. */
function whiff() {
  const s = buf(0.17);
  const r = rng(373);
  let low = 0;
  for (let i = 0; i < s.length; i++) {
    const t = i / RATE;
    const p = t / 0.17;
    const env = Math.sin(Math.PI * p) * 0.55;
    const noise = r() * 2 - 1;
    low += (noise - low) * 0.07;
    const air = Math.sin(TAU * (900 - 700 * p) * t) * 0.16;
    s[i] = (low * 0.6 + air) * env;
  }
  return s;
}

function telegraph() {
  const s = buf(0.3);
  for (let i = 0; i < s.length; i++) {
    const t = i / RATE;
    const p = t / 0.3;
    const env = Math.sin(Math.PI * p) * 0.5;
    s[i] =
      (Math.sin(TAU * (300 + 420 * p) * t) * 0.5 +
        Math.sin(TAU * (600 + 840 * p) * t) * 0.2) *
      env;
  }
  return s;
}

// ---------------------------------------------------------------- bosses

/** 张角: thunder + talisman chant. */
function bossZhangjiao() {
  const s = buf(1.2);
  const r = rng(401);
  let low = 0;
  for (let i = 0; i < s.length; i++) {
    const t = i / RATE;
    const p = t / 1.2;
    const env = Math.min(t * 6, 1) * Math.exp(-2.4 * t);
    const noise = r() * 2 - 1;
    low += (noise - low) * 0.045;
    const rumble = Math.sin(TAU * (58 - 22 * p) * t) * 0.7;
    const crack =
      t > 0.42 ? (r() * 2 - 1) * Math.exp(-26 * (t - 0.42)) * 0.7 : 0;
    const chant = Math.sin(TAU * (196 + 40 * Math.sin(TAU * 3.1 * t)) * t) * 0.16;
    s[i] = (rumble + low * 0.85 + chant + crack) * env;
  }
  return s;
}

/** 吕布: charging hoofbeat + halberd drag. */
function bossLvbu() {
  const s = buf(1.0);
  const r = rng(409);
  for (let i = 0; i < s.length; i++) {
    const t = i / RATE;
    const p = t / 1.0;
    const env = Math.min(t * 9, 1) * Math.exp(-2.2 * t);
    let hoof = 0;
    for (const at of [0.02, 0.26, 0.5]) {
      if (t < at) continue;
      const local = t - at;
      hoof +=
        Math.sin(TAU * (140 - 70 * Math.min(local / 0.1, 1)) * local) *
        Math.exp(-30 * local) *
        0.7;
    }
    const drag = (r() * 2 - 1) * Math.exp(-5 * t) * 0.28;
    const growl = Math.sin(TAU * (92 - 30 * p) * t) * 0.45;
    s[i] = (hoof + drag + growl) * env;
  }
  return s;
}

/** 周瑜: fire arrow volley ignition. */
function bossZhouyu() {
  const s = buf(0.9);
  const r = rng(419);
  for (let i = 0; i < s.length; i++) {
    const t = i / RATE;
    const p = t / 0.9;
    const env = Math.min(t * 10, 1) * Math.exp(-2.8 * t);
    const noise = r() * 2 - 1;
    const roar = Math.sin(TAU * (130 - 70 * p) * t) * 0.4;
    const hiss = noise * Math.exp(-3.4 * t) * 0.55;
    const flare = t > 0.3 ? (r() * 2 - 1) * Math.exp(-30 * (t - 0.3)) * 0.5 : 0;
    s[i] = (roar + hiss + flare) * env;
  }
  return s;
}

/** 司马懿: dark blink / formation warp. */
function bossSimayi() {
  const s = buf(0.8);
  for (let i = 0; i < s.length; i++) {
    const t = i / RATE;
    const p = t / 0.8;
    const env = Math.min(t * 14, 1) * Math.exp(-3.4 * t);
    const glide =
      Math.sin(TAU * (180 + 260 * p) * t + Math.sin(TAU * 8 * t) * 1.1) * 0.45;
    const sub = Math.sin(TAU * (58 + 22 * p) * t) * 0.6;
    const shimmer = Math.sin(TAU * (1420 + 900 * p) * t) * Math.exp(-14 * t) * 0.16;
    s[i] = (glide + sub + shimmer) * env;
  }
  return s;
}

/** 左慈: illusory shimmer. */
function bossZuoci() {
  const s = buf(0.85);
  const r = rng(421);
  for (let i = 0; i < s.length; i++) {
    const t = i / RATE;
    const p = t / 0.85;
    const env = Math.min(t * 9, 1) * Math.exp(-2.9 * t);
    const shimmer =
      Math.sin(TAU * (700 + 1500 * p) * t) * 0.3 +
      Math.sin(TAU * (1050 + 2250 * p) * t) * 0.2 +
      Math.sin(TAU * (1400 + 3000 * p) * t) * 0.1;
    const air = (r() * 2 - 1) * 0.07;
    s[i] = (shimmer + air) * env;
  }
  return s;
}

/** 孟获/祝融: beast war-drum + heavy charge. */
function bossMenghuo() {
  const s = buf(1.05);
  const r = rng(431);
  for (let i = 0; i < s.length; i++) {
    const t = i / RATE;
    const env = Math.min(t * 8, 1) * Math.exp(-2.6 * t);
    let drum = 0;
    for (const at of [0.0, 0.34, 0.68]) {
      if (t < at) continue;
      const local = t - at;
      drum +=
        Math.sin(TAU * (96 - 46 * Math.min(local / 0.14, 1)) * local) *
        Math.exp(-20 * local) *
        0.8;
    }
    const beast = Math.sin(TAU * (74 + 16 * Math.sin(TAU * 2.2 * t)) * t) * 0.42;
    const breath = (r() * 2 - 1) * Math.exp(-6 * t) * 0.12;
    s[i] = (drum + beast + breath) * env;
  }
  return s;
}

function bossDeath() {
  const s = buf(1.5);
  const r = rng(439);
  let low = 0;
  for (let i = 0; i < s.length; i++) {
    const t = i / RATE;
    const p = t / 1.5;
    const env = Math.sin(Math.PI * Math.min(p * 1.4, 1)) * Math.pow(1 - p, 1.1);
    const noise = r() * 2 - 1;
    low += (noise - low) * 0.03;
    const fall = Math.sin(TAU * (150 - 118 * p) * t) * 0.8;
    const sub = Math.sin(TAU * (58 - 34 * p) * t) * 0.5;
    s[i] = (fall + sub + low * 0.8) * env;
  }
  return s;
}

function bossPhase() {
  const s = buf(0.9);
  const r = rng(443);
  for (let i = 0; i < s.length; i++) {
    const t = i / RATE;
    const p = t / 0.9;
    const env = Math.min(t * 7, 1) * Math.exp(-2.2 * t);
    const rise = Math.sin(TAU * (110 + 260 * p) * t) * 0.6;
    const tension = Math.sin(TAU * (55 + 130 * p) * t) * 0.5;
    const air = (r() * 2 - 1) * Math.exp(-4 * t) * 0.14;
    s[i] = (rise + tension + air) * env;
  }
  return s;
}

// ---------------------------------------------------------------- player

function playerDeath() {
  const s = buf(1.2);
  const r = rng(449);
  for (let i = 0; i < s.length; i++) {
    const t = i / RATE;
    const p = t / 1.2;
    const env = Math.exp(-2.6 * t) * Math.min(t * 120, 1);
    const fall = Math.sin(TAU * (260 - 210 * p) * t) * 0.6;
    const groan = Math.sin(TAU * (130 - 96 * p) * t) * 0.4;
    const air = (r() * 2 - 1) * Math.exp(-7 * t) * 0.14;
    s[i] = (fall + groan + air) * env * 0.75;
  }
  return s;
}

function reviveSustain() {
  const s = buf(0.9);
  for (let i = 0; i < s.length; i++) {
    const t = i / RATE;
    const p = t / 0.9;
    const env = Math.sin(Math.PI * p) * 0.75;
    s[i] =
      (Math.sin(TAU * (392 + 300 * p) * t) * 0.42 +
        Math.sin(TAU * (587.33 + 450 * p) * t) * 0.24 +
        Math.sin(TAU * (783.99 + 600 * p) * t) * 0.12) *
      env;
  }
  return s;
}

function ultimateActivate() {
  const s = buf(1.3);
  const r = rng(457);
  for (let i = 0; i < s.length; i++) {
    const t = i / RATE;
    const p = t / 1.3;
    const env = Math.min(t * 5, 1) * Math.exp(-1.9 * t);
    const sweepUp = Math.sin(TAU * (110 + 520 * p) * t) * 0.5;
    const brass =
      Math.sin(TAU * (220 + 440 * p) * t) * 0.28 +
      Math.sin(TAU * (330 + 660 * p) * t) * 0.16;
    const boom = Math.sin(TAU * (55 + 30 * p) * t) * 0.6;
    const air = (r() * 2 - 1) * Math.exp(-4 * t) * 0.1;
    s[i] = (sweepUp + brass + boom + air) * env;
  }
  return s;
}

// ---------------------------------------------------------------- music

/**
 * Build a seamless loop: every note's tail is wrapped around the loop
 * point so the seam is inaudible, and the whole bed is an exact number of
 * bars. Returns interleaved stereo samples.
 */
function makeLoop(seconds, voices, seed) {
  const frames = Math.floor(seconds * MUSIC_RATE);
  const fade = Math.floor(0.012 * MUSIC_RATE);
  const mono = new Float32Array(frames + fade);
  const r = rng(seed);
  for (let i = 0; i < frames + fade; i++) {
    const t = i / MUSIC_RATE;
    let v = 0;
    for (const voice of voices) {
      const start = voice.start % seconds;
      const local = t - start;
      const wrapped = local < 0 ? local + seconds : local;
      if (voice.osc) {
        v += voice.osc(wrapped, t) * voice.gain;
      }
    }
    v += (r() * 2 - 1) * 0.02;
    mono[i] = v;
  }
  // Cross-fade the overhang into the head so the loop point is seamless:
  // out[0] becomes the natural continuation of out[frames-1].
  for (let i = 0; i < fade; i++) {
    const k = i / fade;
    mono[i] = mono[i] * k + mono[frames + i] * (1 - k);
  }
  const stereo = new Float32Array(frames * 2);
  for (let i = 0; i < frames; i++) {
    // Slight stereo widening from a slow LFO on the pad.
    const t = i / MUSIC_RATE;
    const width = 0.5 + 0.5 * Math.sin((TAU * t) / 11.3);
    stereo[i * 2] = mono[i] * (0.86 + 0.14 * width);
    stereo[i * 2 + 1] = mono[i] * (0.86 + 0.14 * (1 - width));
  }
  return normalize(stereo, 0.55);
}

/** Plucked string used by the menu / overworld bed. */
function pluckVoice(freq, start, gain, decay) {
  return {
    start,
    gain,
    osc: (t) => {
      const env = Math.exp(-decay * t) * Math.min(t * 260, 1);
      return (
        Math.sin(TAU * freq * t) * 0.55 +
        Math.sin(TAU * freq * 2.01 * t) * 0.2 +
        Math.sin(TAU * freq * 3.02 * t) * 0.09
      ) * env;
    },
  };
}

function musicMenu() {
  const voices = [];
  // Guzheng-like pentatonic figure over a slow pad.
  const scale = [261.63, 293.66, 329.63, 392.0, 440.0, 523.25, 587.33, 659.25];
  const pattern = [0, 3, 5, 4, 2, 5, 7, 5, 3, 0, 4, 2];
  const step = 1.5;
  pattern.forEach((note, index) => {
    voices.push(pluckVoice(scale[note], index * step, 0.22, 2.6));
  });
  voices.push({
    start: 0,
    gain: 0.3,
    osc: (t) => {
      const swell = 0.5 + 0.5 * Math.sin((TAU * t) / 9);
      return (
        Math.sin(TAU * 130.81 * t) * 0.6 +
        Math.sin(TAU * 196.0 * t) * 0.35 +
        Math.sin(TAU * 261.63 * t) * 0.18
      ) * (0.35 + 0.65 * swell);
    },
  });
  return makeLoop(36, voices, 909);
}

function musicBoss() {
  const voices = [];
  const root = 98.0;
  const pattern = [0, 0, 3, 0, 5, 4, 3, 2];
  const step = 0.75;
  pattern.forEach((note, index) => {
    const freq = root * Math.pow(2, note / 12);
    voices.push({
      start: index * step,
      gain: 0.3,
      osc: (t) => {
        const env = Math.exp(-3.4 * t) * Math.min(t * 320, 1);
        return (
          Math.sin(TAU * freq * t) * 0.6 + Math.sin(TAU * freq * 1.5 * t) * 0.22
        ) * env;
      },
    });
  });
  voices.push({
    start: 0,
    gain: 0.42,
    osc: (t) => {
      const pulse = 0.5 + 0.5 * Math.sin((TAU * t) / 1.5);
      return Math.sin(TAU * 49.0 * t) * (0.4 + 0.6 * pulse);
    },
  });
  return makeLoop(24, voices, 911);
}

function musicResults() {
  const voices = [];
  const notes = [392.0, 523.25, 659.25, 783.99];
  notes.forEach((freq, index) => {
    voices.push(pluckVoice(freq, index * 0.9, 0.2, 1.9));
  });
  voices.push({
    start: 0,
    gain: 0.26,
    osc: (t) => {
      const swell = 0.5 + 0.5 * Math.sin((TAU * t) / 6);
      return (
        (Math.sin(TAU * 196.0 * t) * 0.6 + Math.sin(TAU * 293.66 * t) * 0.3) *
        (0.4 + 0.6 * swell)
      );
    },
  });
  return makeLoop(18, voices, 913);
}

// ---------------------------------------------------------------- output

const monoFiles = {
  // menu
  ui_move: uiMove(),
  ui_hover: uiHover(),
  ui_open: uiOpen(),
  ui_close: uiClose(),
  ui_back: uiBack(),
  ui_confirm: uiConfirm(),
  ui_locked: uiLocked(),
  node_enter: nodeEnter(),
  // combat
  hit_flesh: hitFlesh(),
  hit_clang: hitClang(),
  spear_thrust: spearThrust(),
  bow_release: bowRelease(),
  arrow_impact: arrowImpact(),
  shield_block: shieldBlock(),
  parry: parry(),
  magic_cast: magicCast(),
  heal: heal(),
  buff_apply: buffApply(),
  debuff: debuff(),
  poison_tick: poisonTick(),
  level_up: levelUp(),
  coin_1: coinPickup(1180, 1760, 359),
  coin_2: coinPickup(1320, 1980, 361),
  gold_pickup: goldPickup(),
  chest_open: chestOpen(),
  rare_pickup: rarePickup(),
  whiff: whiff(),
  telegraph: telegraph(),
  // bosses
  boss_zhangjiao: bossZhangjiao(),
  boss_lvbu: bossLvbu(),
  boss_zhouyu: bossZhouyu(),
  boss_simayi: bossSimayi(),
  boss_zuoci: bossZuoci(),
  boss_menghuo: bossMenghuo(),
  boss_death: bossDeath(),
  boss_phase: bossPhase(),
  // player
  player_death: playerDeath(),
  revive_sustain: reviveSustain(),
  ultimate_activate: ultimateActivate(),
};

for (const [name, samples] of Object.entries(monoFiles)) {
  writeWav(name, samples, 1);
  console.log(`${name}.wav  ${(samples.length / RATE).toFixed(2)}s`);
}

const stereoFiles = {
  music_menu: musicMenu(),
  music_boss: musicBoss(),
  music_results: musicResults(),
};

for (const [name, samples] of Object.entries(stereoFiles)) {
  writeWav(name, samples, 2, MUSIC_RATE);
  console.log(`${name}.wav  ${(samples.length / 2 / MUSIC_RATE).toFixed(2)}s (stereo)`);
}

console.log(`输出目录：${OUT}`);
