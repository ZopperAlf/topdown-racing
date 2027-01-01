// Renders the three seamless music loops in the manner of an Amiga 500 tracker module: four voices, 8-bit samples,
// effects that step fifty times a second, hard-edged resampling and the soft output filter of the machine.
// Own compositions, all samples synthesised. Usage from the project folder: node tools/make_music.mjs [output folder]
import fs from 'node:fs';
const OUT = 22050, OVER = 4, SR = OUT * OVER, TAU = Math.PI * 2, CLOCK = 3546895; // PAL Paula clock
const hz = m => 440 * 2 ** ((m - 69) / 12);
let seed = 11; const rnd = () => ((seed = (seed * 48271) % 2147483647) / 2147483647) * 2 - 1;

// ---------- instruments: 8-bit samples, `rate` is the playback rate for the note `base` ----------
function inst(base, rate, len, fn, loop = 0) { // loop in seconds from the end, 0 = one shot
	const n = Math.round(len * rate), f = Float32Array.from({ length: n }, (_, i) => fn(i / rate, i / n)), p = Math.max(...f.map(Math.abs));
	return { base, rate, data: Int8Array.from(f, v => Math.round(v / p * 127)), loop: Math.round(loop * rate) };
}
const saw = (f, t, top) => { let v = 0; for (let h = 1; h * f < top; h++) v += Math.sin(TAU * h * f * t) / h; return v; };
const fit = (f, len) => Math.round(f * len) / len; // whole number of periods, so the loop is silent
const L = 0.4, R0 = 16574, at0 = (t, a) => Math.min(1, t / a);
const guitar = inst(72, R0, 2 * L, t => Math.tanh(2.2 * (saw(fit(hz(72), L), t, 7000) + saw(fit(hz(72), L) + 1 / L, t, 7000) * 0.8)) * at0(t, 0.004) + Math.exp(-t * 90) * rnd() * 0.25, L);
const synth = inst(72, R0, 2 * L, t => { const f = fit(hz(72), L), w = x => Math.sin(TAU * x * t) + Math.sin(TAU * 3 * x * t) / 3 + 0.5 * Math.sin(TAU * 2 * x * t) + Math.sin(TAU * 5 * x * t) / 6; return (w(f) + 0.7 * w(f + 1 / L) + Math.exp(-t * 25) * 0.5 * Math.sin(TAU * 7 * f * t)) * at0(t, 0.006); }, L);
const pulse = inst(60, 64 * hz(60), 0.5, t => ((t * hz(60)) % 1 < 0.25 ? 1 : -0.34), 64 / (64 * hz(60)));
const strings = q => inst(60, R0, 1.6, t => q.reduce((v, s) => v + saw(fit(hz(60 + s), 0.8), t, 3800) + saw(fit(hz(60 + s) * 1.004, 0.8), t, 3800), 0) * at0(t, 0.05), 0.8);
const stab = q => inst(60, R0, 0.42, (t, u) => (q.reduce((v, s) => v + saw(hz(60 + s), t, 1200 + 5500 * Math.exp(-t * 14)) + 0.6 * saw(hz(48 + s), t, 2500), 0) + rnd() * 2 * Math.exp(-t * 60)) * at0(t, 0.002) * Math.exp(-4 * t) * (1 - u));
const MI = [0, 3, 7], MA = [0, 4, 7];
const padMin = strings(MI), padMaj = strings(MA), stabMin = stab(MI), stabMaj = stab(MA);
const slap = inst(36, R0, 0.75, (t, u) => { const f = hz(36); let v = 0; for (let h = 1; h < 26; h++) v += Math.sin(TAU * h * f * t) * Math.sin(h * 0.55) / h * Math.exp(-t * (1.5 + h * 1.1)) * 1.6; return Math.tanh(3.2 * v + 0.35 * Math.sin(TAU * f * 11 * t) * Math.exp(-t * 45) + 0.25 * rnd() * Math.exp(-t * 160)) * Math.exp(-2 * t) * (1 - u); });
const round = inst(36, R0, 0.6, (t, u) => Math.tanh(1.6 * saw(hz(36), t, 250 + 2200 * Math.exp(-t * 11))) * Math.exp(-1.5 * t) * (1 - u));
let z = 0;
const kick = inst(60, R0, 0.22, (t, u) => (Math.sin(TAU * (48 * t + 3.6 * (1 - Math.exp(-t * 32)))) * 1.1 + rnd() * 0.5 * Math.exp(-t * 180)) * (1 - u) ** 1.3);
const snare = inst(60, R0, 0.24, (t, u) => { const w = rnd(), h = w - z * 0.6; z = w; return (h * 0.62 * (u < 0.62 ? 1 - u * 0.55 : 0.66 * Math.exp(-(u - 0.62) * 22)) + Math.sin(TAU * 190 * t) * Math.exp(-t * 26)); });
const hat = inst(60, R0, 0.06, (t, u) => { const w = rnd(), h = w - z; z = w; return h * (1 - u) ** 2.4; });
const open = inst(60, R0, 0.2, (t, u) => { const w = rnd(), h = w - z; z = w; return h * (1 - u) ** 1.4; });
const tom = inst(60, R0, 0.3, (t, u) => (Math.sin(TAU * (105 * t + 1.6 * (1 - Math.exp(-t * 18)))) + rnd() * 0.15) * (1 - u) ** 1.5);

// ---------- tracker ----------
// cell: { i, n, v, arp, vib, fade, cut, from } = sample, note, volume 0..64, arpeggio, vibrato, volume slide per tick, cut tick, glide
class Mod {
	constructor(name, bpm, speed = 6) { Object.assign(this, { name, speed, tick: Math.round(OUT * 2.5 / bpm) * OVER, bars: [], ch: [[], [], [], []] }); }
	set(ch, row, cell) { this.ch[ch][row] = cell; }
	render(dir) {
		const rows = this.rows, n = rows * this.speed * this.tick, left = new Float32Array(n), right = new Float32Array(n);
		this.ch.forEach((cells, c) => {
			let s = null, pos = 0, note = 0, target = 0, vol = 0, cell = {}, age = 0;
			for (let pass = 0; pass < 2; pass++) for (let r = 0, w = 0; r < rows; r++) { // second pass is kept: everything that rings on crosses the seam
				if (cells[r]) { cell = cells[r]; if (cell.i) { s = cell.i; pos = 0; } target = cell.n; note = cell.from ?? cell.n; vol = cell.v; age = 0; }
				for (let t = 0; t < this.speed; t++, age++) {
					if (age && cell.fade) vol = Math.max(0, vol - cell.fade);
					if (cell.cut && age >= cell.cut) vol = 0;
					note += Math.max(-0.7, Math.min(0.7, target - note));
					const pitch = note + (cell.arp ? [0, ...cell.arp][age % (cell.arp.length + 1)] : 0) + (cell.vib && age > 10 ? 0.28 * Math.sin((age - 10) * 0.72) : 0);
					const step = s ? CLOCK / Math.max(60, Math.round(CLOCK / (s.rate * 2 ** ((pitch - s.base) / 12)))) / SR : 0;
					const g = Math.round(vol) / 64 / 128, a = c === 0 || c === 3 ? 0.68 : 0.32; // left, right, right, left as on the machine, but narrower
					for (let k = 0; k < this.tick; k++, w++) {
						if (!s) continue;
						if (pos >= s.data.length) { if (!s.loop) { s = null; continue; } pos -= s.loop; }
						const v = s.data[pos | 0] * g; pos += step;
						if (pass) { left[w] += v * a; right[w] += v * (1 - a); }
					}
				}
			}
		});
		const out = [left, right].map(b => filter(b)), m = out[0].length;
		let sum = 0; for (let i = 0; i < m; i++) sum += (out[0][i] ** 2 + out[1][i] ** 2) / 2;
		const k = 0.155 / Math.sqrt(sum / m), pcm = Buffer.alloc(44 + m * 4); let peak = 0;
		for (let i = 0; i < m; i++) for (let c = 0; c < 2; c++) { const v = Math.tanh(out[c][i] * k) * 0.95; peak = Math.max(peak, Math.abs(v)); pcm.writeInt16LE(Math.round(v * 32767), 44 + i * 4 + c * 2); }
		pcm.write('RIFF', 0); pcm.writeUInt32LE(pcm.length - 8, 4); pcm.write('WAVEfmt ', 8); pcm.writeUInt32LE(16, 16); pcm.writeUInt16LE(1, 20); pcm.writeUInt16LE(2, 22);
		pcm.writeUInt32LE(OUT, 24); pcm.writeUInt32LE(OUT * 4, 28); pcm.writeUInt16LE(4, 32); pcm.writeUInt16LE(16, 34); pcm.write('data', 36); pcm.writeUInt32LE(m * 4, 40);
		fs.writeFileSync(`${dir}/${this.name}.wav`, pcm);
		console.log(this.name.padEnd(6), (m / OUT).toFixed(1) + ' s', 'peak', peak.toFixed(2), 'seam', Math.abs(pcm.readInt16LE(44) - pcm.readInt16LE(44 + (m - 1) * 4)));
	}
}
// Output filter of the Amiga 500 (gentle, from about 5 kHz), then down to the file rate; circular, so the seam stays clean
const FIR = (() => { const h = Array.from({ length: 63 }, (_, i) => { const x = i - 31, c = 0.45 / OVER * 2; return (x ? Math.sin(Math.PI * c * x) / (Math.PI * x) : c) * (0.54 + 0.46 * Math.cos(Math.PI * x / 32)); }), s = h.reduce((a, b) => a + b); return h.map(v => v / s); })();
function filter(b) {
	const n = b.length, a = 1 - Math.exp(-TAU * 5000 / SR), out = new Float32Array(n / OVER); let y = 0;
	for (let i = n - 2000; i < n; i++) y += (b[i] - y) * a;
	for (let i = 0; i < n; i++) b[i] = y += (b[i] - y) * a;
	for (let i = 0; i < out.length; i++) { let v = 0; for (let j = 0; j < 63; j++) v += FIR[j] * b[(i * OVER + j - 31 + n) % n]; out[i] = v; }
	return out;
}

// ---------- notation ----------
const NOTE = { C: 0, 'C#': 1, D: 2, Eb: 3, E: 4, F: 5, 'F#': 6, G: 7, Ab: 8, A: 9, Bb: 10, B: 11 };
const chords = s => s.split(' ').map(c => { const min = c.endsWith('m'); return { root: NOTE[min ? c.slice(0, -1) : c], min, q: min ? [3, 7] : [4, 7] }; });
// '76:3' = note:rows, '~' vibrato, '/' glide from the note before, 'r' rest: rests repeat the note before quietly, the classic one-channel echo
function lead(m, bar, text, ins, vol, up = 0) {
	text.split('|').forEach((line, b) => {
		let row = 0, last = 0;
		for (const tok of line.trim().split(/\s+/)) {
			const [a, l] = tok.split(':'), len = parseInt(l), at = (bar + b) * 16 + row, vib = tok.includes('~') || len >= 6;
			if (a === 'r') m.set(3, at, last ? { i: ins, n: last, v: vol * 0.34, fade: 0.8 } : { n: 72, v: 0 });
			else { const n = +a.replace('/', '') + up; m.set(3, at, { i: ins, n, v: vol, vib, fade: len <= 2 ? 1.1 : 0.45, from: a[0] === '/' && last ? last : undefined }); last = n; }
			row += len;
		}
		if (row !== 16) throw new Error(`bar ${b + 1}: ${row} rows in "${line}"`);
	});
}
const KIT = { k: [kick, 64], s: [snare, 64], h: [hat, 34], o: [open, 38], t: [tom, 56], u: [tom, 56], g: [snare, 20] };
function drums(m, bar, line) { [...line].forEach((c, i) => { if (KIT[c]) m.set(0, bar * 16 + i, { i: KIT[c][0], v: KIT[c][1], n: c === 'u' ? 66 : 60 }); }); }
// digits: 0 root, 1 octave, 5 fifth, 7 seventh, x dead note
function bass(m, bar, c, line, ins, vol = 60) { const low = c.root + (c.root < 9 ? 36 : 24); // A1 to G2
	 [...line].forEach((d, i) => { if (d !== '.') m.set(1, bar * 16 + i, d === 'x' ? { i: ins, n: low + 12, v: vol * 0.5, cut: 2 } : { i: ins, n: low + { 0: 0, 1: 12, 5: 7, 7: 10 }[d], v: vol, fade: 0.7 }); }); }
function arps(m, bar, c, line, vol = 30) { const n = 60 + c.root - (c.root > 7 ? 12 : 0); [...line].forEach((d, i) => { if (d !== '.') m.set(2, bar * 16 + i, { i: pulse, n: n + (d === '^' ? 12 : 0), v: vol, arp: c.q, fade: 1.3 }); }); }
function pads(m, bar, c, vol = 34) { m.set(2, bar * 16, { i: c.min ? padMin : padMaj, n: 60 + c.root - (c.root > 7 ? 12 : 0), v: vol, fade: 0.05 }); }
function stabs(m, bar, c, line, vol = 50) { [...line].forEach((d, i) => { if (d !== '.') m.set(2, bar * 16 + i, { i: c.min ? stabMin : stabMaj, n: 60 + c.root - (c.root > 7 ? 12 : 0), v: d === 'X' ? vol : vol * 0.6 }); }); }

// ---------- title tune: bright, heroic, F major / A minor ----------
function menu() {
	const m = new Mod('menu', 124), A = 'F G Am Am F G C E', B = 'Am Em F C Dm Am Bb E'; m.rows = 28 * 16;
	const tA = '72:3 77:3 81:6~ 79:2 77:2 | 79:3 74:3 83:6~ 81:2 79:2 | 81:6 76:2 84:4 83:2 81:2 | /76:10~ r:2 76:2 79:2 | 81:3 79:3 77:4 76:2 77:2 79:2 | 79:3 77:3 74:4 74:2 76:2 77:2 | 76:4 79:4 /84:6~ r:2 | 83:4 80:4 76:4 r:4';
	const tB = '76:2 r:1 76:1 76:2 74:2 72:4 69:4 | 71:2 r:1 71:1 71:2 72:2 74:4 67:4 | 69:3 72:3 77:6~ 76:2 74:2 | 76:6 72:2 67:6 r:2 | 74:3 77:3 81:6~ 79:2 77:2 | 76:4 81:4 /84:6~ r:2 | 82:3 81:3 77:4 74:2 77:2 82:2 | 83:6~ 80:2 76:2 80:2 83:2 r:2';
	const prog = chords(`Am F Am G ${A} ${B} ${A}`);
	prog.forEach((c, b) => {
		drums(m, b, b < 2 ? 'k...h...k...h...' : b === 3 ? 'k.h.s.h.k.ssttuu' : b % 8 === 3 ? 'k.h.s.hkk.h.s.ss' : b === 27 ? 'k.h.s.h.ssttuuss' : 'k.h.s.hkk.h.s.o.');
		bass(m, b, c, b < 4 ? '0.....0.0...5.1.' : b < 12 || b > 19 ? '0.010.010.010.51' : '0..0..1.0..0..51', round, 33);
		if (b < 4) arps(m, b, c, 'x.x.^.x.x.x.^.x.', 34); else if (b < 12) arps(m, b, c, 'x.xx^.x.x.xx^.x.', 38); else if (b < 20) pads(m, b, c, 46); else stabs(m, b, c, 'X..x..X...x.X...', 56);
	});
	lead(m, 2, '69:2 r:2 72:2 r:2 76:4 r:4 | 74:2 r:2 71:2 r:2 79:6~ r:2', synth, 40);
	lead(m, 4, tA, synth, 52); lead(m, 12, tB, guitar, 38); lead(m, 20, tA, guitar, 40);
	return m;
}
// ---------- circuit: fast and driving, E minor ----------
function race() {
	const m = new Mod('race', 142), A = 'Em Em C D Em G Am B', B = 'C D Bm Em C D B B'; m.rows = 28 * 16;
	const tA = '71:2 76:2 r:2 78:2 79:4 78:2 76:2 | 74:3 /76:5~ r:4 71:2 74:2 | 76:6 72:2 79:4 76:4 | 78:6 74:2 /81:6~ r:2';
	const prog = chords(`Em Em C D ${A} ${A} ${B}`);
	prog.forEach((c, b) => {
		drums(m, b, b === 0 ? 'k...k...k...k.hh' : b % 4 === 3 ? 'k.hks.h.k.hkssut' : b === 27 ? 'k.s.k.s.ssssttuu' : 'k.hks.hkk.hks.o.');
		bass(m, b, c, b < 20 ? '0.010.010.010.01' : '0010001000100015', round, 31);
		if (b < 4) arps(m, b, c, 'x.xx^.xxx.xx^.xx', 32); else if (b < 12) stabs(m, b, c, 'X..x..X.....X.x.', 58); else if (b < 20) arps(m, b, c, 'x.xx^.xxx.xx^.xx', 36); else pads(m, b, c, 46);
	});
	lead(m, 4, tA + ' | 83:2 r:1 83:1 81:2 79:2 78:2 76:4 r:2 | 79:3 78:3 74:6~ r:2 74:2 | 76:3 79:3 81:4 84:2 83:2 81:2 | 83:6~ 78:2 75:4 78:2 r:2', guitar, 42);
	lead(m, 12, tA + ' | /88:4~ 86:2 83:2 81:2 83:2 79:4 | 86:3 83:3 79:4 81:2 83:2 86:2 | 84:2 83:1 81:1 84:2 83:1 81:1 79:2 76:2 /81:4~ | 83:4 87:4 /90:4~ r:4', guitar, 42);
	lead(m, 20, '79:8~ 76:4 79:4 | 81:8~ 78:4 81:4 | 83:6 81:2 78:6 r:2 | 79:4 83:4 /88:6~ r:2 | 84:4 83:2 79:2 76:6 r:2 | 86:4 84:2 81:2 78:6 r:2 | 83:3 87:3 /90:6~ 87:2 r:2 | 83:2 81:2 78:2 75:2 83:1 81:1 78:1 75:1 71:4', synth, 52);
	return m;
}
// ---------- rally and endurance: slap bass funk, D minor ----------
function rally() {
	const m = new Mod('rally', 130), A = 'Dm Dm Bb C Dm Dm Gm A', B = 'Bb C Am Dm Bb C A A'; m.rows = 28 * 16;
	const tA = 'r:2 74:2 77:1 74:1 r:2 81:3 80:1 79:2 77:2 | 74:6~ r:2 72:2 74:2 r:4 | r:2 77:2 82:2 81:2 77:4 74:4 | 76:3 79:3 /84:6~ r:4 | r:2 86:2 84:1 81:1 r:2 84:3 81:1 79:2 77:2 | 81:6~ r:2 77:2 79:2 81:2 r:2 | 82:3 79:3 74:4 79:2 82:2 86:2 | /85:6~ 81:2 76:2 79:2 73:4';
	const tB = '77:8~ 74:4 77:4 | 79:8~ 76:4 79:4 | 81:6 79:2 76:6 r:2 | 77:3 81:3 /86:8~ r:2 | 82:4 81:2 77:2 74:8 | 84:4 82:2 79:2 76:8 | 81:2 r:1 81:1 81:2 82:2 85:4 88:4 | /85:10~ r:6';
	const prog = chords(`Dm Dm Bb C ${A} ${B} ${A}`);
	prog.forEach((c, b) => {
		drums(m, b, b === 0 ? 'h.h.h.h.h.h.h.ss' : b % 8 === 3 || b === 27 ? 'k.hgs.k.hgk.stut' : b % 2 ? 'k.hgs.hkhgk.s.og' : 'k.hgs.h.hkk.s.hg');
		bass(m, b, c, b >= 12 && b < 20 ? '0..1.0.x0..1.57.' : b % 2 ? '0.x1..0x.0.1x571' : '0.x1..0x.7.0x1.5', slap, 50);
		if (b < 4) { if (b > 0) stabs(m, b, c, b === 1 ? '..........X.X...' : 'X.........X..X..', 46); } else if (b < 12) stabs(m, b, c, '....X..x....X.x.', 56); else if (b < 20) pads(m, b, c, 46); else arps(m, b, c, '..x.^..x..x.^.x.', 42);
	});
	lead(m, 4, tA, synth, 54); lead(m, 12, tB, guitar, 40); lead(m, 20, tA, guitar, 42);
	return m;
}
const dir = process.argv[2] ?? 'assets/music';
for (const song of [menu(), race(), rally()]) song.render(dir);
export { guitar, synth, pulse, slap, round, padMin };
