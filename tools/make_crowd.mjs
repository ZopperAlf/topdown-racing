// Cuts the spectators out of real recordings (all CC0, see assets/sfx/QUELLEN.md): short calls of real voices, no steady roar,
// which would sound like tyre noise. Every country adds something of its own: air horn, whistles, hand drum, cowbells.
// Usage: node tools/make_crowd.mjs <folder with decoded recordings: <freesound id>_<channel>.f32, 44100 Hz>
import fs from 'node:fs';
const SRC = process.argv[2], IN = 44100, SR = 22050, TAU = Math.PI * 2, cache = {};
let seed = 11; const rnd = () => (seed = (seed * 48271) % 2147483647) / 2147483647, ns = () => rnd() * 2 - 1;
const raw = (id, c) => cache[id + '_' + c] ??= (() => { const f = `${SRC}/${id}_${c}.f32`, b = fs.readFileSync(fs.existsSync(f) ? f : `${SRC}/${id}_0.f32`); return new Float32Array(b.buffer.slice(b.byteOffset, b.byteOffset + b.length)); })();
// One piece: [recording, start s, length s, { sp: speed, in: fade in s, out: fade out s, g: gain, at: delay s, lo: low pass Hz, pan: -1 to 1 }], both channels at the same loudness
function cut([id, t, len, o = {}]) {
	const n = Math.round(len * SR), sp = o.sp ?? 1, kl = 1 - Math.exp(-TAU * (o.lo ?? 5200) / SR), kh = 1 - Math.exp(-TAU * 190 / SR), ch = [0, 1].map(c => {
		const d = raw(id, c), s = new Float32Array(n); let a = 0, b = 0, h = 0, h2 = 0;
		for (let i = 0; i < n; i++) { const x = (t * SR + i * sp) * 2, q = Math.floor(x); const v = ((d[q] || 0) + (d[q + 1] || 0)) / 2; a += (v - a) * kl; b += (a - b) * kl; h += (b - h) * kh; h2 += (b - h - h2) * kh; s[i] = (b - h - h2) * Math.min(1, i / SR / (o.in ?? 0.05)) * Math.min(1, (n - i) / SR / (o.out ?? 0.7)) ** 1.5; }
		return s; });
	const e = Math.sqrt(ch.reduce((v, s) => v + s.reduce((w, x) => w + x * x, 0), 0) / n / 2) || 1;
	return { ch: ch.map((s, c) => s.map(v => v / e * (o.g ?? 1) * (1 + (c ? 1 : -1) * (o.pan ?? 0)))), at: Math.round((o.at ?? 0) * SR) };
}
function write(name, rms, parts, extra) {
	const P = parts.map(cut), n = Math.max(...P.map(p => p.at + p.ch[0].length)), out = [new Float32Array(n), new Float32Array(n)];
	for (const p of P) for (const c of [0, 1]) p.ch[c].forEach((v, i) => out[c][p.at + i] += v);
	if (extra) { const e = new Float32Array(n); extra(e); for (const [c, ms, g] of [[0, 0, 1], [1, 0, 0.8], [0, 31, 0.3], [1, 23, 0.4]]) { const k = Math.round(ms * SR / 1000); for (let i = k; i < n; i++) out[c][i] += e[i - k] * g; } }
	let sum = 0, peak = 0; for (const s of out) for (let i = 0; i < n; i++) { s[i] *= Math.min(1, (n - i) / 1500); s[i] = Math.tanh(s[i] * 0.3); sum += s[i] ** 2; peak = Math.max(peak, Math.abs(s[i])); }
	// Equally loud to the ear: bells, horns and whistles lie where it is most sensitive, so the lows count less and the loudest moment decides
	let a = 0, worst = 0, e = 0; const y = out[0].map(v => { a += (v - a) * (1 - Math.exp(-TAU * 1000 / SR)); return v - a; }), m = 2205;
	for (let i = 0; i < n; i++) { e += y[i] ** 2 - (i >= m ? y[i - m] ** 2 : 0); worst = Math.max(worst, e); }
	const g = Math.min(rms * 0.75 / Math.sqrt(worst / m), 0.9 / peak), w = Buffer.alloc(44 + n * 4);
	w.write('RIFF', 0); w.writeUInt32LE(w.length - 8, 4); w.write('WAVEfmt ', 8); w.writeUInt32LE(16, 16); w.writeUInt16LE(1, 20); w.writeUInt16LE(2, 22); w.writeUInt32LE(SR, 24); w.writeUInt32LE(SR * 4, 28); w.writeUInt16LE(4, 32); w.writeUInt16LE(16, 34); w.write('data', 36); w.writeUInt32LE(n * 4, 40);
	for (let i = 0; i < n; i++) for (const c of [0, 1]) w.writeInt16LE(Math.round(out[c][i] * g * 32767), 44 + (i * 2 + c) * 2);
	fs.writeFileSync(new URL(`../assets/sfx/crowd_${name}.wav`, import.meta.url), w); console.log(name.padEnd(14), (n / SR).toFixed(1) + 's', 'rms', (Math.sqrt(sum / n / 2) * g).toFixed(3), 'peak', (peak * g).toFixed(2));
}
const horn = (at, len, g = 0.9) => o => { let p = 0; for (let i = 0; i < len * SR; i++) { const u = i / SR / len; p += 415 / SR; o[Math.round(at * SR) + i] += Math.tanh(4 * Math.sin(TAU * p) + 2 * Math.sin(TAU * p * 1.26)) * Math.min(1, u * 20, (1 - u) * 12) * g * 0.6; } };
const whistle = (at, len, f, g = 0.8) => o => { let p = 0; for (let i = 0; i < len * SR; i++) { const u = i / SR / len; p += f(u) / SR; o[Math.round(at * SR) + i] += (Math.sin(TAU * p) + ns() * 0.06) * Math.min(1, u * 12, (1 - u) * 8) * g; } };
const drum = (at, f, g) => o => { let p = 0; for (let i = 0; i < 0.3 * SR; i++) { const t = i / SR; p += f * (1 + 0.5 * Math.exp(-t * 40)) / SR; const j = Math.round(at * SR) + i; if (j < o.length) o[j] += (Math.sin(TAU * p) * Math.exp(-t * (f > 200 ? 26 : 13)) + ns() * 0.3 * Math.exp(-t * 130)) * g; } };
const bell = (at, f, g) => o => { for (let i = 0; i < 0.35 * SR; i++) { const t = i / SR, j = Math.round(at * SR) + i; if (j < o.length) o[j] += (Math.sin(TAU * f * t) + 0.7 * Math.sin(TAU * f * 1.51 * t) + 0.35 * Math.sin(TAU * f * 2.66 * t)) * Math.exp(-t * 15) * Math.min(1, i / 20) * g; } };
const all = (...l) => o => l.forEach(f => f(o));
const rhythm = (t0, bars, g) => Array.from({ length: bars }, (_, b) => [[0, 92], [0.17, 410], [0.51, 410], [0.68, 92], [1.02, 410], [1.19, 410]].map(([t, f]) => drum(t0 + b * 1.36 + t, f, f < 200 ? g : g * 0.6))).flat();
const cows = (end, g) => [610, 745, 890].flatMap(f => { const l = []; for (let t = 0.05 + 0.2 * rnd(); t < end; t += 0.21 + 0.07 * rnd()) l.push(bell(t, f, g * (0.6 + 0.4 * rnd()))); return l; });
const SMALL = 264377, LARGE = 763829, YAHOO = 511788, BRIEF = 752709, BAR = 863035, SHOW = 455659;
// ---------- greetings that fit everywhere ----------
write('cheer_0', 0.11, [[SMALL, 2.2, 2.4]]);
write('cheer_1', 0.11, [[SMALL, 10.0, 2.2, { out: 1.0 }]]);
write('cheer_2', 0.11, [[SMALL, 18.6, 2.5, { sp: 1.05 }]]);
write('cheer_3', 0.10, [[LARGE, 1.0, 2.6, { out: 1.1 }]]);
write('cheer_4', 0.10, [[YAHOO, 0.2, 1.5, { g: 1.2 }], [SMALL, 15.0, 2.0, { at: 0.25, g: 0.5 }]]);
write('cheer_5', 0.10, [[BRIEF, 0.3, 2.3], [BAR, 0.6, 2.2, { g: 0.6 }]]);
// ---------- what is typical for the country, two each ----------
write('sonnenwald_0', 0.11, [[SMALL, 5.2, 2.6]], horn(0.3, 0.8));
write('sonnenwald_1', 0.11, [[YAHOO, 3.9, 1.6], [LARGE, 9.5, 2.5, { at: 0.2, g: 0.6 }]], all(horn(0.5, 0.22), horn(0.8, 0.22), horn(1.1, 0.6)));
write('regenwald_0', 0.11, [[LARGE, 6.6, 2.6]], all(whistle(0.25, 0.7, u => u < 0.55 ? 1900 + 1500 * u : 2725 - 1700 * (u - 0.55)), whistle(1.35, 0.5, u => 2100 + 900 * Math.sin(Math.PI * u), 0.5)));
write('regenwald_1', 0.11, [[SMALL, 12.6, 2.4], [SHOW, 9.3, 2.0, { g: 0.4, at: 0.3 }]], whistle(0.5, 0.8, u => 2000 + 700 * Math.sin(TAU * 1.5 * u), 0.6));
write('wueste_0', 0.11, [[SMALL, 7.4, 2.9, { sp: 0.96 }]], all(...rhythm(0.05, 2, 1.5)));
write('wueste_1', 0.11, [[LARGE, 3.9, 2.9, { g: 0.9 }]], all(...rhythm(0.05, 2, 1.3), whistle(0.4, 1.5, u => 1050 * (1 + 0.09 * Math.sin(TAU * 17 * u)), 0.5), whistle(0.7, 1.4, u => 1180 * (1 + 0.09 * Math.sin(TAU * 15 * u)), 0.35)));
write('schneenacht_0', 0.08, [[SMALL, 20.9, 2.6]], all(...cows(2.1, 0.3)));
write('schneenacht_1', 0.08, [[LARGE, 11.0, 2.6]], all(...cows(1.3, 0.32), horn(1.4, 0.5, 0.2)));
// ---------- startled: two or three men, short and not too loud ----------
const OH = 170780, OH2 = 436108, AAH = 251719, SHOUT = 68135, AH = 798370, AH2 = 798368, Q = { in: 0.006, out: 0.14 };
write('gasp_0', 0.085, [[OH, 0.10, 0.42, { ...Q, sp: 1.1, pan: -0.3 }], [AAH, 0, 0.26, { ...Q, sp: 1.1, at: 0.07, g: 0.7, pan: 0.35 }], [AH, 0, 0.16, { ...Q, sp: 0.9, at: 0.17, g: 0.5 }]]);
write('gasp_1', 0.085, [[AAH, 0, 0.27, { ...Q, pan: -0.25 }], [AH2, 0, 0.18, { ...Q, sp: 0.85, at: 0.10, g: 0.6, pan: 0.4 }], [SHOUT, 0.10, 0.34, { ...Q, sp: 0.9, at: 0.14, g: 0.32, lo: 2600, pan: 0.15 }]]);
write('gasp_2', 0.085, [[OH2, 0.26, 0.36, { ...Q, sp: 1.1, pan: 0.3 }], [AH, 0, 0.16, { ...Q, sp: 0.85, at: 0.04, g: 0.6, pan: -0.4 }], [AAH, 0, 0.25, { ...Q, sp: 1.18, at: 0.16, g: 0.6, pan: -0.1 }]]);
write('gasp_3', 0.085, [[AH2, 0, 0.18, { ...Q, sp: 0.9, pan: 0.35 }], [OH, 0.10, 0.40, { ...Q, sp: 1.02, at: 0.06, pan: -0.2 }]]);
write('gasp_4', 0.085, [[AAH, 0, 0.26, { ...Q, sp: 0.94, pan: 0.3 }], [OH2, 0.26, 0.36, { ...Q, sp: 1.16, at: 0.09, g: 0.75, pan: -0.35 }]]);
write('gasp_5', 0.085, [[AH, 0, 0.16, { ...Q, sp: 0.88, pan: -0.3 }], [AAH, 0, 0.25, { ...Q, sp: 1.14, at: 0.05, pan: 0.2 }], [OH, 0.10, 0.36, { ...Q, sp: 1.16, at: 0.16, g: 0.55, pan: 0.4 }]]);
