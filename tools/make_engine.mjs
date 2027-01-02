// Cuts seamless engine loops, backfires and a gravel loop out of real recordings (all CC0, see assets/sfx/QUELLEN.md).
// Usage: node tools/make_engine.mjs <folder with decoded recordings>
// The folder holds <freesound id>_<channel>.f32 (raw 32 bit float, 44100 Hz).
// A rev-up is tracked and resampled to constant engine speed, so every loop keeps the tone of its rev range.
import fs from 'node:fs';
const SRC = process.argv[2], R = 44100, OUT = new URL('../assets/sfx/', import.meta.url);
const rd = f => { const b = fs.readFileSync(`${SRC}/${f}.f32`); return new Float32Array(b.buffer.slice(b.byteOffset, b.byteOffset + b.length)); };
const MINI = rd('669622_1'), WRX = rd('273334_0'), R19 = rd('141240_0'), LAG = rd('797835_0'), GRAVEL = rd('577504_0');
const rms = d => Math.sqrt(d.reduce((s, v) => s + v * v, 0) / d.length);
const TWO = 2 * Math.PI;

// rough firing frequency over time (read from the spectrogram), refined below; orders: lines per engine cycle that carry the tone
const TAKES = {
	mini_load_lo: [MINI, [[5.9, 136], [6.6, 165]], [2, 4, 6, 8]],
	mini_load_hi: [MINI, [[6.7, 169], [7.65, 203]], [2, 4, 6, 8, 12]],
	mini_coast_lo: [MINI, [[8.4, 130], [9, 128], [10, 120], [11.3, 108]], [4, 8]],
	mini_coast_hi: [MINI, [[12.2, 168], [13.3, 167], [14.5, 182]], [4, 8]],
	r19_idle: [R19, [[0.1, 20.5], [2.8, 20.5]], [4, 8, 12, 16]],
	r19_load_lo: [R19, [[44.5, 118], [46.3, 145]], [4, 8]],
	r19_load_hi: [R19, [[46.9, 153], [49, 188]], [4, 8]],
	r19_coast_lo: [R19, [[16.2, 168], [16.7, 125], [17.3, 78]], [4, 8]],
	r19_coast_hi: [R19, [[15.6, 215], [16.0, 185], [16.6, 132]], [4, 8]],
	wrx_idle: [WRX, [[0.2, 24.7], [6.2, 24.7]], [4, 8, 12, 16]],
	wrx_load_lo: [WRX, [[14.95, 64], [15.6, 84]], [3, 4, 5, 6, 7]],
	wrx_load_hi: [WRX, [[22.7, 138], [23, 130], [23.6, 130], [24.6, 140]], [2, 3, 4, 5, 6]],
	wrx_coast_hi: [WRX, [[25.05, 150], [25.5, 133], [26.1, 101]], [2, 3, 4, 5, 6]],
	wrx_coast_lo: [WRX, [[26.1, 101], [26.5, 84], [27, 65]], [3, 4, 5, 6]],
};
const lerpPts = (p, t) => { for (let i = 1; i < p.length; i++) if (t <= p[i][0]) { const u = (t - p[i - 1][0]) / (p[i][0] - p[i - 1][0]); return p[i - 1][1] + (p[i][1] - p[i - 1][1]) * Math.max(u, 0); } return p.at(-1)[1]; };

// Follows the firing frequency, then returns the sound resampled over firing phase: [samples, n per firing, mean Hz, tonality]
function constantRevs(name) {
	const [d, pts, orders] = TAKES[name], t0 = pts[0][0], t1 = pts.at(-1)[0], hop = 0.03;
	const mid = lerpPts(pts, (t0 + t1) / 2), win = Math.round(R * Math.min(0.30, 14 / mid)), steps = Math.floor((t1 - t0) / hop) + 1;
	const ratios = []; for (let r = 0.86; r <= 1.1401; r += 0.01) ratios.push(r);
	const score = [];
	for (let k = 0; k < steps; k++) {
		const t = t0 + k * hop, g = lerpPts(pts, t), slope = (lerpPts(pts, t + 0.02) - lerpPts(pts, t - 0.02)) / 0.04 / g, c = Math.round(t * R);
		score.push(ratios.map(r => { let s = 0; for (const o of orders) { const w = TWO * g * r * o / 4 / R; let a = 0, b = 0;
			for (let i = -win; i < win; i += 4) { const v = ((d[c + i] || 0) + (d[c + i + 1] || 0) + (d[c + i + 2] || 0) + (d[c + i + 3] || 0)) * (0.5 + 0.5 * Math.cos(Math.PI * i / win)), p = w * (i + slope * i * i / 2 / R); a += v * Math.cos(p); b += v * Math.sin(p); }
			s += Math.sqrt(Math.hypot(a, b)); } return s; }));
	}
	// smoothest good path through the scores
	const avg = score.flat().reduce((a, b) => a + b) / score.flat().length; let best = score[0].slice(); const back = [];
	for (let k = 1; k < steps; k++) { const nb = [], bk = []; for (let j = 0; j < ratios.length; j++) { let m = -1e9, a = 0; for (let q = Math.max(0, j - 3); q <= Math.min(ratios.length - 1, j + 3); q++) { const v = best[q] - Math.abs(q - j) * avg * 0.12; if (v > m) { m = v; a = q; } } nb.push(m + score[k][j]); bk.push(a); } best = nb; back.push(bk); }
	let j = best.indexOf(Math.max(...best)); const path = [j]; for (let k = steps - 2; k >= 0; k--) path.unshift(j = back[k][j]);
	const sm = path.map((_, k) => { let s = 0, c = 0; for (let q = -2; q <= 2; q++) if (path[k + q] !== undefined) { s += ratios[path[k + q]]; c++; } return s / c; });
	const freq = t => { const x = (t - t0) / hop, i = Math.min(Math.floor(x), steps - 1), a = sm[i], b = sm[Math.min(i + 1, steps - 1)]; return lerpPts(pts, t) * (a + (b - a) * Math.min(x - i, 1)); };
	const N0 = Math.floor((t1 - t0) * R), phase = new Float64Array(N0); let sum = 0;
	for (let i = 1; i < N0; i++) { const f = freq(t0 + i / R); phase[i] = phase[i - 1] + f / R; sum += f; }
	const hz = sum / N0, n = Math.min(Math.round(22050 / hz), 360), len = Math.floor(phase[N0 - 1] * n), out = new Float32Array(len), width = Math.max(1, Math.round(R / (hz * n))); let i = 0;
	for (let k = 0; k < len; k++) { const p = k / n; while (i < N0 - 2 && phase[i + 1] < p) i++; const u = (p - phase[i]) / (phase[i + 1] - phase[i]), c = Math.round(t0 * R) + i; let s = 0; for (let q = 0; q < width; q++) s += (d[c + q] || 0) * (1 - u) + (d[c + q + 1] || 0) * u; out[k] = s / width; }
	return { s: out, n, hz };
}
// How well one engine cycle repeats in the next: 1 = pure engine tone, 0 = noise
function repeats(s, n) { const c = 4 * n; let a = 0, b = 0, d = 0; for (let i = 0; i + 2 * c < s.length; i++) { a += s[i] * s[i + 2 * c]; b += s[i] ** 2; d += s[i + 2 * c] ** 2; } return a / Math.sqrt(b * d); }
// Second pass: removes the last speed error by watching the phase of the strongest engine orders
function steady(s, n) {
	for (const win of [10, 6, 4]) {
		const orders = [2, 3, 4, 5, 6, 8, 12], hop = n, F = Math.floor(s.length / hop), W = win * n;
		const spec = orders.map(o => Array.from({ length: F }, (_, k) => { let a = 0, b = 0; for (let i = -W; i < W; i++) { const q = k * hop + i; if (q < 0 || q >= s.length) continue; const w = 0.5 + 0.5 * Math.cos(Math.PI * i / W), p = TWO * o / 4 * q / n; a += s[q] * w * Math.cos(p); b -= s[q] * w * Math.sin(p); } return [a, b]; }));
		// speed error per firing, averaged over the orders by their strength
		const err = new Float64Array(F); for (let k = 1; k < F; k++) { let u = 0, v = 0; orders.forEach((o, j) => { const [a, b] = spec[j][k - 1], [c, d] = spec[j][k], m = Math.hypot(a, b) * Math.hypot(c, d) + 1e-12, re = (a * c + b * d), im = (a * d - b * c); u += Math.atan2(im, re) / TWO / (o / 4) * m; v += m; }); err[k] = Math.max(-0.08, Math.min(0.08, u / v)); }
		const pos = new Float64Array(F); for (let k = 1; k < F; k++) { const e = (err[k - 1] + 2 * err[k] + (err[k + 1] ?? err[k])) / 4; pos[k] = pos[k - 1] + 1 + e; } // true firing count at frame k
		const len = Math.floor(pos[F - 1] * n), o = new Float32Array(len); let k = 0;
		for (let i = 0; i < len; i++) { const p = i / n; while (k < F - 2 && pos[k + 1] <= p) k++; const x = (k + (p - pos[k]) / (pos[k + 1] - pos[k])) * hop, q = Math.floor(x), u = x - q; o[i] = (s[q] || 0) * (1 - u) + (s[q + 1] || 0) * u; }
		if (repeats(o, n) > repeats(s, n)) s = o;
	}
	return s;
}
// What repeats every engine cycle is engine; the rest (wind, cabin, microphone) is turned down
function clean(s, n, rest) { const c = 4 * n; return s.map((v, i) => { let a = 0, w = 0; for (let k = -3; k <= 3; k++) { const q = i + k * c; if (q >= 0 && q < s.length) { const g = 4 - Math.abs(k); a += s[q] * g; w += g; } } a /= w; return a + (v - a) * rest; }); }
// even loudness over the take
function flatten(s, n) { const w = n * 8, acc = new Float64Array(s.length + 1); for (let i = 0; i < s.length; i++) acc[i + 1] = acc[i] + s[i] * s[i]; return s.map((v, i) => { const a = Math.max(0, i - w), b = Math.min(s.length, i + w); return v / Math.sqrt((acc[b] - acc[a]) / (b - a) + 1e-9); }); }
// other cylinder counts: even out the four cylinders, then give every pulse of the new engine its own strength
function recylinder(s, n, amp) {
	const e = new Float32Array(s.length - 3 * n); for (let i = 0; i < e.length; i++) e[i] = (s[i] + s[i + n] + s[i + 2 * n] + s[i + 3 * n]) / 4 + 0.35 * (s[i] - s[i + 2 * n]) * 0.5;
	return e.map((v, i) => { const x = i / n, a = Math.floor(x), u = 0.5 - 0.5 * Math.cos(Math.PI * (x - a)); return v * (amp[a % amp.length] * (1 - u) + amp[(a + 1) % amp.length] * u); });
}
function loop(s, n, cyl) {
	const fire = Math.floor(s.length / n), maxFade = Math.max(4, Math.round(fire * 0.18)), K = Math.floor((fire - maxFade - 1) / cyl) * cyl, len = K * n, fade = (fire - K - 1) * n;
	// start on the same point of the firing stroke in every loop, so neighbouring loops blend without cancelling
	let a = 0, b = 0; for (let i = 0; i < len; i++) { a += s[i] * Math.cos(TWO * i / n); b += s[i] * Math.sin(TWO * i / n); } const shift = Math.round(((Math.atan2(b, a) / TWO + 1) % 1) * n) % n;
	const o = new Float32Array(len); for (let i = 0; i < len; i++) { const u = i / fade; o[i] = u < 1 ? s[shift + i] * Math.sin(u * Math.PI / 2) + (s[shift + len + i] || 0) * Math.cos(u * Math.PI / 2) : s[shift + i]; }
	return o;
}
// more presence for small speakers: lift above ~500 Hz and a little saturation (rate = real sample rate at the recorded revs)
function voice(s, rate, lift, drive) {
	const k = 1 - Math.exp(-TWO * 450 / rate), h = 1 - Math.exp(-TWO * 35 / rate); let lp = 0, dc = 0; const o = new Float32Array(s.length);
	for (let pass = 0; pass < 2; pass++) for (let i = 0; i < s.length; i++) { dc += (s[i] - dc) * h; const x = s[i] - dc; lp += (x - lp) * k; o[i] = x + (x - lp) * lift; }
	const g = drive / rms(o); for (let i = 0; i < o.length; i++) o[i] = Math.tanh(o[i] * g); const q = 0.19 / rms(o); return o.map(v => Math.max(-0.98, Math.min(0.98, v * q)));
}
function wav(name, s, rate, looped) {
	const b = Buffer.alloc(44 + s.length * 2 + (looped ? 68 : 0)); b.write('RIFF', 0); b.writeUInt32LE(b.length - 8, 4); b.write('WAVEfmt ', 8); b.writeUInt32LE(16, 16); b.writeUInt16LE(1, 20); b.writeUInt16LE(1, 22); b.writeUInt32LE(rate, 24); b.writeUInt32LE(rate * 2, 28); b.writeUInt16LE(2, 32); b.writeUInt16LE(16, 34); b.write('data', 36); b.writeUInt32LE(s.length * 2, 40);
	s.forEach((v, i) => b.writeInt16LE(Math.round(Math.max(-1, Math.min(1, v)) * 32767), 44 + i * 2));
	if (looped) { const o = 44 + s.length * 2; b.write('smpl', o); b.writeUInt32LE(60, o + 4); b.writeUInt32LE(1, o + 36); b.writeUInt32LE(s.length - 1, o + 56); }
	fs.writeFileSync(new URL(name + '.wav', OUT), b);
}
// Blends several takes stroke by stroke: [[take, share, strength of the four cylinders or null], ...]
function blend(parts) {
	const n = Math.max(...parts.map(p => takes[p[0]].n));
	const all = parts.map(([k, g, amp]) => { const t = takes[k]; let s = flatten(clean(flatten(t.s, t.n), t.n, 0.3), t.n); if (amp) s = flatten(recylinder(s, t.n, amp), t.n);
		let a = 0, b = 0; const m = Math.floor(s.length / t.n) * t.n; for (let i = 0; i < m; i++) { a += s[i] * Math.cos(TWO * i / t.n); b += s[i] * Math.sin(TWO * i / t.n); }
		const off = ((Math.atan2(b, a) / TWO + 1) % 1) * t.n, len = Math.floor((s.length - off - 2) / t.n * n), o = new Float32Array(len);
		for (let i = 0; i < len; i++) { const x = off + i * t.n / n, q = Math.floor(x); o[i] = g * (s[q] * (1 - x + q) + s[q + 1] * (x - q)); } return o; });
	const len = Math.min(...all.map(o => o.length)), s = new Float32Array(len); for (const o of all) for (let i = 0; i < len; i++) s[i] += o[i];
	return { s, n, hz: takes[parts[0][0]].hz };
}
const LAYERS = ['idle', 'load_lo', 'load_hi', 'coast_lo', 'coast_hi'];
const CARS = {
	valenza_hf: { idle: 'wrx', cyl: 4, lift: 1.7, drive: 0.9, mix: { // hard turbo four: even firing, some boxer growl, a little mechanical noise
		load_lo: [['r19_load_lo', 0.75, [1, 0.8, 0.95, 0.75]], ['wrx_load_hi', 0.55], ['mini_load_lo', 0.25]],
		load_hi: [['r19_load_hi', 0.75, [1, 0.8, 0.95, 0.75]], ['wrx_load_hi', 0.6], ['mini_load_hi', 0.25]],
		coast_lo: [['wrx_coast_lo', 0.6], ['r19_coast_lo', 0.5, [1, 0.8, 0.95, 0.75]], ['mini_coast_lo', 0.3]],
		coast_hi: [['wrx_coast_hi', 0.65], ['r19_coast_hi', 0.5, [1, 0.8, 0.95, 0.75]], ['mini_coast_hi', 0.3]] } },
	firth_mk2: { src: 'r19', cyl: 4, lift: 1.6, drive: 0.7 },
	sapporo_b22: { src: 'wrx', cyl: 4, lift: 1.8, drive: 0.7 },
	monza_b4: { src: 'mini', idle: 'wrx', load_lo: 'r19', load_hi: 'r19', cyl: 5, amp: [1, 0.5, 0.95, 0.42, 0.75], lift: 2.6, drive: 0.95 },
	meteora_hf: { src: 'r19', cyl: 6, amp: [1, 0.62, 0.92, 0.7, 1, 0.58], lift: 2.0, drive: 0.95 }, // V6 with open carburettors
	bavaro_m: { src: 'mini', idle: 'r19', load_lo: 'r19', cyl: 4, lift: 1.9, drive: 0.7 }, // four cylinders that love revs
	hayate_evo: { idle: 'wrx', cyl: 4, lift: 2.1, drive: 1.0, mix: { // hard turbo four, more metal than the Valenza
		load_lo: [['mini_load_lo', 0.7], ['wrx_load_hi', 0.5], ['r19_load_lo', 0.35]],
		load_hi: [['mini_load_hi', 0.7], ['wrx_load_hi', 0.45], ['r19_load_hi', 0.35]],
		coast_lo: [['mini_coast_lo', 0.7], ['wrx_coast_lo', 0.5]],
		coast_hi: [['mini_coast_hi', 0.7], ['wrx_coast_hi', 0.5]] } },
	zuffen_rs: { src: 'wrx', load_hi: 'r19', coast_hi: 'r19', cyl: 6, amp: [1, 0.74, 0.96, 0.8, 1, 0.7], lift: 1.9, drive: 0.85 }, // flat six, rasping
	firth_rs2: { src: 'mini', idle: 'wrx', cyl: 4, amp: [1, 0.72, 0.94, 0.66], lift: 2.4, drive: 1.0 }, // rough turbo four
	alpen_4s: { src: 'r19', idle: 'wrx', cyl: 6, amp: [1, 0.9, 0.96, 0.88, 1, 0.9], lift: 1.5, drive: 0.6 },
	pixie_13: { src: 'r19', coast_lo: 'mini', coast_hi: 'mini', cyl: 4, amp: [1, 0.84, 0.97, 0.8], lift: 2.3, drive: 0.55 }, // tiny four cylinder, thin and raspy
	falke_gt: { idle: 'r19', cyl: 4, lift: 1.7, drive: 0.75, mix: { // eager four cylinder, cleaner than the Firth
		load_lo: [['r19_load_lo', 0.7], ['mini_load_lo', 0.5]],
		load_hi: [['mini_load_hi', 0.6], ['r19_load_hi', 0.6]],
		coast_lo: [['r19_coast_lo', 0.7], ['mini_coast_lo', 0.4]],
		coast_hi: [['mini_coast_hi', 0.6], ['r19_coast_hi', 0.5]] } },
	lyonne: { idle: 'r19', cyl: 4, lift: 2.2, drive: 0.9, mix: { // turbo four, high and dry
		load_lo: [['r19_load_lo', 0.5, [1, 0.9, 0.98, 0.88]], ['mini_load_lo', 0.7]],
		load_hi: [['mini_load_hi', 0.85], ['wrx_load_hi', 0.25]],
		coast_lo: [['mini_coast_lo', 0.8], ['r19_coast_lo', 0.3]],
		coast_hi: [['mini_coast_hi', 0.8], ['r19_coast_hi', 0.3]] } },
	torino_37: { idle: 'r19', cyl: 4, lift: 2.0, drive: 1.0, mix: { // supercharged four with a hard, even bark
		load_lo: [['r19_load_lo', 0.8, [1, 0.7, 0.92, 0.66]], ['mini_load_lo', 0.35]],
		load_hi: [['r19_load_hi', 0.8, [1, 0.7, 0.92, 0.66]], ['mini_load_hi', 0.4]],
		coast_lo: [['r19_coast_lo', 0.8, [1, 0.7, 0.92, 0.66]], ['wrx_coast_lo', 0.25]],
		coast_hi: [['r19_coast_hi', 0.8, [1, 0.7, 0.92, 0.66]], ['wrx_coast_hi', 0.25]] } },
	lyonne_t: { idle: 'wrx', cyl: 4, lift: 2.5, drive: 1.05, mix: { // small four under high boost
		load_lo: [['wrx_load_hi', 0.65], ['mini_load_lo', 0.55]],
		load_hi: [['mini_load_hi', 0.6, [1, 0.8, 0.96, 0.74]], ['wrx_load_hi', 0.6]],
		coast_lo: [['wrx_coast_lo', 0.7], ['mini_coast_lo', 0.4]],
		coast_hi: [['wrx_coast_hi', 0.7], ['mini_coast_hi', 0.4]] } },
};
const takes = {}, rpms = {};
for (const k in TAKES) { const t = takes[k] = constantRevs(k), before = repeats(t.s, t.n); t.s = steady(t.s, t.n); console.log(k, 'engine share', before.toFixed(2), '->', repeats(t.s, t.n).toFixed(2)); }
for (const car in CARS) for (const l of LAYERS) {
	const c = CARS[car], t = c.mix?.[l] ? blend(c.mix[l]) : takes[`${c[l] ?? c.src}_${l}`]; let s = clean(flatten(t.s, t.n), t.n, c.src === 'wrx' ? 0.5 : 0.32); if (c.amp) s = recylinder(s, t.n, c.amp);
	s = voice(loop(s, t.n, c.cyl), t.hz * t.n, c.lift * (l === 'load_hi' ? 1.15 : 1), c.drive * (l.startsWith('load') ? 1.2 : 0.8));
	// at pitch 1.0 every loop runs at 3600 rpm, whatever its own revs were
	wav(`eng_${car}_${l}`, s, Math.round(120 * c.cyl / 4 * t.n), true); (rpms[car] ??= {})[l] = Math.round(t.hz * 30 / 1) + ' rpm ' + (s.length / (t.hz * t.n)).toFixed(2) + 's';
}
console.table(rpms);

// Backfires: single pops of a car with anti-lag; loud ones get a lower copy for body
const at = (t, len, sp = 1) => Float32Array.from({ length: Math.round(len * 22050) }, (_, i) => { const x = (t - 0.006) * R + i * 2 * sp, k = Math.floor(x), u = x - k; return ((LAG[k] || 0) * (1 - u) + (LAG[k + 1] || 0) * u + (LAG[k + 1] || 0) * (1 - u) + (LAG[k + 2] || 0) * u) / 2; });
[[1.566, 1], [1.217, 1], [1.766, 1], [2.938, 0], [5.488, 0], [7.099, 0]].forEach(([t, loud], n) => {
	const L = loud ? 0.42 : 0.26, N = Math.round(L * 22050), a = at(t, 0.19), body = at(t, 0.17 / 0.55, 0.55), o = new Float32Array(N);
	const fade = (i, len) => Math.min(1, i / 20) * Math.pow(Math.max(0, 1 - i / len), 1.3);
	for (let i = 0; i < N; i++) { const dry = (a[i] || 0) * fade(i, a.length) + (loud ? 1.1 : 0.35) * (body[i] || 0) * fade(i, body.length); o[i] += dry; }
	for (const [ms, g] of [[31, 0.2], [53, 0.14], [89, 0.1]]) { const D = Math.round(ms * 22.05); for (let i = N - 1; i >= D; i--) o[i] += o[i - D] * g; } // short reflections from the ground and trees
	let lp = 0; for (let i = 0; i < N; i++) { lp += (o[i] - lp) * 0.13; o[i] = (o[i] + (o[i] - lp) * 0.9) * Math.min(1, (N - i) / 1200); }
	const p = Math.max(...o.map(Math.abs)); wav(`backfire_${n}`, o.map(v => Math.tanh(v / p * (loud ? 1.9 : 1.4)) * 0.92), 22050, false);
});

// Gravel under the wheels
{ const a = Math.round(36 * R), N = Math.round(4 * 22050), F = Math.round(0.6 * 22050), x = i => (GRAVEL[a + 2 * i] + GRAVEL[a + 2 * i + 1]) / 2, raw = Float32Array.from({ length: N + F }, (_, i) => x(i));
	let lp = 0; const hp = flatten(raw.map(v => { lp += (v - lp) * 0.035; return v - lp; }), 700), o = new Float32Array(N);
	for (let i = 0; i < N; i++) { const u = i / F; o[i] = u < 1 ? hp[i] * Math.sin(u * Math.PI / 2) + hp[N + i] * Math.cos(u * Math.PI / 2) : hp[i]; }
	wav('gravel_loop', o.map(v => Math.tanh(v * 0.16)), 22050, true); }
