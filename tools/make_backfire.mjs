// Builds assets/sfx/backfire_0..5.wav (0-2 loud, 3-5 small): node tools/make_backfire.mjs
// A dull pressure pulse that rings in the exhaust pipe, with a little hiss and an outdoor echo.
import fs from 'node:fs';
const RATE = 22050, OUT = new URL('../assets/sfx/', import.meta.url);

function rng(seed) {
	return () => { seed = (seed + 0x6D2B79F5) | 0; let t = Math.imul(seed ^ (seed >>> 15), 1 | seed); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
}
const mix = (a, b, t) => a + (b - a) * t;

function bang(seed, size) {
	const r = rng(seed), n = Math.round(RATE * mix(0.20, 0.34, size)), dry = new Float64Array(n), out = new Float64Array(n);
	const base = mix(80, 98, r()) * mix(1.35, 1, size);
	// Ring of the pipe: frequency, loudness, decay per second
	const modes = [[1, 0.85, 22], [1.93, 0.85, 28], [3.1, 0.58, 38], [4.7, 0.34, 52], [7.2, 0.16, 75]].map(([f, a, d]) => ({ f: base * f * mix(0.95, 1.05, r()), a, d, ph: r() * 0.6 }));
	let lp1 = 0, lp2 = 0, gas = 0;
	for (let i = 0; i < n; i++) {
		const t = i / RATE, cut = mix(0.34, 0.07, Math.min(t * 22, 1)); // noise gets darker while the gas expands
		lp1 += (r() * 2 - 1 - lp1) * cut; lp2 += (lp1 - lp2) * cut; gas += (lp1 - gas) * 0.04;
		let v = lp2 * 3.6 * Math.exp(-t * mix(48, 30, size)) + (lp1 - gas) * 0.24 * Math.exp(-t * 13);
		for (const m of modes) { m.ph += 2 * Math.PI * m.f * (1 + 0.5 * Math.exp(-t * 90)) / RATE; v += Math.sin(m.ph) * m.a * 0.6 * Math.exp(-t * m.d); }
		dry[i] = v * Math.min(t / 0.0012, 1);
	}
	let echo = 0, peak = 0;
	for (let i = 0; i < n; i++) {
		let e = 0;
		for (const [d, a] of [[0.031, 0.26], [0.053, 0.19], [0.087, 0.13]]) { const k = i - Math.round(d * RATE); if (k >= 0) e += dry[k] * a; }
		echo += (e - echo) * 0.16;
		out[i] = Math.tanh((dry[i] + echo) * 1.15) * Math.min((n - i) / (RATE * 0.05), 1);
		peak = Math.max(peak, Math.abs(out[i]));
	}
	return out.map(v => v * 0.85 / peak);
}

[1, 0.88, 0.76, 0.35, 0.2, 0.05].forEach((size, i) => {
	const s = bang(21 + i, size), b = Buffer.alloc(44 + s.length * 2);
	b.write('RIFF', 0); b.writeUInt32LE(36 + s.length * 2, 4); b.write('WAVEfmt ', 8); b.writeUInt32LE(16, 16); b.writeUInt16LE(1, 20); b.writeUInt16LE(1, 22);
	b.writeUInt32LE(RATE, 24); b.writeUInt32LE(RATE * 2, 28); b.writeUInt16LE(2, 32); b.writeUInt16LE(16, 34); b.write('data', 36); b.writeUInt32LE(s.length * 2, 40);
	s.forEach((v, k) => b.writeInt16LE(Math.round(v * 32767), 44 + k * 2));
	fs.writeFileSync(new URL(`backfire_${i}.wav`, OUT), b);
});
