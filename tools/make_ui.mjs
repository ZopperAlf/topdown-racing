// Renders the signals of the game: menu, countdown, checkpoints and results. Everything synthesised, no samples.
// Usage from the project folder: node tools/make_ui.mjs
import fs from 'node:fs';
const SR = 32000, TAU = Math.PI * 2, hz = m => 440 * 2 ** ((m - 69) / 12);
let seed = 7; const rnd = () => ((seed = (seed * 48271) % 2147483647) / 2147483647) * 2 - 1;
const clip = len => new Float32Array(Math.round(len * SR));
const put = (b, at, len, fn) => { const s = Math.round(at * SR), n = Math.round(len * SR); for (let i = 0; i < n && s + i < b.length; i++) b[s + i] += fn(i / SR, i / n); };
// Marimba-like bar: the fourth harmonic gives the wooden knock
const mallet = (b, at, m, amp, ring = 7) => { const f = hz(m); put(b, at, 0.9, (t, u) => (Math.sin(TAU * f * t) * Math.exp(-ring * t) + 0.28 * Math.sin(TAU * f * 3.98 * t) * Math.exp(-ring * 4.5 * t) + 0.10 * Math.sin(TAU * f * 9.1 * t) * Math.exp(-60 * t)) * Math.min(1, t / 0.002) * (1 - u) * amp); };
const bell = (b, at, m, amp, ring = 3) => { const f = hz(m); put(b, at, 1.6, (t, u) => (Math.sin(TAU * f * t) + 0.5 * Math.sin(TAU * f * 2.76 * t) * Math.exp(-4 * t) + 0.25 * Math.sin(TAU * f * 5.4 * t) * Math.exp(-9 * t)) * Math.exp(-ring * t) * Math.min(1, t / 0.003) * (1 - u) * amp); };
// Soft synth brass: two detuned voices that open up after the attack
const brass = (b, at, m, len, amp, bright = 6) => { for (const d of [-0.0025, 0.0025]) { const f = hz(m) * (1 + d); put(b, at, len + 0.18, t => { const env = Math.min(1, t / 0.03) * (t > len ? Math.max(0, 1 - (t - len) / 0.18) : 1), cut = bright * (0.35 + 0.65 * Math.min(1, t / 0.09)) * (1 - 0.25 * Math.min(1, t / len)); let v = 0; for (let h = 1; h < 16; h++) v += Math.sin(TAU * f * h * t + 0.06 * Math.sin(TAU * 5 * t) * Math.min(1, t)) / h / (1 + (h / cut) ** 3); return v * env * amp * 0.5; }); } };
const drum = (b, at, f, amp) => put(b, at, 0.5, (t, u) => Math.sin(TAU * (f * t + 1.1 * (1 - Math.exp(-t * 28)))) * Math.exp(-7 * t) * (1 - u) * amp);
const cymbal = (b, at, len, amp) => { let a = 0; put(b, at, len, (t, u) => { const w = rnd(), h = w - a; a += (w - a) * 0.55; return h * Math.exp(-3.2 * t) * (1 - u) * Math.min(1, t / 0.004) * amp; }); };
const air = (b, at, len, amp) => { let a = 0, c = 0; put(b, at, len, (t, u) => { a += (rnd() - a) * (0.08 + 0.35 * u); c += (a - c) * 0.05; return (a - c) * Math.sin(Math.PI * u) ** 2 * amp; }); };
function room(b, mix) { const d = Float32Array.from(b); for (const [ms, g] of [[37, 0.5], [59, 0.42], [83, 0.34], [127, 0.26], [181, 0.18], [251, 0.12]]) { const k = Math.round(ms * SR / 1000); let lp = 0; for (let i = k; i < b.length; i++) { lp += (d[i - k] - lp) * 0.35; b[i] += lp * g * mix; } } }
function save(name, b, peak, mix = 0.5) {
	room(b, mix); const p = Math.max(...b.map(Math.abs)), n = b.length, w = Buffer.alloc(44 + n * 2);
	w.write('RIFF', 0); w.writeUInt32LE(w.length - 8, 4); w.write('WAVEfmt ', 8); w.writeUInt32LE(16, 16); w.writeUInt16LE(1, 20); w.writeUInt16LE(1, 22); w.writeUInt32LE(SR, 24); w.writeUInt32LE(SR * 2, 28); w.writeUInt16LE(2, 32); w.writeUInt16LE(16, 34); w.write('data', 36); w.writeUInt32LE(n * 2, 40);
	b.forEach((v, i) => w.writeInt16LE(Math.round(v / p * peak * Math.min(1, (n - i) / 600) * 32767), 44 + i * 2)); fs.writeFileSync(new URL(`../assets/sfx/ui_${name}.wav`, import.meta.url), w); console.log(name.padEnd(11), (n / SR).toFixed(2) + 's');
}
let b;
b = clip(0.22); mallet(b, 0, 76, 1, 22); mallet(b, 0.035, 81, 0.55, 24); save('click', b, 0.5, 0.25);
b = clip(0.30); mallet(b, 0, 76, 0.8, 18); mallet(b, 0.07, 69, 1, 16); save('back', b, 0.5, 0.3);
b = clip(0.85); [57, 64, 69, 76].forEach((m, i) => mallet(b, i * 0.055, m + 12, 0.7 + i * 0.1, 9)); brass(b, 0.16, 69, 0.22, 0.35); brass(b, 0.16, 76, 0.22, 0.25); air(b, 0, 0.4, 0.5); save('start', b, 0.7);
// start lights and GO
b = clip(0.45); mallet(b, 0, 64, 0.8, 10); brass(b, 0, 64, 0.13, 0.5, 4); save('light', b, 0.6, 0.35);
b = clip(0.95); for (const m of [64, 71, 76, 80]) brass(b, 0, m, 0.38, 0.45, 9); bell(b, 0, 88, 0.3, 5); drum(b, 0, 62, 0.8); save('go', b, 0.8);
// last seconds of the time limit: dry wooden tick over a soft heartbeat
b = clip(0.24); mallet(b, 0, 81, 0.6, 34); drum(b, 0, 70, 0.55); save('tick', b, 0.5, 0.15);
b = clip(0.9); mallet(b, 0, 74, 0.8, 8); mallet(b, 0.08, 81, 1, 7); bell(b, 0.08, 93, 0.18, 6); save('checkpoint', b, 0.6);
b = clip(1.1); [72, 76, 79].forEach((m, i) => mallet(b, i * 0.075, m, 0.8, 7)); bell(b, 0.15, 91, 0.25, 5); save('lap', b, 0.6);
b = clip(0.55); air(b, 0, 0.3, 1.2); mallet(b, 0.10, 69, 0.5, 11); mallet(b, 0.17, 76, 0.6, 11); save('respawn', b, 0.45);
// results, all around C major / A minor like the menu music
b = clip(3.3); for (const [at, m, len] of [[0, 67, 0.10], [0.14, 67, 0.10], [0.28, 67, 0.10], [0.42, 72, 0.34], [0.84, 71, 0.12], [1.0, 72, 0.12], [1.16, 74, 0.16]]) { brass(b, at, m, len, 0.8, 8); brass(b, at, m - 5, len, 0.4, 6); drum(b, at, 58, 0.35); }
for (const m of [60, 67, 72, 76, 79]) brass(b, 1.40, m, 1.1, 0.5, 9); brass(b, 1.40, 48, 1.1, 0.5, 5); drum(b, 1.40, 50, 1); cymbal(b, 1.40, 1.7, 0.45); [84, 88, 91, 96].forEach((m, i) => bell(b, 1.48 + i * 0.09, m, 0.22)); save('win', b, 0.85, 0.7);
b = clip(2.1); [60, 64, 67].forEach((m, i) => brass(b, i * 0.15, m + 12, 0.12, 0.6, 7)); for (const m of [60, 67, 72, 76]) brass(b, 0.45, m, 0.75, 0.42, 7); drum(b, 0.45, 55, 0.7); cymbal(b, 0.45, 1.0, 0.2); [84, 91].forEach((m, i) => bell(b, 0.5 + i * 0.1, m, 0.2)); save('podium', b, 0.78, 0.6);
b = clip(2.0); [72, 76, 79, 84, 88, 91].forEach((m, i) => { mallet(b, i * 0.07, m, 0.6, 6); bell(b, i * 0.07, m + 12, 0.16); }); for (const m of [60, 67, 76]) brass(b, 0.42, m, 0.6, 0.25, 5); save('record', b, 0.7, 0.7);
b = clip(1.4); mallet(b, 0, 67, 0.8, 5); mallet(b, 0.13, 72, 0.9, 4); for (const m of [60, 64, 67]) brass(b, 0.13, m, 0.5, 0.2, 3.5); save('done', b, 0.6);
b = clip(2.4); [[0, 76, 0.24], [0.32, 74, 0.24], [0.64, 72, 0.28]].forEach(([at, m, len]) => { brass(b, at, m - 12, len, 0.6, 3); mallet(b, at, m - 12, 0.4, 6); }); for (const m of [45, 57, 60, 64]) brass(b, 1.02, m, 0.85, 0.4, 2.6); drum(b, 1.02, 44, 0.8); save('lose', b, 0.65, 0.7);
