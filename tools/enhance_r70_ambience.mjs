// R70 optional recorded Foley upgrade. No music, no voice lines: only PD-author
// natural field recording and room-next-door general murmur, heavily band-limited.
// Usage: node tools/enhance_r70_ambience.mjs field.ogg street.ogg [ffmpeg-path]
// Exact source hashes from Wikimedia Commons; download links in SOURCES.json.
// The existing CC0 WAVs remain the original reproducible procedural fallback.
import fs from "node:fs";
import path from "node:path";
import crypto from "node:crypto";
import { spawnSync } from "node:child_process";
import { fileURLToPath } from "node:url";

const [fieldPath, streetPath, ffmpeg = "ffmpeg"] = process.argv.slice(2);
if (!fieldPath || !streetPath) throw new Error("Pass the two documented original recording files");
const foley = fileURLToPath(new URL("../assets/audio/foley/", import.meta.url));
const SR = 22050, size = SR * 18, fade = SR * 2;
const check = (file, sha1) => {
  if (crypto.createHash("sha1").update(fs.readFileSync(file)).digest("hex") !== sha1)
    throw new Error("Unexpected recording source SHA-1: " + file);
};
check(fieldPath, "8a88bdb353adb8361e04e65f4db5fec671352ccf");
check(streetPath, "61817027525da2444b46ab46c2f078d204a9e1c6");
function ff(args, input) {
  const r = spawnSync(ffmpeg, ["-v", "error", ...args], {
    input, maxBuffer: 32 * 1024 * 1024,
  });
  if (r.status !== 0) throw new Error(String(r.error || r.stderr));
  return r.stdout;
}
const decode = (file, filter) => {
  const raw = ff(["-i", file, "-af", filter, "-ac", "1", "-ar", String(SR), "-f", "f32le", "-"], undefined);
  return Float64Array.from({ length: raw.length / 4 }, (_, i) => raw.readFloatLE(i * 4));
};
const rms = x => Math.sqrt(x.reduce((n, a) => n + a * a, 0) / x.length);
const peak = x => x.reduce((n, a) => Math.max(n, Math.abs(a)), 0);
function loop(src, at, rev = false) {
  const off = Math.round(at * SR);
  if (off < 0 || off + size + fade > src.length) throw new Error("Loop selection outside source");
  const raw = src.slice(off, off + size + fade);
  if (rev) raw.reverse();
  const out = raw.slice(0, size);
  // Tail continues across last->first sample naturally; raised-cosine
  // overlap blends the tail back into the earlier recording over two seconds.
  for (let i = 0; i < fade; i++) {
    const w = (1 - Math.cos(Math.PI * i / (fade - 1))) / 2;
    out[i] = raw[size + i] * (1 - w) + raw[i] * w;
  }
  return out;
}
function synthLoop(src) {
  // Existing 12s texture repeated to build a new 20s excerpt; overlap
  // ensures the 18s result's endpoints are joined just like the recording.
  const raw = Float64Array.from({ length: size + fade }, (_, i) => src[i % src.length]);
  return loop(raw, 0);
}
function mix(layers, targetRmsDb, maxPeakDb) {
  const out = new Float64Array(size);
  for (const [x, weight] of layers) {
    const r = rms(x);
    if (r < 1e-8) continue;
    for (let i = 0; i < size; i++) out[i] += x[i] * weight / r;
  }
  const gain = 10 ** (targetRmsDb / 20) / rms(out);
  const ceiling = 10 ** (maxPeakDb / 20);
  // Soft-limit only the loudest transients, preserving audible low-level detail.
  // Do not raise gain after limiting: room in the mix remains guaranteed.
  return peak(out) * gain <= ceiling ? out.map(v => v * gain)
    : out.map(v => ceiling * Math.tanh(v * gain / ceiling));
}
function save(name, samples) {
  const pcm = Buffer.alloc(samples.length * 4);
  for (let i = 0; i < samples.length; i++) pcm.writeFloatLE(samples[i], i * 4);
  const output = path.join(foley, name + ".ogg");
  // Ogg Vorbis avoids runtime WAV import compression changing the sound.
  ff(["-y", "-f", "f32le", "-ar", String(SR), "-ac", "1", "-i", "-", "-map_metadata", "-1",
    "-c:a", "libvorbis", "-q:a", "5", "-fflags", "+bitexact", output], pcm);
  const sha256 = crypto.createHash("sha256").update(fs.readFileSync(output)).digest("hex");
  const db = v => (20 * Math.log10(v)).toFixed(2);
  console.log(JSON.stringify({ name, sha256, duration_s: samples.length / SR, rms_db: db(rms(samples)),
    peak_db: db(peak(samples)), raw_seam_delta: Math.abs(samples[0] - samples.at(-1)) }));
}
const outdoors = decode(fieldPath, "highpass=f=85,lowpass=f=9000");
const crowd = decode(streetPath, "highpass=f=100,lowpass=f=450:p=2,lowpass=f=450:p=2");
const fieldTexture = synthLoop(decode(path.join(foley, "amb_field.wav"), "anull"));
const streetTexture = synthLoop(decode(path.join(foley, "amb_street.wav"), "anull"));
save("amb_field", mix([[loop(outdoors, 5), 1], [fieldTexture, 0.38]], -34, -20.4));
save("amb_street", mix([[loop(crowd, 4), 0.55], [loop(crowd, 25, true), 0.45],
  [loop(crowd, 39), 0.45], [streetTexture, 0.62]], -36, -21.4));
