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
	b.forEach((v, i) => w.writeInt16LE(Math.round(v / p * peak * Math.min(1, (n - i) / 600) * 32767), 44 + i * 2)); fs.writeFileSync(new URL(`../assets/sfx/${name.startsWith('medal_') ? '' : 'ui_'}${name}.wav`, import.meta.url), w); console.log(name.padEnd(11), (n / SR).toFixed(2) + 's');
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
b = clip(2.0); [72, 76, 79, 84, 88, 91].forEach((m, i) => { mallet(b, i * 0.07, m, 0.6, 6); bell(b, i * 0.07, m + 12, 0.16); }); for (const m of [60, 67, 76]) brass(b, 0.42, m, 0.6, 0.25, 5); save('record', b, 0.7, 0.7);
b = clip(1.4); mallet(b, 0, 67, 0.8, 5); mallet(b, 0.13, 72, 0.9, 4); for (const m of [60, 64, 67]) brass(b, 0.13, m, 0.5, 0.2, 3.5); save('done', b, 0.6);
b = clip(2.4); [[0, 76, 0.24], [0.32, 74, 0.24], [0.64, 72, 0.28]].forEach(([at, m, len]) => { brass(b, at, m - 12, len, 0.6, 3); mallet(b, at, m - 12, 0.4, 6); }); for (const m of [45, 57, 60, 64]) brass(b, 1.02, m, 0.85, 0.4, 2.6); drum(b, 1.02, 44, 0.8); save('lose', b, 0.65, 0.7);
// ---------- medals in the manner of an Atari: one or two pulse voices, sixteen steps of loudness, pitch in coarse steps, no echo ----------
// several notes are played in turn, thirty times a second, which the ear takes for a chord
const chip = (b, at, notes, len, vol, duty = 0.5, slide = 0) => { let ph = 0; put(b, at, len, (t, u) => {
	const frame = Math.floor(t * 60), f = hz(notes[Math.floor(frame / 2) % notes.length] + slide * Math.min(1, frame / 60 / len)), div = Math.round(SR * 4 / f); // the chip divides its clock: slightly off pitch
	ph = (ph + SR * 4 / div / SR) % 1; const env = Math.ceil(15 * (1 - u) ** 0.8) / 15, d = duty === 'sweep' ? 0.12 + 0.38 * ((frame % 24) / 24) : duty; return (ph < d ? 1 : -1) * env * vol; }); };
const snap = (b, at, len, vol, hold = 6) => { let v = 0, i = 0; put(b, at, len, (t, u) => { if (i++ % hold === 0) v = rnd() < 0 ? -1 : 1; return v * Math.ceil(8 * (1 - u)) / 8 * vol; }); }; // rough noise
const medal = (name, len, peak, make) => { const b = clip(len); make(b); let a = 0; for (let i = 0; i < b.length; i++) { a += (b[i] - a) * 0.62; b[i] = a; } save(name, b, peak, 0); }; // a little treble off, like a television
// bronze: two dry blips and a low wobble
medal('medal_bronze_0', 0.62, 0.42, b => { chip(b, 0, [57], 0.07, 0.8, 0.25); chip(b, 0.09, [64], 0.07, 0.8, 0.25); chip(b, 0.18, [60, 64], 0.36, 0.8, 0.5); snap(b, 0.18, 0.05, 0.3, 9); });
medal('medal_bronze_1', 0.62, 0.42, b => { chip(b, 0, [60], 0.07, 0.8, 0.25); chip(b, 0.09, [57], 0.07, 0.8, 0.25); chip(b, 0.18, [64, 67], 0.36, 0.8, 0.5); snap(b, 0.18, 0.05, 0.3, 9); });
// silver: a rising run that ends in a shimmering chord
medal('medal_silver_0', 0.95, 0.46, b => { [57, 64, 69, 72].forEach((m, i) => chip(b, i * 0.065, [m], 0.06, 0.8, 0.25)); chip(b, 0.27, [69, 72, 76], 0.58, 0.8, 'sweep'); chip(b, 0.27, [45], 0.20, 0.5, 0.5, -5); snap(b, 0.27, 0.07, 0.35, 5); });
medal('medal_silver_1', 0.95, 0.46, b => { [64, 60, 67, 72].forEach((m, i) => chip(b, i * 0.065, [m], 0.06, 0.8, 0.25)); chip(b, 0.27, [67, 72, 76], 0.58, 0.8, 'sweep'); chip(b, 0.27, [48], 0.20, 0.5, 0.5, -5); snap(b, 0.27, 0.07, 0.35, 5); });
// gold: laser slide up, a syncopated bass riff with a fast run above, sparkle at the end
const gold = (name, run, chords) => medal(name, 1.75, 0.5, b => { chip(b, 0, [45], 0.16, 0.7, 0.25, 36); [0.18, 0.30, 0.48, 0.60, 0.78].forEach((t, i) => { chip(b, t, [[45, 45, 48, 50, 52][i]], 0.10, 0.55, 0.5); snap(b, t, 0.035, i % 2 ? 0.45 : 0.25, i % 2 ? 3 : 10); });
	run.forEach((m, i) => chip(b, 0.18 + i * 0.06, [m], 0.055, 0.7, 0.25)); chip(b, 0.90, chords, 0.62, 0.8, 'sweep'); chip(b, 0.90, [45, 57], 0.40, 0.5, 0.5); snap(b, 0.90, 0.16, 0.45, 4); [93, 100, 96, 105].forEach((m, i) => chip(b, 1.18 + i * 0.07, [m], 0.10, 0.28, 0.12)); });
gold('medal_gold_0', [69, 72, 76, 72, 76, 81, 76, 81, 84, 81, 84, 88], [81, 84, 88]);
gold('medal_gold_1', [76, 69, 72, 79, 72, 76, 81, 74, 79, 84, 86, 88], [79, 84, 88]);
// new car: a riser in the dark, then the blow when the lights go on (0.95 s, see scripts/car_reveal.gd)
medal('drop', 2.5, 0.55, b => { for (let i = 0; i < 15; i++) chip(b, i * 0.06, [45 + [0, 7, 12, 19][i % 4] + Math.floor(i / 4) * 3], 0.05, 0.18 + i * 0.022, 0.25); snap(b, 0.25, 0.68, 0.10, 3);
	chip(b, 0.95, [57], 0.55, 1, 0.5, -29); snap(b, 0.95, 0.30, 0.55, 6); chip(b, 0.97, [57, 64, 69, 76], 1.35, 0.6, 'sweep'); chip(b, 0.97, [33, 45], 0.9, 0.5, 0.5); [81, 88, 93, 88, 81].forEach((m, i) => chip(b, 1.35 + i * 0.09, [m], 0.10, 0.22, 0.12)); });
medal('unlock', 0.55, 0.42, b => { [64, 69, 76].forEach((m, i) => chip(b, i * 0.05, [m], 0.05, 0.8, 0.25)); chip(b, 0.15, [76, 81], 0.34, 0.7, 'sweep'); });
