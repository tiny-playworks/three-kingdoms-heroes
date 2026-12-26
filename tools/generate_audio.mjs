import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const outDir = fileURLToPath(new URL("../assets/audio", import.meta.url));
fs.mkdirSync(outDir, { recursive: true });

function writeWav(filename, samples, sampleRate = 22050) {
  const numSamples = samples.length;
  const buffer = Buffer.alloc(44 + numSamples * 2);
  buffer.write("RIFF", 0);
  buffer.writeUInt32LE(36 + numSamples * 2, 4);
  buffer.write("WAVE", 8);
  buffer.write("fmt ", 12);
  buffer.writeUInt32LE(16, 16);
  buffer.writeUInt16LE(1, 20);
  buffer.writeUInt16LE(1, 22);
  buffer.writeUInt32LE(sampleRate, 24);
  buffer.writeUInt32LE(sampleRate * 2, 28);
  buffer.writeUInt16LE(2, 32);
  buffer.writeUInt16LE(16, 34);
  buffer.write("data", 36);
  buffer.writeUInt32LE(numSamples * 2, 40);
  for (let i = 0; i < numSamples; i++) {
    const v = Math.max(-1, Math.min(1, samples[i]));
    buffer.writeInt16LE(Math.round(v * 32767), 44 + i * 2);
  }
  fs.writeFileSync(path.join(outDir, filename), buffer);
}

// Pluck guzheng-style pentatonic note
function synthPluck(freq, dur, vol = 0.25, sr = 22050) {
  const n = Math.floor(dur * sr);
  const out = new Float32Array(n);
  for (let i = 0; i < n; i++) {
    const t = i / sr;
    const env = Math.min(1, t / 0.008) * Math.exp(-t * 5.2);
    const wave =
      Math.sin(2 * Math.PI * freq * t) * 0.65 +
      Math.sin(4 * Math.PI * freq * t) * 0.25 +
      Math.sin(6 * Math.PI * freq * t) * 0.1;
    out[i] = wave * env * vol;
  }
  return out;
}

// UI Click (warm wooden clack)
writeWav("ui_click.wav", synthPluck(587.33, 0.12, 0.28));
// Skill / Hit Impact
{
  const sr = 22050, n = Math.floor(0.28 * sr);
  const s = new Float32Array(n);
  for (let i = 0; i < n; i++) {
    const t = i / sr;
    const f = 190 * Math.exp(-t * 8) + 65;
    const env = Math.exp(-t * 11);
    const noise = (Math.random() * 2 - 1) * Math.exp(-t * 28) * 0.35;
    s[i] = (Math.sin(2 * Math.PI * f * t) * 0.6 + noise) * env * 0.45;
  }
  writeWav("combat_hit.wav", s);
}
// Victory Fanfare (pentatonic ascending chord)
{
  const sr = 22050, notes = [523.25, 587.33, 659.25, 783.99, 1046.5];
  const total = Math.floor(1.5 * sr);
  const s = new Float32Array(total);
  notes.forEach((f, idx) => {
    const start = Math.floor(idx * 0.16 * sr);
    const note = synthPluck(f, 0.75, 0.26, sr);
    for (let i = 0; i < note.length && start + i < total; i++) s[start + i] += note[i];
  });
  writeWav("fanfare.wav", s);
}
// Calm Pentatonic Town Loop (~8 seconds)
{
  const sr = 22050, total = Math.floor(8.0 * sr);
  const s = new Float32Array(total);
  // D major pentatonic: D4, E4, F#4, A4, B4, D5
  const seq = [
    [0.0, 293.66], [0.5, 329.63], [1.0, 369.99], [1.5, 440.0],
    [2.0, 587.33], [2.75, 493.88], [3.25, 440.0],
    [4.0, 369.99], [4.5, 440.0], [5.0, 493.88], [5.5, 440.0],
    [6.0, 369.99], [6.75, 329.63], [7.25, 293.66],
  ];
  for (const [sec, f] of seq) {
    const st = Math.floor(sec * sr);
    const n = synthPluck(f, 0.9, 0.14, sr);
    for (let i = 0; i < n.length && st + i < total; i++) s[st + i] += n[i];
  }
  writeWav("town_bgm.wav", s);
}

console.log("Generated original pentatonic audio assets!");
