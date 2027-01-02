// Original procedural foley & restrained soundscape generator for R70 (#44).
// Zero external copyrighted samples; deterministic PRNG so outputs are reproducible.
import fs from "node:fs";
import path from "node:path";
import crypto from "node:crypto";
import { fileURLToPath } from "node:url";

const foleyDir = fileURLToPath(new URL("../assets/audio/foley", import.meta.url));
fs.mkdirSync(foleyDir, { recursive: true });

const SR = 22050;

function makeRng(seed) {
  let s = seed >>> 0;
  return () => {
    s = (Math.imul(1664525, s) + 1013904223) >>> 0;
    return (s / 4294967296) * 2 - 1;
  };
}

// Simple 2-pole state-variable filter for clean bandpass / lowpass / highpass sculpting
function makeSVF(sr) {
  let ic1eq = 0;
  let ic2eq = 0;
  return (x, cutoff, q = 1.0, mode = "bp") => {
    const f = Math.min(sr * 0.42, Math.max(25, cutoff));
    const g = Math.tan((Math.PI * f) / sr);
    const k = 1.0 / Math.max(0.25, q);
    const a1 = 1.0 / (1.0 + g * (g + k));
    const a2 = g * a1;
    const a3 = g * a2;
    const v3 = x - ic2eq;
    const v1 = a1 * ic1eq + a2 * v3;
    const v2 = ic2eq + a2 * ic1eq + a3 * v3;
    ic1eq = 2 * v1 - ic1eq;
    ic2eq = 2 * v2 - ic2eq;
    if (mode === "lp") return v2;
    if (mode === "hp") return x - k * v1 - v2;
    return v1; // bp
  };
}

function normalizePeak(buf, targetPeak) {
  let peak = 0;
  for (let i = 0; i < buf.length; i++) {
    const a = Math.abs(buf[i]);
    if (a > peak) peak = a;
  }
  if (peak < 1e-6) return buf;
  const g = targetPeak / peak;
  for (let i = 0; i < buf.length; i++) buf[i] *= g;
  return buf;
}

function fadeEdges(buf, fadeInSec = 0.004, fadeOutSec = 0.015) {
  const nIn = Math.min(buf.length, Math.floor(fadeInSec * SR));
  const nOut = Math.min(buf.length, Math.floor(fadeOutSec * SR));
  for (let i = 0; i < nIn; i++) buf[i] *= i / nIn;
  for (let i = 0; i < nOut; i++) buf[buf.length - 1 - i] *= i / nOut;
  return buf;
}

function makeSeamlessLoop(raw, loopSec, overlapSec = 1.2) {
  const nLoop = Math.floor(loopSec * SR);
  const nOv = Math.floor(overlapSec * SR);
  const out = new Float32Array(nLoop);
  for (let i = 0; i < nLoop; i++) out[i] = raw[i];
  for (let i = 0; i < nOv; i++) {
    const t = i / nOv;
    // Equal-power crossfade between tail and head
    const wHead = Math.sin(t * Math.PI * 0.5);
    const wTail = Math.cos(t * Math.PI * 0.5);
    out[i] = raw[i] * wHead + raw[nLoop + i] * wTail;
  }
  return out;
}

function writeWav(filename, samples) {
  const numSamples = samples.length;
  const buffer = Buffer.alloc(44 + numSamples * 2);
  buffer.write("RIFF", 0);
  buffer.writeUInt32LE(36 + numSamples * 2, 4);
  buffer.write("WAVE", 8);
  buffer.write("fmt ", 12);
  buffer.writeUInt32LE(16, 16);
  buffer.writeUInt16LE(1, 20);
  buffer.writeUInt16LE(1, 22);
  buffer.writeUInt32LE(SR, 24);
  buffer.writeUInt32LE(SR * 2, 28);
  buffer.writeUInt16LE(2, 32);
  buffer.writeUInt16LE(16, 34);
  buffer.write("data", 36);
  buffer.writeUInt32LE(numSamples * 2, 40);
  for (let i = 0; i < numSamples; i++) {
    const v = Math.max(-1, Math.min(1, samples[i]));
    buffer.writeInt16LE(Math.round(v * 32767), 44 + i * 2);
  }
  const fullPath = path.join(foleyDir, filename);
  fs.writeFileSync(fullPath, buffer);
  const sha256 = crypto.createHash("sha256").update(buffer).digest("hex");
  let peak = 0;
  let sumSq = 0;
  for (let i = 0; i < samples.length; i++) {
    const a = Math.abs(samples[i]);
    if (a > peak) peak = a;
    sumSq += samples[i] * samples[i];
  }
  const rms = Math.sqrt(sumSq / Math.max(1, samples.length));
  const peakDb = 20 * Math.log10(Math.max(1e-6, peak));
  const rmsDb = 20 * Math.log10(Math.max(1e-6, rms));
  return { file: filename, dur: +(numSamples / SR).toFixed(3), peakDb: +peakDb.toFixed(1), rmsDb: +rmsDb.toFixed(1), sha256 };
}

const results = [];

// 1. hammer_swing.wav — slow, heavy, low-centered air displacement whoosh (0.36s)
{
  const dur = 0.36;
  const n = Math.floor(dur * SR);
  const s = new Float32Array(n);
  const rng = makeRng(7001);
  const bp1 = makeSVF(SR);
  const bp2 = makeSVF(SR);
  const lp = makeSVF(SR);
  let phase = 0;
  for (let i = 0; i < n; i++) {
    const t = i / SR;
    const u = t / dur;
    // Swelling heavy arc peaking near 45% of swing
    const env = Math.pow(Math.sin(Math.min(1, u) * Math.PI), 1.35) * Math.exp(-u * 1.15);
    const white = rng();
    const fc1 = 290 - 170 * u; // drops down to ~120Hz
    const fc2 = 620 - 380 * u;
    const windLow = bp1(white, fc1, 1.35, "bp") * 1.4;
    const windMid = bp2(white, fc2, 1.0, "bp") * 0.45;
    // Subtle deep sub-whoosh chest body
    const fSub = 115 - 48 * u;
    phase += (2 * Math.PI * fSub) / SR;
    const body = Math.sin(phase) * 0.22 * env;
    s[i] = lp((windLow + windMid) * env + body, 950, 0.7, "lp");
  }
  normalizePeak(fadeEdges(s, 0.012, 0.04), 0.78);
  results.push(writeWav("hammer_swing.wav", s));
}

// 2. staff_swing.wav — brisk wooden pole swoosh with subtle hollow whistle (0.25s)
{
  const dur = 0.25;
  const n = Math.floor(dur * SR);
  const s = new Float32Array(n);
  const rng = makeRng(7002);
  const bp1 = makeSVF(SR);
  const bp2 = makeSVF(SR);
  for (let i = 0; i < n; i++) {
    const t = i / SR;
    const u = t / dur;
    const env = Math.min(1, t / 0.035) * Math.pow(1 - u, 1.55);
    const white = rng();
    const fc = 1150 - 580 * u;
    const swoosh = bp1(white, fc, 2.2, "bp");
    const whistle = bp2(white, 840 - 180 * u, 6.5, "bp") * 0.42;
    s[i] = (swoosh * 0.9 + whistle) * env;
  }
  normalizePeak(fadeEdges(s, 0.005, 0.03), 0.74);
  results.push(writeWav("staff_swing.wav", s));
}

// 3. sword_cut.wav — crisp slender blade cut with metallic sheen & tight impact (0.19s)
{
  const dur = 0.19;
  const n = Math.floor(dur * SR);
  const s = new Float32Array(n);
  const rng = makeRng(7003);
  const hp = makeSVF(SR);
  const bp = makeSVF(SR);
  let p1 = 0, p2 = 0, p3 = 0;
  for (let i = 0; i < n; i++) {
    const t = i / SR;
    const white = rng();
    const sliceEnv = Math.min(1, t / 0.003) * Math.exp(-t * 28.0);
    const sliceNoise = hp(white, 1900 + 1800 * Math.exp(-t * 35), 1.1, "hp") * sliceEnv * 0.9;
    const biteEnv = Math.exp(-t * 55.0);
    const bite = bp(white, 920, 1.2, "bp") * biteEnv * 0.7;
    // Brief fine steel shimmer (inharmonic, fast decay so it's a cut, not a bell)
    p1 += (2 * Math.PI * (3120 - 180 * t)) / SR;
    p2 += (2 * Math.PI * 5240) / SR;
    p3 += (2 * Math.PI * 1980) / SR;
    const steel = (Math.sin(p1) * 0.34 + Math.sin(p2) * 0.18 + Math.sin(p3) * 0.22) * Math.exp(-t * 34.0);
    s[i] = sliceNoise + bite + steel * 0.65;
  }
  normalizePeak(fadeEdges(s, 0.001, 0.02), 0.84);
  results.push(writeWav("sword_cut.wav", s));
}

// 4. spear_pierce.wav — focused puncture thump + leather/cloth rip + shaft pulse (0.21s)
{
  const dur = 0.21;
  const n = Math.floor(dur * SR);
  const s = new Float32Array(n);
  const rng = makeRng(7004);
  const bpTear = makeSVF(SR);
  const lpBody = makeSVF(SR);
  let pThump = 0;
  for (let i = 0; i < n; i++) {
    const t = i / SR;
    const white = rng();
    // Puncturing impact transient
    const fThump = 360 * Math.exp(-t * 38.0) + 92;
    pThump += (2 * Math.PI * fThump) / SR;
    const punch = Math.sin(pThump) * Math.exp(-t * 24.0) * 0.85;
    // Short fibrous cloth/armor puncture tear
    const tearEnv = Math.min(1, t / 0.006) * Math.exp(-Math.max(0, t - 0.008) * 32.0);
    const tear = bpTear(white, 2100 - 900 * t / dur, 1.4, "bp") * tearEnv * 0.95;
    // Subtle wooden shaft recoil resonance
    const shaft = Math.sin(2 * Math.PI * 265 * t) * Math.exp(-t * 28.0) * 0.22;
    s[i] = lpBody(punch + shaft, 650, 0.7, "lp") + tear;
  }
  normalizePeak(fadeEdges(s, 0.001, 0.02), 0.84);
  results.push(writeWav("spear_pierce.wav", s));
}

// 5. staff_knock.wav — crisp dry hardwood knock (distinct from heavy.ogg hammer thud) (0.16s)
{
  const dur = 0.16;
  const n = Math.floor(dur * SR);
  const s = new Float32Array(n);
  const rng = makeRng(7005);
  const bpClick = makeSVF(SR);
  for (let i = 0; i < n; i++) {
    const t = i / SR;
    const white = rng();
    // Sharp dry wood contact snap
    const snap = bpClick(white, 1550, 1.8, "bp") * Math.exp(-t * 95.0) * 1.1;
    // Hardwood modal resonances (dry, fast decay)
    const m1 = Math.sin(2 * Math.PI * 520 * t) * Math.exp(-t * 32.0) * 0.55;
    const m2 = Math.sin(2 * Math.PI * 1190 * t) * Math.exp(-t * 48.0) * 0.42;
    const m3 = Math.sin(2 * Math.PI * 2140 * t) * Math.exp(-t * 68.0) * 0.22;
    const low = Math.sin(2 * Math.PI * (185 * Math.exp(-t * 22) + 80) * t) * Math.exp(-t * 28.0) * 0.35;
    s[i] = snap + m1 + m2 + m3 + low;
  }
  normalizePeak(fadeEdges(s, 0.001, 0.015), 0.82);
  results.push(writeWav("staff_knock.wav", s));
}

// 6. shield_contact.wav — solid wood-and-leather shield face contact (NOT a metallic parry/negate) (0.24s)
{
  const dur = 0.24;
  const n = Math.floor(dur * SR);
  const s = new Float32Array(n);
  const rng = makeRng(7006);
  const bpWood = makeSVF(SR);
  let pSub = 0;
  for (let i = 0; i < n; i++) {
    const t = i / SR;
    const white = rng();
    const fSub = 145 * Math.exp(-t * 22.0) + 62;
    pSub += (2 * Math.PI * fSub) / SR;
    // Heavy leather-bound wooden board thump
    const board = Math.sin(pSub) * Math.exp(-t * 16.0) * 0.85;
    const plank = (
      Math.sin(2 * Math.PI * 238 * t) * 0.45 * Math.exp(-t * 22.0) +
      Math.sin(2 * Math.PI * 462 * t) * 0.30 * Math.exp(-t * 30.0) +
      Math.sin(2 * Math.PI * 830 * t) * 0.16 * Math.exp(-t * 42.0)
    );
    const slap = bpWood(white, 720, 1.3, "bp") * Math.exp(-t * 45.0) * 0.85;
    // Tiny damped iron stud knock on initial strike only
    const stud = Math.sin(2 * Math.PI * 1680 * t) * Math.exp(-t * 65.0) * 0.14;
    s[i] = board + plank + slap + stud;
  }
  normalizePeak(fadeEdges(s, 0.001, 0.025), 0.84);
  results.push(writeWav("shield_contact.wav", s));
}

// 7. ward_chime.wav — clear, restrained ceramic/jade resonance ONLY for genuine hit.immune (0.48s)
{
  const dur = 0.48;
  const n = Math.floor(dur * SR);
  const s = new Float32Array(n);
  const rng = makeRng(7007);
  const bp = makeSVF(SR);
  for (let i = 0; i < n; i++) {
    const t = i / SR;
    const atk = Math.min(1, t / 0.006);
    const tap = bp(rng(), 2800, 2.0, "bp") * Math.exp(-t * 180.0) * 0.18;
    // Warm jade-like harmonic cluster (distinct from harsh UI bells)
    const tone = (
      Math.sin(2 * Math.PI * 1046.5 * t) * 0.46 * Math.exp(-t * 6.5) +
      Math.sin(2 * Math.PI * 1568.0 * t) * 0.30 * Math.exp(-t * 8.2) +
      Math.sin(2 * Math.PI * 2489.0 * t) * 0.18 * Math.exp(-t * 11.5) +
      Math.sin(2 * Math.PI * 3322.0 * t) * 0.09 * Math.exp(-t * 15.0)
    );
    s[i] = (tone * atk + tap);
  }
  normalizePeak(fadeEdges(s, 0.002, 0.04), 0.72);
  results.push(writeWav("ward_chime.wav", s));
}

// 8. body_hurt_1.wav & body_hurt_2.wav — grounded padded-cloth torso impact thud (no voice spam)
for (const [idx, dur, baseF, seed] of [[1, 0.14, 128, 7008], [2, 0.16, 112, 7009]]) {
  const n = Math.floor(dur * SR);
  const s = new Float32Array(n);
  const rng = makeRng(seed);
  const lp = makeSVF(SR);
  let p = 0;
  for (let i = 0; i < n; i++) {
    const t = i / SR;
    const f = baseF * Math.exp(-t * 24.0) + 52;
    p += (2 * Math.PI * f) / SR;
    const thud = Math.sin(p) * Math.exp(-t * 22.0) * 0.85;
    const cloth = lp(rng(), 680 - 250 * (t / dur), 0.9, "lp") * Math.exp(-t * 36.0) * 0.55;
    s[i] = thud + cloth;
  }
  normalizePeak(fadeEdges(s, 0.002, 0.02), 0.72);
  results.push(writeWav(`body_hurt_${idx}.wav`, s));
}

// 9. ko_fall.wav — heavy body collapse onto dirt/stone + subtle gear settle (0.48s)
{
  const dur = 0.48;
  const n = Math.floor(dur * SR);
  const s = new Float32Array(n);
  const rng = makeRng(7010);
  const lp = makeSVF(SR);
  const bp = makeSVF(SR);
  let p1 = 0, p2 = 0;
  for (let i = 0; i < n; i++) {
    const t = i / SR;
    const white = rng();
    // Primary fall impact at t=0.02s
    const t1 = Math.max(0, t - 0.02);
    const e1 = t >= 0.02 ? Math.exp(-t1 * 14.0) : 0;
    p1 += (2 * Math.PI * (105 * Math.exp(-t1 * 18.0) + 46)) / SR;
    const thump1 = Math.sin(p1) * e1 * 0.85;
    // Secondary shoulder/gear settle at t=0.20s
    const t2 = Math.max(0, t - 0.20);
    const e2 = t >= 0.20 ? Math.exp(-t2 * 18.0) : 0;
    p2 += (2 * Math.PI * (135 * Math.exp(-t2 * 22.0) + 56)) / SR;
    const thump2 = Math.sin(p2) * e2 * 0.48;
    // Gravel/cloth slide
    const slide = lp(white, 520, 0.8, "lp") * Math.exp(-Math.abs(t - 0.14) * 11.0) * 0.45;
    // Faint armor plate settle rattle
    const gear = bp(white, 2400, 3.2, "bp") * (e1 * 0.14 + e2 * 0.22);
    s[i] = thump1 + thump2 + slide + gear;
  }
  normalizePeak(fadeEdges(s, 0.004, 0.04), 0.80);
  results.push(writeWav("ko_fall.wav", s));
}

// 10. amb_field.wav — 12s seamless open-plains light breeze + soft distant cicada/bird air (peak <= -20 dBFS)
{
  const loopSec = 12.0;
  const ovSec = 1.6;
  const totalN = Math.floor((loopSec + ovSec) * SR);
  const raw = new Float32Array(totalN);
  const rng = makeRng(7011);
  const bpWind = makeSVF(SR);
  const lpAir = makeSVF(SR);
  // Sparse, soft natural field cricket/cicada pulses and two distant bird calls
  const chirps = [1.4, 1.85, 5.8, 6.25, 9.7, 10.15];
  const birds = [[3.4, 2150, 2650, 0.16], [8.2, 2400, 1980, 0.18]];
  for (let i = 0; i < totalN; i++) {
    const t = i / SR;
    const white = rng();
    const gust = 0.55 + 0.45 * Math.sin(2 * Math.PI * t / 12.0 + 0.4);
    const wind = bpWind(white, 480 + 140 * gust, 1.4, "bp") * (0.28 + 0.22 * gust);
    const softAir = lpAir(white, 340, 0.6, "lp") * 0.18;
    let insect = 0;
    for (const cs of chirps) {
      const dt = t - cs;
      if (dt >= 0 && dt < 0.26) {
        const pulse = Math.pow(Math.sin(Math.PI * dt / 0.26), 2.0) * (0.5 + 0.5 * Math.sin(2 * Math.PI * 34 * dt));
        insect += (Math.sin(2 * Math.PI * 3680 * t) * 0.6 + Math.sin(2 * Math.PI * 3840 * t) * 0.4) * pulse * 0.045;
      }
    }
    let bird = 0;
    for (const [bs, f0, f1, bd] of birds) {
      const dt = t - bs;
      if (dt >= 0 && dt < bd) {
        const u = dt / bd;
        const env = Math.sin(Math.PI * u) * Math.sin(Math.PI * u);
        const f = f0 + (f1 - f0) * u;
        bird += Math.sin(2 * Math.PI * f * dt) * env * 0.032;
      }
    }
    raw[i] = wind + softAir + insect + bird;
  }
  const looped = makeSeamlessLoop(raw, loopSec, ovSec);
  normalizePeak(looped, 0.095); // ~ -20.4 dBFS
  results.push(writeWav("amb_field.wav", looped));
}

// 11. amb_street.wav — 12s restrained Han town lane air + subtle wooden eaves/distant timber knocks (peak <= -21 dBFS)
{
  const loopSec = 12.0;
  const ovSec = 1.6;
  const totalN = Math.floor((loopSec + ovSec) * SR);
  const raw = new Float32Array(totalN);
  const rng = makeRng(7012);
  const bpAir = makeSVF(SR);
  const lpWarm = makeSVF(SR);
  // Sparse distant wooden cart/signpost creak & soft muted wooden taps (organic street life without fake crowd noise)
  const woodTaps = [2.1, 2.55, 6.8, 7.25, 10.4];
  const creaks = [4.5, 9.2];
  for (let i = 0; i < totalN; i++) {
    const t = i / SR;
    const white = rng();
    const swell = 0.65 + 0.35 * Math.sin(2 * Math.PI * t / 12.0 + 1.3);
    const air = bpAir(white, 420 + 60 * swell, 1.2, "bp") * 0.24 * swell;
    const warm = lpWarm(white, 260, 0.65, "lp") * 0.20;
    let tap = 0;
    for (const wt of woodTaps) {
      const dt = t - wt;
      if (dt >= 0 && dt < 0.08) {
        tap += (Math.sin(2 * Math.PI * 380 * dt) * 0.6 + Math.sin(2 * Math.PI * 790 * dt) * 0.35) * Math.exp(-dt * 48) * 0.048;
      }
    }
    let creak = 0;
    for (const ct of creaks) {
      const dt = t - ct;
      if (dt >= 0 && dt < 0.28) {
        const env = Math.sin(Math.PI * dt / 0.28);
        creak += Math.sin(2 * Math.PI * (310 + 38 * Math.sin(dt * 14)) * dt) * env * 0.018;
      }
    }
    raw[i] = air + warm + tap + creak;
  }
  const looped = makeSeamlessLoop(raw, loopSec, ovSec);
  normalizePeak(looped, 0.085); // ~ -21.4 dBFS
  results.push(writeWav("amb_street.wav", looped));
}

// 12. amb_room.wav — 10s quiet warm wooden interior room tone + gentle hearth/timber warmth (peak <= -23 dBFS)
{
  const loopSec = 10.0;
  const ovSec = 1.5;
  const totalN = Math.floor((loopSec + ovSec) * SR);
  const raw = new Float32Array(totalN);
  const rng = makeRng(7013);
  const bpAir = makeSVF(SR);
  const lpAir = makeSVF(SR);
  const ticks = [2.4, 6.9];
  for (let i = 0; i < totalN; i++) {
    const t = i / SR;
    const white = rng();
    const tone = bpAir(white, 310, 0.9, "bp") * 0.22 + lpAir(white, 210, 0.6, "lp") * 0.18;
    let tick = 0;
    for (const tt of ticks) {
      const dt = t - tt;
      if (dt >= 0 && dt < 0.06) {
        tick += (Math.sin(2 * Math.PI * 510 * dt) * 0.55 + Math.sin(2 * Math.PI * 1040 * dt) * 0.35) * Math.exp(-dt * 65) * 0.042;
      }
    }
    raw[i] = tone + tick;
  }
  const looped = makeSeamlessLoop(raw, loopSec, ovSec);
  normalizePeak(looped, 0.07); // ~ -23.1 dBFS
  results.push(writeWav("amb_room.wav", looped));
}

console.log(JSON.stringify(results, null, 2));
