// Renders the quiet surroundings of the tracks: wind, sand, rain, insects and animal calls. Everything synthesised, no samples.
// Usage from the project folder: node tools/make_ambience.mjs
import fs from 'node:fs';
const SR = 22050, TAU = Math.PI * 2;
let seed = 3; const rnd = () => (seed = (seed * 48271) % 2147483647) / 2147483647, ns = () => rnd() * 2 - 1;
// State variable filter with a cutoff that may change per sample
const svf = (src, fc, q, type = 'bp') => { let lo = 0, bp = 0; return src.map((x, i) => { const f = 2 * Math.sin(Math.PI * Math.min((typeof fc === 'function' ? fc(i / SR) : fc), SR / 6.5) / SR); lo += f * bp; const hi = x - lo - bp / q; bp += f * hi; return type === 'lp' ? lo : type === 'hp' ? hi : bp; }); };
const noise = n => Float32Array.from({ length: n }, ns);
// Smooth random curve 0..1 that repeats after `len` seconds
const curve = (len, n) => { const p = Array.from({ length: n }, rnd); return t => { const x = (((t / len) % 1) + 1) % 1 * n, i = x | 0, u = (1 - Math.cos(Math.PI * (x - i))) / 2; return p[i % n] * (1 - u) + p[(i + 1) % n] * u; }; };
const mix = (...l) => l[0][0].map((_, i) => l.reduce((v, [b, g]) => v + b[i] * (typeof g === 'function' ? g(i / SR) : g), 0));
// The end is faded over the beginning, so the loop has no seam
function seamless(b, len, tonal) { const n = Math.round(len * SR), x = b.length - n, out = b.slice(0, n); for (let i = 0; i < x; i++) { const u = i / x; out[i] = tonal ? b[i] * u + b[n + i] * (1 - u) : b[i] * Math.sin(u * Math.PI / 2) + b[n + i] * Math.cos(u * Math.PI / 2); } return out; }
const RETIRED = ['jungle', 'jungle_a', 'jungle_b', 'crowd', 'crowd_gasp', 'crowd_sonnenwald', 'crowd_regenwald', 'crowd_wueste', 'crowd_schneenacht']; // no longer in the game, still computed so that the random numbers of the others stay the same
function write(name, chans, rms, loop) {
	if (RETIRED.includes(name)) return;
	const n = chans[0].length, k = chans.length; let sum = 0, peak = 0; for (const c of chans) for (const v of c) { sum += v * v; peak = Math.max(peak, Math.abs(v)); }
	const g = Math.min(rms / Math.sqrt(sum / n / k), 0.89 / peak), smpl = loop ? 68 : 0, w = Buffer.alloc(44 + n * k * 2 + smpl);
	w.write('RIFF', 0); w.writeUInt32LE(w.length - 8, 4); w.write('WAVEfmt ', 8); w.writeUInt32LE(16, 16); w.writeUInt16LE(1, 20); w.writeUInt16LE(k, 22); w.writeUInt32LE(SR, 24); w.writeUInt32LE(SR * k * 2, 28); w.writeUInt16LE(k * 2, 32); w.writeUInt16LE(16, 34); w.write('data', 36); w.writeUInt32LE(n * k * 2, 40);
	for (let i = 0; i < n; i++) for (let c = 0; c < k; c++) w.writeInt16LE(Math.round(chans[c][i] * g * 32767), 44 + (i * k + c) * 2);
	if (loop) { const o = 44 + n * k * 2; w.write('smpl', o); w.writeUInt32LE(60, o + 4); w.writeUInt32LE(1, o + 36); w.writeUInt32LE(0, o + 48); w.writeUInt32LE(n - 1, o + 56); }
	fs.writeFileSync(new URL(`../assets/sfx/amb_${name}.wav`, import.meta.url), w);
	const seam = Math.abs(chans[0][n - 1] - chans[0][0]) * g; console.log(name.padEnd(11), (n / SR).toFixed(1) + 's', 'peak', (peak * g).toFixed(2), 'rms', (Math.sqrt(sum / n / k) * g).toFixed(3), loop ? 'seam ' + seam.toFixed(3) : '');
}
const loop = (name, len, rms, make) => write(name, [seamless(make(Math.round((len + 1.5) * SR), len), len, name === 'crickets' || name === 'jungle')], rms, true);
// ---------- beds ----------
loop('wind', 11, 0.09, (n, L) => { const a = curve(L, 7), b = curve(L, 9), c = curve(L, 5); // air in the trees: dark rush and a soft rustle of leaves
	return mix([svf(noise(n), t => 180 + 260 * a(t), 0.8, 'lp'), t => 0.7 + 0.6 * a(t)], [svf(noise(n), t => 2300 + 900 * b(t), 0.7), t => 0.05 + 0.14 * b(t) * a(t)], [svf(noise(n), t => 420 + 160 * c(t), 3), t => 0.10 * c(t)]); });
loop('howl', 12, 0.09, (n, L) => { const a = curve(L, 6), b = curve(L, 7), c = curve(L, 8); // open heights: whistling that rises and falls
	return mix([svf(noise(n), t => 220 + 240 * a(t), 0.8, 'lp'), t => 0.5 + 0.5 * a(t)], [svf(noise(n), t => 430 + 330 * b(t), 14), t => 0.16 * b(t) ** 1.5], [svf(noise(n), t => 820 + 420 * c(t), 18), t => 0.10 * c(t) ** 2], [svf(noise(n), 3600, 0.8), t => 0.05 * a(t)]); });
loop('sand', 11, 0.09, (n, L) => { const a = curve(L, 8), b = curve(L, 13), grain = Float32Array.from({ length: n }, () => (rnd() < 0.02 ? ns() * 3 : 0)); // grains hissing over the ground
	return mix([svf(noise(n), t => 260 + 200 * a(t), 0.8, 'lp'), t => 0.5 + 0.4 * a(t)], [svf(noise(n), t => 2700 + 500 * b(t), 0.9), t => 0.08 + 0.34 * a(t) * b(t)], [svf(grain, 3000, 1.2), t => 0.25 + 0.7 * a(t)]); });
loop('rain', 9, 0.10, (n, L) => { const a = curve(L, 6), drops = new Float32Array(n); // steady patter with single drops in front
	for (let k = 0; k < n / SR * 95; k++) { const s = rnd() * n | 0, f = 900 + 2100 * rnd(), g = rnd() ** 3, d = 0.006 + 0.012 * rnd(); for (let i = 0; i < 1200 && s + i < n; i++) drops[s + i] += Math.sin(TAU * f * (1 + i / 9000) * i / SR) * Math.exp(-i / SR / d) * g; }
	return mix([svf(noise(n), 2900, 0.6), t => 0.42 + 0.12 * a(t)], [svf(noise(n), 700, 0.6), 0.28], [svf(noise(n), 160, 0.8, 'lp'), 0.3], [drops, 0.55]); });
loop('crickets', 7, 0.06, (n, L) => { const out = new Float32Array(n); // three crickets, each with its own rhythm that fits the loop
	for (const [f, per, pulses, g] of [[4250, L / 13, 4, 1], [4720, L / 9, 5, 0.6], [3880, L / 17, 3, 0.45]]) for (let i = 0; i < n; i++) { const t = i / SR, u = (t % per) * 34, k = u | 0; if (k < pulses) out[i] += Math.sin(TAU * Math.round(f * L) / L * t) * Math.sin(Math.PI * (u - k)) ** 2 * g; } return mix([out, 1], [svf(noise(n), 300, 0.8, 'lp'), 0.25]); });
loop('jungle', 9, 0.07, (n, L) => { const a = curve(L, 7), b = curve(L, 6), c = new Float32Array(n); // cicadas swelling behind each other
	for (let i = 0; i < n; i++) { const t = i / SR; c[i] = Math.sin(TAU * Math.round(4400 * L) / L * t) * (0.55 + 0.45 * Math.sin(TAU * Math.round(62 * L) / L * t)) * a(t) ** 2 + 0.6 * Math.sin(TAU * Math.round(3350 * L) / L * t) * (0.5 + 0.5 * Math.sin(TAU * Math.round(23 * L) / L * t)) ** 3 * b(t) ** 2; }
	return mix([c, 0.55], [svf(noise(n), t => 3900 + 500 * a(t), 2.5), t => 0.25 * a(t)], [svf(noise(n), 260, 0.8, 'lp'), 0.5]); });
// ---------- calls: [start, length, pitch curve u -> Hz, loudness, overtones, roughness] ----------
const calls = []; // remembered for the variants at the end of this file
function call(name, len, rms, notes, { pan = 0, far = 0.5, cut = 7000 } = {}) {
	calls.push([name, len, rms, notes, { pan, far, cut }]);
	const n = Math.round(len * SR); let dry = new Float32Array(n);
	for (const [at, dur, f, g = 1, over = 0.12, rough = 0] of notes) { let ph = 0, r = 0; const s = Math.round(at * SR), m = Math.round(dur * SR);
		for (let i = 0; i < m && s + i < n; i++) { const u = i / m; r += (ns() - r) * 0.12; ph += TAU * f(u) * (1 + rough * r) / SR; const e = Math.sin(Math.PI * Math.min(1, u * 1.02)) ** 0.7; dry[s + i] += (Math.sin(ph) + over * Math.sin(2 * ph) + over * 0.6 * Math.sin(3 * ph) + (rough ? rough * 1.5 * Math.sin(ph * 4) + rough * r * 2 : 0)) * e * g; } }
	dry = svf(dry, cut, 0.7, 'lp');
	// Echo of the woods: dense fading reflections, different left and right
	const side = pan => { const out = dry.map(v => v * (1 - far * 0.45) * pan); for (let k = 0; k < 70; k++) { const d = (0.012 + 0.75 * rnd() ** 1.5), g = Math.exp(-d * 5.5) * far * 0.17 * (rnd() < 0.5 ? -1 : 1), o = Math.round(d * SR); let lp = 0; for (let i = o; i < n; i++) { lp += (dry[i - o] - lp) * 0.45; out[i] += lp * g; } } for (let i = 0; i < 2200; i++) out[n - 1 - i] *= i / 2200; return out; };
	write(name, [side(Math.cos((pan + 1) * Math.PI / 4) * 1.41), side(Math.sin((pan + 1) * Math.PI / 4) * 1.41)], rms, false);
}
const glide = (a, b) => u => a + (b - a) * u, arc = (a, top, b) => u => u < 0.4 ? a + (top - a) * u / 0.4 : top + (b - top) * (u - 0.4) / 0.6;
const warble = (f, d, r) => u => f + d * Math.sin(TAU * r * u);
call('finch', 2.6, 0.05, [...Array.from({ length: 7 }, (_, i) => [i * 0.115, 0.075, glide(5600 - i * 110, 4300 - i * 90), 0.5 + i * 0.06]), ...Array.from({ length: 6 }, (_, i) => [0.83 + i * 0.085, 0.06, glide(4300 - i * 60, 3100), 0.9]), [1.36, 0.16, arc(2900, 5200, 3600), 1], [1.54, 0.12, glide(3900, 2700), 0.8]], { pan: -0.6, far: 0.55 });
call('tit', 2.4, 0.045, Array.from({ length: 5 }, (_, i) => [[i * 0.33, 0.11, glide(5150, 5050), 0.8], [i * 0.33 + 0.145, 0.13, glide(3950, 3880), 1]]).flat(), { pan: 0.65, far: 0.5 });
call('blackbird', 3.2, 0.05, [[0, 0.24, arc(1900, 2350, 2100), 1], [0.27, 0.16, glide(2600, 2250), 0.9], [0.46, 0.32, warble(2050, 130, 3), 1], [0.84, 0.2, arc(2450, 2900, 1950), 0.9], [1.09, 0.28, glide(1750, 1900), 1], [1.42, 0.07, glide(4200, 5600), 0.35], [1.51, 0.07, glide(5600, 4600), 0.3], [1.6, 0.09, glide(4900, 6100), 0.25]], { pan: 0.35, far: 0.65 });
call('cuckoo', 3.4, 0.045, [0, 1.25].flatMap(t => [[t, 0.2, glide(690, 680), 1, 0.05], [t + 0.36, 0.3, glide(560, 545), 0.9, 0.05]]), { pan: -0.3, far: 0.95, cut: 1800 });
call('woodpecker', 2.0, 0.04, Array.from({ length: 17 }, (_, i) => [i * 0.048 * (1 - i * 0.008), 0.022, glide(1150, 620), Math.sin(Math.PI * (i + 3) / 21), 0.4, 0.3]), { pan: 0.55, far: 0.9, cut: 2600 });
call('owl', 4.0, 0.045, [[0, 0.5, arc(350, 385, 360), 1, 0.06], [1.25, 0.14, glide(360, 365), 0.5, 0.06], [1.5, 1.0, u => 372 + 9 * Math.sin(TAU * 7 * u) - 22 * u, 0.9, 0.06]], { pan: -0.55, far: 0.95, cut: 1400 });
call('raven', 2.6, 0.045, [[0, 0.34, arc(520, 640, 470), 1, 0.7, 0.55], [0.55, 0.36, arc(510, 620, 450), 0.9, 0.7, 0.55], [1.12, 0.3, arc(490, 590, 440), 0.7, 0.7, 0.55]], { pan: 0.5, far: 0.95, cut: 2400 });
call('hawk', 3.4, 0.04, [[0, 1.3, u => 3250 + 500 * Math.sin(Math.PI * Math.min(1, u * 2.2)) - 1250 * u, 1, 0.3, 0.07]], { pan: -0.5, far: 1, cut: 4200 });
call('jungle_a', 2.8, 0.045, [0, 0.42, 0.84, 1.2].map((t, i) => [t, 0.3, arc(900 + i * 60, 1950 + i * 90, 1250), 0.6 + i * 0.13, 0.25, 0.05]), { pan: -0.65, far: 0.75, cut: 4200 });
call('jungle_b', 2.6, 0.045, Array.from({ length: 9 }, (_, i) => [i * 0.15, 0.1, glide(1500 - i * 45, 1100 - i * 35), 1 - i * 0.07, 0.3]), { pan: 0.6, far: 0.8, cut: 3600 });
call('frog', 2.4, 0.045, [0, 0.5, 1.0].flatMap(t => Array.from({ length: 7 }, (_, i) => [t + i * 0.034, 0.026, glide(640, 560), Math.sin(Math.PI * (i + 1) / 8), 0.5])), { pan: 0.25, far: 0.6, cut: 2400 });
// two sheep answering each other, the second further away
const baa = (at, dur, f, g) => [at, dur, u => f * (1 + 0.05 * Math.sin(TAU * 7.5 * dur * u) - 0.10 * u), g, 0.75, 0.22];
call('sheep', 3.4, 0.04, [baa(0, 0.75, 430, 1), baa(1.45, 0.6, 520, 0.45), baa(2.15, 0.45, 505, 0.35)], { pan: -0.45, far: 0.85, cut: 2200 });
// ---------- typical for the country ----------
call('crane', 3.2, 0.04, [0, 0.62, 1.2, 1.62].map((t, i) => [t, i < 2 ? 0.42 : 0.3, warble(i % 2 ? 980 : 860, 38, 9), 1 - i * 0.16, 0.6, 0.12]), { pan: 0.4, far: 0.95, cut: 2600 });
call('elk', 3.6, 0.045, [[0, 1.3, arc(150, 235, 120), 1, 0.9, 0.16], [1.9, 0.75, arc(160, 210, 125), 0.6, 0.9, 0.16]], { pan: -0.5, far: 1, cut: 1100 });
call('curlew', 3.6, 0.04, [[0, 0.42, glide(1500, 2350), 0.8, 0.08], [0.5, 0.42, glide(1520, 2450), 0.9, 0.08], ...Array.from({ length: 12 }, (_, i) => [1.02 + i * 0.105, 0.09, arc(1950 + 260 * Math.sin(i / 3.5), 2500 + 200 * Math.sin(i / 3.5), 2050), 1 - i * 0.05, 0.08])], { pan: 0.55, far: 0.95, cut: 3800 });
const meh = (at, dur, f, g) => [at, dur, u => f * (1 + 0.07 * Math.sin(TAU * 11 * dur * u) - 0.14 * u), g, 0.9, 0.2];
call('goat', 2.8, 0.04, [meh(0, 0.55, 640, 1), meh(0.95, 0.4, 720, 0.5), meh(1.6, 0.6, 590, 0.6)], { pan: -0.55, far: 0.7, cut: 2900 });
call('camel', 3.4, 0.045, [[0, 1.5, u => 118 + 24 * Math.sin(TAU * 2.2 * u) - 20 * u, 1, 1, 0.5], [1.8, 0.8, arc(125, 150, 92), 0.6, 1, 0.5]], { pan: 0.5, far: 0.85, cut: 1300 });
call('reindeer', 2.2, 0.04, [0, 0.42, 0.8].map((t, i) => [t, 0.26, arc(165, 190, 130), 1 - i * 0.2, 1, 0.55]), { pan: 0.45, far: 0.9, cut: 1200 });
call('husky', 4.2, 0.04, [[0, 1.5, arc(430, 690, 560), 1, 0.35, 0.03], [0.7, 1.7, arc(380, 590, 440), 0.7, 0.35, 0.03], [2.6, 0.13, glide(620, 420), 0.8, 0.7, 0.4], [2.86, 0.13, glide(640, 430), 0.7, 0.7, 0.4]], { pan: -0.5, far: 1, cut: 2100 });
// Instruments as calls: bell = inharmonic partials, pluck = string with a noisy start, drum = falling tone with a slap
function play(name, len, rms, far, pan, hits) { const n = Math.round(len * SR), dry = new Float32Array(n);
	for (const [kind, at, f, g] of hits) { const s = Math.round(at * SR);
		if (kind === 'pluck') { const p = Math.round(SR / f), d = Float32Array.from({ length: p }, ns); for (let i = 0; i < SR * 1.3 && s + i < n; i++) { const v = d[i % p]; dry[s + i] += v * g; d[i % p] = 0.4965 * (v + d[(i + 1) % p]); } }
		else for (let i = 0; i < SR * 1.2 && s + i < n; i++) { const t = i / SR; dry[s + i] += g * (kind === 'bell' ? [[1, 1, 7], [2.01, 0.6, 9], [2.83, 0.5, 11], [4.1, 0.35, 15], [5.4, 0.25, 22]].reduce((v, [r, a, d]) => v + a * Math.sin(TAU * f * r * t) * Math.exp(-t * d), 0) * 0.5 : kind === 'dum' ? Math.sin(TAU * (f * t + 1.6 * (1 - Math.exp(-t * 30)))) * Math.exp(-t * 9) * 1.4 : (Math.sin(TAU * f * t) * 0.6 + ns() * 0.8) * Math.exp(-t * 42)); } }
	const side = p => { const out = dry.map(v => v * (1 - far * 0.45) * p); for (let k = 0; k < 60; k++) { const d = 0.012 + 0.6 * rnd() ** 1.5, g = Math.exp(-d * 5.5) * far * 0.17 * (rnd() < 0.5 ? -1 : 1), o = Math.round(d * SR); let lp = 0; for (let i = o; i < n; i++) { lp += (dry[i - o] - lp) * 0.45; out[i] += lp * g; } } for (let i = 0; i < 2200; i++) out[n - 1 - i] *= i / 2200; return out; };
	if (rms) write(name, [side(Math.cos((pan + 1) * Math.PI / 4) * 1.41), side(Math.sin((pan + 1) * Math.PI / 4) * 1.41)], rms, false); return dry; }
const hijaz = [146.8, 155.6, 185, 196, 220, 233.1, 261.6, 293.7];
play('oud', 5.2, 0.04, 0.8, -0.45, [[0, 0], [0.34, 4], [0.68, 5], [0.85, 4], [1.02, 3], [1.36, 2], [1.7, 1], [1.87, 2], [2.04, 1], [2.38, 0], [3.06, 4], [3.23, 3], [3.4, 2], [3.74, 1], [4.08, 0]].map(([t, k]) => ['pluck', t, hijaz[k], k === 0 ? 1 : 0.8]));
const darbuka = (t0, bars, g = 1) => Array.from({ length: bars }, (_, b) => [['dum', 0], ['tek', 0.17], ['tek', 0.51], ['dum', 0.68], ['tek', 1.02], ['tek', 1.19]].map(([k, t]) => [k, t0 + b * 1.36 + t, k === 'dum' ? 92 : 410, g * (k === 'dum' ? 1 : 0.6)])).flat();
play('drums', 5.6, 0.035, 0.95, 0.5, darbuka(0, 3));
play('bells', 3.6, 0.03, 0.7, -0.4, Array.from({ length: 22 }, (_, i) => ['bell', i * 0.125 + 0.02 * rnd(), [1850, 2110, 2390][i % 3], 0.5 + 0.5 * (i % 2)]));
// ---------- spectators (retired, see make_crowd.mjs): many voices with the vowels ah, eh, oh; each its own pitch, length and place ----------
const VOWELS = [[750, 1180, 2600], [560, 1750, 2500], [480, 860, 2500]];
function voice(out, at, dur, f0, f1, vowel, g, wrap) { const h = 14, a = Math.round(at * SR), m = Math.round(dur * SR), fm = VOWELS[vowel], w = Array.from({ length: h }, (_, k) => { const f = (k + 1) * (f0 + f1) / 2; return f > SR / 2.4 ? 0 : fm.reduce((v, c, j) => v + Math.exp(-(((f - c) / (110 + 60 * j)) ** 2)) * [1, 0.7, 0.3][j], 0.03) / (1 + k * 0.1); }), vib = 4.5 + 2 * rnd(), ph0 = rnd(); let ph = ph0;
	for (let i = 0; i < m; i++) { const u = i / m, j = a + i; if (!wrap && j >= out.length) break; ph += (f0 + (f1 - f0) * u) * (1 + 0.012 * Math.sin(TAU * vib * i / SR)) / SR; let v = 0; for (let k = 0; k < h; k++) if (w[k]) v += Math.sin(TAU * ph * (k + 1)) * w[k]; out[j % out.length] += (v + ns() * 0.10) * Math.min(1, u * 9, (1 - u) * 3.5) * g; } }
const people = (len, count, when, dur, pitch, bend, g = 1) => { const out = new Float32Array(Math.round(len * SR)); for (let i = 0; i < count; i++) { const f = pitch(rnd()); voice(out, when(rnd()), dur(rnd()), f, f * bend(rnd()), rnd() * 3 | 0, g * (0.3 + 0.7 * rnd()), false); } return out; };
loop('crowd', 7, 0.08, (n, L) => { const a = curve(L, 6), v = new Float32Array(n); for (let i = 0; i < 150; i++) { const f = rnd() < 0.5 ? 130 + 110 * rnd() : 240 + 190 * rnd(); voice(v, rnd() * n / SR, 0.35 + 0.9 * rnd(), f, f * (0.85 + 0.35 * rnd()), rnd() * 3 | 0, 0.3 + 0.7 * rnd(), true); } return mix([v, t => 0.7 + 0.4 * a(t)], [svf(noise(n), 1100, 0.7), t => 0.5 + 0.35 * a(t)]); });
const stereo = (name, rms, dry) => { const late = (ms, p) => dry.map((v, i) => v * p + (dry[i - Math.round(ms * SR / 1000)] || 0) * 0.35); const l = late(17, 1), r = late(29, 0.92); for (let i = 0; i < 2600; i++) { l[l.length - 1 - i] *= i / 2600; r[r.length - 1 - i] *= i / 2600; } write(name, [l, r], rms, false); };
const clap = (out, at, g) => { for (let k = 0; k < 9; k++) { const s = Math.round((at + 0.035 * rnd()) * SR), c = 900 + 900 * rnd(); let lo = 0, bp = 0; for (let i = 0; i < 900 && s + i < out.length; i++) { const f = 2 * Math.sin(Math.PI * c / SR); lo += f * bp; bp += f * (ns() * Math.exp(-i / 130) - lo - bp / 1.6); out[s + i] += bp * g; } } return out; };
const whistle = (out, at, dur, f, g) => { let ph = 0; const s = Math.round(at * SR), m = Math.round(dur * SR); for (let i = 0; i < m && s + i < out.length; i++) { const u = i / m; ph += f(u) / SR; out[s + i] += (Math.sin(TAU * ph) + ns() * 0.12) * Math.min(1, u * 12, (1 - u) * 8) * g; } return out; };
const cheer = (len, count) => people(len, count, u => u * len * 0.45, u => 0.5 + 0.9 * u, u => (u < 0.5 ? 170 + 180 * u : 280 + 260 * (u - 0.5)), u => 0.95 + 0.3 * u);
stereo('crowd_gasp', 0.12, people(1.6, 34, u => 0.02 + 0.16 * u, u => 0.55 + 0.5 * u, u => 190 + 330 * u, u => 1.35 - 0.1 * u));
{ const o = cheer(3.2, 34); for (const t of [0.1, 0.42, 0.74, 0.90, 1.06, 1.38, 1.70, 2.02, 2.18, 2.34]) clap(o, t, 5); let ph = 0; for (let i = 0; i < SR * 0.9; i++) { ph += 415 / SR; const u = i / SR / 0.9; o[Math.round(0.35 * SR) + i] += Math.tanh(6 * Math.sin(TAU * ph) + 3 * Math.sin(TAU * ph * 1.26)) * 0.55 * Math.min(1, u * 20, (1 - u) * 12); } stereo('crowd_sonnenwald', 0.10, o); } // clapping and an air horn
{ const o = cheer(3.0, 38); for (let t = 0.05; t < 2.6; t += 0.14) clap(o, t + 0.05 * rnd(), 3.2); whistle(o, 0.25, 0.7, u => u < 0.55 ? 1900 + 1500 * u : 2725 - 1700 * (u - 0.55), 1.3); whistle(o, 1.35, 0.55, u => 2100 + 900 * Math.sin(Math.PI * u), 0.9); stereo('crowd_regenwald', 0.10, o); } // applause and whistles
{ const o = cheer(3.6, 22), d = play('', 3.6, 0, 0, 0, darbuka(0.05, 2, 3.4)); for (let i = 0; i < o.length; i++) o[i] += d[i]; for (const [at, dur, f, g] of [[0.3, 1.5, 980, 1.1], [0.55, 1.7, 1120, 0.8], [1.9, 1.3, 1040, 0.9]]) { let ph = 0; const s = Math.round(at * SR), m = Math.round(dur * SR); for (let i = 0; i < m && s + i < o.length; i++) { const u = i / m, trill = Math.sin(TAU * 11.5 * i / SR); ph += f * (1 + 0.09 * trill) / SR; o[s + i] += (Math.sin(TAU * ph) + 0.35 * Math.sin(2 * TAU * ph)) * (0.55 + 0.45 * trill) * Math.min(1, u * 10, (1 - u) * 5) * g; } } stereo('crowd_wueste', 0.10, o); } // drum and trilling voices
{ const o = cheer(3.4, 30), hits = []; for (const f of [610, 745, 890, 1010]) for (let t = 0.05 + 0.2 * rnd(); t < 2.7; t += 0.19 + 0.06 * rnd()) hits.push(['bell', t, f, 1.3]); const b = play('', 3.4, 0, 0, 0, hits); for (let i = 0; i < o.length; i++) o[i] += b[i]; stereo('crowd_schneenacht', 0.10, o); } // cowbells like at a ski race
// ---------- two more versions of every animal: other pitch, pace and distance, sometimes the last notes are missing ----------
for (const [name, len, rms, notes, o] of calls.filter(c => !RETIRED.includes(c[0]))) for (const v of [2, 3]) {
	const pitch = (v === 2 ? 0.93 : 1.07) * (0.98 + 0.04 * rnd()), pace = (v === 2 ? 1.1 : 0.92) * (0.97 + 0.06 * rnd()), last = Math.max(...notes.map(n => n[0]));
	const some = notes.filter(n => v === 2 || n[0] === 0 || n[0] < last * 0.7).map(([at, dur, f, g = 1, ...more]) => { const p = pitch * (0.985 + 0.03 * rnd()); return [at * pace, dur * (0.92 + 0.16 * rnd()), u => f(u) * p, g * (0.75 + 0.35 * rnd()), ...more]; });
	call(`${name}_${v}`, len * Math.max(1, pace), rms, some, { ...o, pan: -o.pan * (0.6 + 0.5 * rnd()), far: Math.min(1, o.far * (0.85 + 0.3 * rnd())) });
}
// ---------- Lisbon; at the end, so that the random numbers of everything above stay the same ----------
const glideTo = (a, b, c) => u => u < 0.35 ? a + (b - a) * u / 0.35 : b + (c - b) * (u - 0.35) / 0.65;
for (const [v, p, n] of [['', 1, 4], ['_2', 0.92, 2], ['_3', 1.07, 5]])
	call('gull' + v, 1.0 + n * 0.42, 0.040, Array.from({ length: n }, (_, k) => [0.1 + k * (0.36 + 0.04 * rnd()), 0.30, glideTo(820 * p, 1420 * p, 980 * p), 1 - 0.13 * k, 0.45, 0.05]), { pan: p > 1 ? -0.5 : 0.5, far: 0.8, cut: 4200 });
for (const [v, hits, f] of [['', [0, 0.28], 1120], ['_2', [0, 0.24, 0.48], 1120], ['_3', [0, 0.30, 1.0, 1.3], 1085]])
	play('tram' + v, 2.9, 0.035, 0.75, v ? -0.4 : 0.35, hits.map(t => ['bell', t, f, 1]));
for (const [v, notes] of [['', [330, 262, 294, 330]], ['_2', [294, 330, 262]], ['_3', [330, 294, 330, 262, 294]]])
	play('church' + v, 5.4, 0.035, 1, 0.2, notes.flatMap((f, i) => [['bell', i * 0.85, f, 1], ['bell', i * 0.85 + 0.012, f * 2.4, 0.3]]));
const am = [220, 261.6, 329.6, 440, 523.3, 659.3], e7 = [207.7, 246.9, 329.6, 415.3, 493.9, 587.3], dm = [220, 293.7, 349.2, 440, 587.3, 698.5];
for (const [v, chords, step] of [['', [am, e7, am], 0.17], ['_2', [dm, am, e7], 0.19], ['_3', [am, dm, e7, am], 0.155]])
	play('guitarra' + v, chords.length * step * 8 + 1.6, 0.04, 0.8, v ? 0.45 : -0.35, [...chords.flatMap((c, b) => [0, 2, 4, 3, 5, 3, 4, 2].map((k, i) => ['pluck', (b * 8 + i) * step, c[k], i === 0 ? 1 : 0.75])), ['pluck', chords.length * 8 * step, 880, 0.9]]);
