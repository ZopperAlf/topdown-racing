// Cuts impact and water sounds out of real recordings (all CC0, see assets/sfx/QUELLEN.md).
// Usage: node tools/make_hits.mjs <folder with decoded recordings: <freesound id>_0.f32, 44100 Hz>
import fs from 'node:fs';
const SRC = process.argv[2], R = 44100, OUT = 22050, DIR = new URL('../assets/sfx/', import.meta.url), cache = {};
const rd = id => cache[id] ??= (() => { const b = fs.readFileSync(`${SRC}/${id}_0.f32`); return new Float32Array(b.buffer.slice(b.byteOffset, b.byteOffset + b.length)); })();
const CRASH = 237375, GLASS = 592388, BODY = 798843, HOOD = 329516, SPLINTER = 569694, PLANKS = 589866, BARREL = 340533, PLASTIC = 212463, BUSH = 106113, CAR_WATER = 381698, SPLASH = 469608, PUDDLE = 563021, WADE = 627004;
// One layer: [recording, start s, length s, gain, { sp: speed, lo: low pass Hz, hi: high pass Hz, at: delay s, fade: decay power }]
function layer([id, t, len, g, o = {}]) {
	const d = rd(id), sp = o.sp ?? 1, n = Math.round(len * OUT), s = new Float32Array(n); let lp = 0, lp2 = 0, dc = 0;
	const kl = 1 - Math.exp(-2 * Math.PI * (o.lo ?? 9500) / OUT), kh = 1 - Math.exp(-2 * Math.PI * (o.hi ?? 45) / OUT);
	for (let i = 0; i < n; i++) { const x = (t - 0.004) * R + i * 2 * sp, q = Math.floor(x), v = q < 0 ? 0 : ((d[q] || 0) + (d[q + 1] || 0)) / 2; lp += (v - lp) * kl; lp2 += (lp - lp2) * kl; dc += (lp2 - dc) * kh; s[i] = (lp2 - dc) * Math.min(1, i / (o.soft ?? 30)) * Math.pow(1 - i / n, o.fade ?? 1.2); }
	const p = Math.max(...s.map(Math.abs)) || 1; return [s.map(v => v / p * g), Math.round((o.at ?? 0) * OUT)];
}
// Body of the blow: a short falling tone, felt more than heard
function thud(f0, f1, len, g) { const n = Math.round(len * OUT), s = new Float32Array(n); let ph = 0; for (let i = 0; i < n; i++) { const u = i / n; ph += 2 * Math.PI * (f0 + (f1 - f0) * Math.sqrt(u)) / OUT; s[i] = Math.sin(ph) * Math.pow(1 - u, 2.2) * g * Math.min(1, i / 25); } return [s, 0]; }
function save(name, s, looped = false) {
	const b = Buffer.alloc(44 + s.length * 2 + (looped ? 68 : 0)); b.write('RIFF', 0); b.writeUInt32LE(b.length - 8, 4); b.write('WAVEfmt ', 8); b.writeUInt32LE(16, 16); b.writeUInt16LE(1, 20); b.writeUInt16LE(1, 22); b.writeUInt32LE(OUT, 24); b.writeUInt32LE(OUT * 2, 28); b.writeUInt16LE(2, 32); b.writeUInt16LE(16, 34); b.write('data', 36); b.writeUInt32LE(s.length * 2, 40);
	s.forEach((v, i) => b.writeInt16LE(Math.round(Math.max(-1, Math.min(1, v)) * 32767), 44 + i * 2));
	if (looped) { const o = 44 + s.length * 2; b.write('smpl', o); b.writeUInt32LE(60, o + 4); b.writeUInt32LE(1, o + 36); b.writeUInt32LE(s.length - 1, o + 56); }
	fs.writeFileSync(new URL(name + '.wav', DIR), b);
}
// drive: saturation, rms: loudness of the loudest 50 ms, equal for all clips of a kind
function hit(name, parts, drive = 1.3, loud = 0.36) {
	const L = parts.map(p => Array.isArray(p[0]) || p[0] instanceof Float32Array ? p : layer(p)), n = Math.max(...L.map(([s, a]) => s.length + a)), o = new Float32Array(n);
	for (const [s, a] of L) for (let i = 0; i < s.length; i++) o[a + i] += s[i];
	const p = Math.max(...o.map(Math.abs)); let m = 0; for (let i = 0; i < n; i++) o[i] = Math.tanh(o[i] / p * drive);
	for (let i = 0; i + 1100 < n; i += 220) { let e = 0; for (let j = 0; j < 1100; j++) e += o[i + j] ** 2; m = Math.max(m, Math.sqrt(e / 1100)); }
	const q = Math.min(loud / m, 0.97 / Math.max(...o.map(Math.abs))); save(name, o.map((v, i) => v * q * Math.min(1, (n - i) / 300)));
	console.log(name.padEnd(16), (n / OUT).toFixed(2) + 's', 'rms50', (m * q).toFixed(2));
}
// heavy crashes: body blow, sheet metal, debris
hit('crash_0', [thud(120, 42, 0.30, 0.9), [BODY, 24.72, 0.37, 0.9], [CRASH, 0.42, 1.15, 0.9], [HOOD, 0.27, 0.5, 0.6, { lo: 2500 }]], 1.8);
hit('crash_1', [thud(105, 38, 0.32, 0.9), [BODY, 23.37, 0.31, 0.9], [GLASS, 0.0, 1.2, 0.8, { lo: 6500 }], [CRASH, 2.29, 0.9, 0.35, { at: 0.18 }]], 1.8);
hit('crash_2', [thud(135, 45, 0.28, 0.9), [HOOD, 0.27, 0.6, 0.9, { sp: 0.85 }], [CRASH, 0.42, 1.0, 0.7, { sp: 0.86 }], [GLASS, 1.59, 0.7, 0.4, { at: 0.12, lo: 6000 }]], 1.8);
// nudges and barriers: blows on a real car body, soft and hard
[[12.53, 0.8], [13.81, 1], [18.99, 0.95], [9.45, 1.1]].forEach(([t, sp], i) => hit(`bump_${i}`, [thud(150, 70, 0.10, 0.5), [BODY, t, 0.30, 1, { sp, lo: 3200 }]], 1.2, 0.30));
[[7.92, 1], [20.2, 0.92], [1.43, 0.85]].forEach(([t, sp], i) => hit(`wall_${i}`, [thud(130, 50, 0.18, 0.8), [BODY, t, 0.36, 1, { sp }], [HOOD, 0.27, 0.35, 0.35, { lo: 2200 }], [CRASH, 2.29, 0.35, 0.18, { at: 0.05 }]], 1.5));
[[0.01, 0.72], [17.65, 0.8]].forEach(([t, sp], i) => hit(`rock_${i}`, [thud(110, 40, 0.24, 1), [BODY, t, 0.34, 0.8, { sp, lo: 2600 }], [PLANKS, 5.38, 0.10, 0.5, { sp: 0.6, lo: 3000 }], [CRASH, 2.29, 0.5, 0.35, { at: 0.06, hi: 500 }]], 1.6));
[[GLASS, 1.87], [GLASS, 0.0]].forEach(([g, t], i) => hit(`ice_${i}`, [thud(120, 45, 0.2, 0.8), [BODY, 17.65, 0.3, 0.6, { sp: 0.9, lo: 2500 }], [g, t, 0.45, 0.6, { hi: 1200, fade: 2 }]], 1.5));
[[2.9, 0.75], [8.46, 0.7], [10.77, 0.82]].forEach(([t, sp], i) => hit(`wood_${i}`, [thud(140, 60, 0.16, 0.7), [PLANKS, t, 0.26, 1, { sp }], [SPLINTER, 1.18, 0.3, 0.4, { at: 0.03 }], [PLANKS, [3.3, 8.77, 11.05][i], 0.22, 0.3, { at: 0.17, sp: 0.9 }]], 1.4));
[[3.52, 0.8], [0.74, 0.72], [5.35, 0.88]].forEach(([t, sp], i) => hit(`barrel_${i}`, [thud(160, 80, 0.12, 0.5), [BARREL, t, 0.32, 1, { sp }], [BARREL, [4.44, 2.12, 1.68][i], 0.24, 0.35, { at: 0.24, sp: 0.95 }], [BARREL, 5.59, 0.2, 0.18, { at: 0.43 }]], 1.3, 0.32));
[[8.92, 1.25], [12.38, 1.35]].forEach(([t, sp], i) => hit(`cone_${i}`, [[PLASTIC, t, 0.20, 1, { sp }], [PLASTIC, 0.45, 0.16, 0.35, { at: 0.16, sp: 1.3 }]], 1.2, 0.28));
[[8.92, 0.62], [12.38, 0.56]].forEach(([t, sp], i) => hit(`tires_${i}`, [thud(115, 55, 0.20, 1), [PLASTIC, t, 0.28, 0.8, { sp, lo: 900 }], [BODY, 9.45, 0.25, 0.4, { sp: 0.7, lo: 700 }]], 1.4, 0.32));
[[1, 0], [0.82, 0.03]].forEach(([sp, t], i) => hit(`hay_${i}`, [thud(100, 50, 0.16, 0.6), [BUSH, t, 0.50, 0.9, { sp, lo: 6000 }]], 1.2, 0.26));
hit('land', [thud(105, 42, 0.22, 1), [BODY, 9.45, 0.3, 0.5, { lo: 900 }], [CRASH, 2.29, 0.35, 0.15, { at: 0.04 }]], 1.3, 0.30);
// water
[[0.0, 1.15, 3.94], [0.0, 0.92, 4.92], [0.08, 1.35, 5.95]].forEach(([t, sp, w], i) => hit(`splash_${i}`, [[SPLASH, t, 0.55, 1, { sp, hi: 220, fade: 1.6 }], [PUDDLE, 0.42, 0.5, 0.7, { sp, hi: 200 }], [WADE, w, 0.5, 0.35, { hi: 200 }]], 1.2, 0.28));
hit('water_in', [thud(95, 45, 0.25, 0.45), [SPLASH, 0.0, 1.0, 1, { sp: 0.8, hi: 120 }], [PUDDLE, 0.40, 1.0, 0.8, { hi: 150 }], [WADE, 4.92, 0.8, 0.3, { at: 0.1 }]], 1.3, 0.32);
hit('water_out', [[WADE, 5.95, 0.75, 0.8, { hi: 300 }], [SPLASH, 0.35, 0.8, 0.8, { hi: 300, fade: 1.5, soft: 900 }]], 1.1, 0.24);
// wheels running through water: the car in the burst water main, without its rumble
{ const [a] = [Number(process.argv[3] ?? 5.0)], d = rd(CAR_WATER), N = Math.round(2.0 * OUT), F = Math.round(0.45 * OUT), raw = new Float32Array(N + F); let l1 = 0, l2 = 0; const k = 1 - Math.exp(-2 * Math.PI * 650 / OUT);
	for (let i = 0; i < N + F; i++) { const q = Math.round(a * R) + 2 * i, v = ((d[q] || 0) + (d[q + 1] || 0)) / 2; l1 += (v - l1) * k; const h = v - l1; l2 += (h - l2) * k; raw[i] = h - l2; }
	const acc = new Float64Array(N + F + 1); raw.forEach((v, i) => acc[i + 1] = acc[i] + v * v); const W = 2200, s = raw.map((v, i) => { const x = Math.max(0, i - W), y = Math.min(N + F, i + W); return v / Math.sqrt((acc[y] - acc[x]) / (y - x) + 1e-9); }), o = new Float32Array(N);
	for (let i = 0; i < N; i++) { const u = i / F; o[i] = Math.tanh(0.17 * (u < 1 ? s[i] * Math.sin(u * Math.PI / 2) + s[N + i] * Math.cos(u * Math.PI / 2) : s[i])); } save('water_loop', o, true); }
