// Renders the seamless music loops in the manner of an Amiga 500 tracker module: four voices, 8-bit samples,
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
		const out = [left, right].map(b => filter(b, this.cut)), m = out[0].length;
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
function filter(b, cut = 5000) {
	const n = b.length, a = 1 - Math.exp(-TAU * cut / SR), out = new Float32Array(n / OVER); let y = 0;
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

// ========== unlockable tunes: harder and faster, 32 bars each ==========
const power = inst(48, R0, 2 * L, t => { const f = fit(hz(48), L), g = fit(hz(55), L), v = saw(f, t, 3200) + saw(g, t, 3200) * 0.9 + saw(f + 1 / L, t, 3200) * 0.6; return Math.tanh(3.4 * v) * at0(t, 0.002) + Math.exp(-t * 70) * rnd() * 0.3; }, L);
const mute = inst(48, R0, 0.17, (t, u) => Math.tanh(4.2 * (saw(hz(48), t, 300 + 3200 * Math.exp(-t * 34)) + saw(hz(55), t, 300 + 2600 * Math.exp(-t * 34)) * 0.8)) * at0(t, 0.001) * (1 - u) ** 1.2 + Math.exp(-t * 130) * rnd() * 0.3);
const growl = inst(36, R0, 0.5, (t, u) => Math.tanh(2.8 * (saw(hz(36), t, 300 + 2900 * Math.exp(-t * 9)) + 0.5 * Math.sin(TAU * hz(36) * t))) * at0(t, 0.001) * (1 - u) ** 0.8);
const scream = inst(72, R0, 2 * L, t => { const f = fit(hz(72), L); return Math.tanh(3.5 * (saw(f, t, 7500) + 0.7 * saw(f + 1 / L, t, 7500) + 0.5 * Math.sin(TAU * 2 * f * t))) * at0(t, 0.003) + Math.exp(-t * 80) * rnd() * 0.4; }, L);
const hard = inst(60, R0, 0.2, (t, u) => Math.tanh(2.4 * (Math.sin(TAU * (52 * t + 4.4 * (1 - Math.exp(-t * 38)))) + rnd() * 0.9 * Math.exp(-t * 220))) * (1 - u) ** 1.1);
const crack = inst(60, R0, 0.22, (t, u) => { const w = rnd(), h = w - z * 0.5; z = w; return Math.tanh(2.2 * (h * 0.7 * Math.exp(-t * 11) + Math.sin(TAU * (205 * t + 0.6 * (1 - Math.exp(-t * 60)))) * Math.exp(-t * 24))) * (1 - u) ** 0.5; });
const crash = inst(60, R0, 0.9, (t, u) => { const w = rnd(), h = w - z; z = w; return h * Math.exp(-t * 3.2) * (1 - u) + Math.sin(TAU * (50 * t + 4 * (1 - Math.exp(-t * 34)))) * 1.5 * Math.exp(-t * 13); });
Object.assign(KIT, { K: [hard, 64], S: [crack, 64], G: [crack, 22], C: [crash, 62], H: [hat, 40], O: [open, 46] });
// X = ringing power chord, x = palm muted, ^ = muted an octave up, - = stop
function riff(m, bar, c, line, vol = 46) {
	const n = 48 + c.root - (c.root > 7 ? 12 : 0);
	[...line].forEach((d, i) => { if (d !== '.') m.set(2, bar * 16 + i, d === '-' ? { n, v: 0 } : d === 'X' ? { i: power, n, v: vol, fade: 0.25 } : { i: mute, n: n + (d === '^' ? 12 : 0), v: vol * 1.05 }); });
}
// single cycles of a sound chip for the leads of the free tunes
const chipwave = fn => inst(60, 64 * hz(60), 0.5, t => fn((t * hz(60)) % 1), 1 / hz(60));
const square = chipwave(p => (p < 0.5 ? 1 : -1)), reed = chipwave(p => (p < 0.375 ? 1 : -0.6) + 0.25 * Math.sin(TAU * p));
const pick = (list, b) => list[b % list.length];
// intro 4 bars, verse 8, bridge 8, verse 8 with the lead an octave of fury, last 4 bars drive back to the start
function banger(name, bpm, o) {
	const m = new Mod(name, bpm), prog = chords(`${o.intro} ${o.A} ${o.B} ${o.A} ${o.out}`); m.rows = 32 * 16; m.cut = 8000; // more bite than the first three
	prog.forEach((c, b) => {
		const part = b < 4 ? 'intro' : b < 12 ? 'A' : b < 20 ? 'B' : b < 28 ? 'A2' : 'out', k = b % 4, up = o.up && part === 'A2' ? o.up : 0;
		if (up) c = { ...c, root: (c.root + up) % 12 };
		let d = b === 0 ? o.drums.start : k === 3 ? pick(o.drums.fill, b >> 2) : pick(part === 'B' ? o.drums.B : o.drums.A, b);
		if ([4, 12, 20, 28].includes(b)) d = 'C' + d.slice(1);
		drums(m, b, d);
		bass(m, b, c, pick(part === 'B' ? o.bassB : o.bassA, b), o.bass ?? growl, o.bassVol ?? 36);
		const style = o.back[part], line = pick(o.lines[style], b);
		if (style === 'riff' || style === 'riff2') riff(m, b, c, line); else if (style === 'arp') arps(m, b, c, line, 40); else if (style === 'stab') stabs(m, b, c, line, 56); else pads(m, b, c, 46);
	});
	lead(m, 4, o.tA, o.leadA ?? scream, 36); lead(m, 12, o.tB, o.leadB ?? synth, 52); lead(m, 20, o.tA, o.leadA2 ?? scream, 40, o.up ?? 0);
	if (o.hook) { lead(m, 0, o.hook, o.leadHook ?? synth, 44); lead(m, 28, o.hook, o.leadOut ?? scream, 36); }
	return m;
}
const EXTRA = {
	// free from the start: bright chase with octave bass, G minor, the last verse a whole tone higher
	turbolader: () => banger('turbolader', 158, { intro: 'Gm Eb F D', A: 'Gm Eb Bb F Gm Eb Cm D', B: 'Eb F Gm Bb Eb F D D', out: 'Gm Eb F D', up: 2,
		drums: { start: 'K...K...K...K.KK', A: ['K.H.S.H.K.H.S.O.', 'K.H.S.HKK.H.S.OG'], B: ['K.HKS.H.K.HKS.O.'], fill: ['K.H.S.H.KKS.SStu', 'K.KKS.KKSSSSttuu'] },
		bassA: ['0.1.0.1.0.1.0.15', '0.1.0.1.0.1.5.71'], bassB: ['0.010.010.010.51'], bass: round, bassVol: 40,
		back: { intro: 'arp', A: 'stab', B: 'arp', A2: 'arp', out: 'riff' }, lines: { arp: ['x.x^x.x^x.x^x.^^', 'x.x^x.x^x.^^x.x^'], stab: ['X.....X...X.....', 'X.....X...X..x.x'], riff: ['X..X..X.X..X..X.'] }, leadA: square, leadA2: reed, leadB: synth, leadHook: square, leadOut: reed,
		tA: '74:2 79:2 82:3 81:1 79:2 74:2 79:4 | 75:2 79:2 82:6~ 79:2 75:4 | 77:3 74:1 70:2 74:2 77:4 82:4 | 81:3 77:1 72:2 77:2 /84:6~ r:2 | 86:3 82:1 79:2 82:2 86:4 r:2 84:2 | 87:3 86:1 82:2 79:2 82:6~ r:2 | 84:2 87:2 84:2 79:2 75:4 79:4 | 78:2 81:2 86:4 /90:6~ r:2',
		tB: '79:6~ 75:2 82:6 r:2 | 81:6~ 77:2 84:6 r:2 | 82:3 86:3 91:4~ 86:2 82:4 | 86:4 82:4 77:4 82:4 | 87:2 r:1 87:1 86:2 82:2 79:4 82:4 | 89:2 r:1 89:1 87:2 84:2 81:4 84:4 | 86:3 90:3 93:4~ 90:2 86:2 r:2 | 78:1 81:1 86:1 90:1 78:1 81:1 86:1 90:1 /93:6~ r:2',
		hook: '79:1 r:1 79:1 r:1 82:2 79:2 86:4 r:4 | 79:1 r:1 79:1 r:1 82:2 79:2 87:4 82:4 | 84:3 81:3 77:2 81:4 84:4 | 78:2 81:2 86:2 81:2 90:6~ r:2' }),
	// free from the start: funk with slap bass and plenty of gaps, E minor
	handbremse: () => banger('handbremse', 134, { intro: 'Em Em G B', A: 'Em Em G A Em Em C D', B: 'C D Bm Em C D B B', out: 'Em Em G B',
		drums: { start: 'k.h.h.h.k.h.h.ss', A: ['k.hgs.h.hkkgs.hg', 'k.hgs.hkhgk.s.og'], B: ['k.h.s.hkk.h.s.o.', 'k.h.s.h.k.hks.og'], fill: ['k.hgs.k.hgk.stut', 'k.hgs.k.ssg.ttuu'] },
		bassA: ['0.x1..0x.7.0x1.5', '0..1.0x.0.x1.751'], bassB: ['0..1.0.x0..1.57.'], bass: slap, bassVol: 52,
		back: { intro: 'stab', A: 'stab', B: 'pad', A2: 'arp', out: 'stab' }, lines: { stab: ['....X..x....X.x.', '..X...x...X..X..'], pad: [''], arp: ['..x.^..x..x.^.x.'] }, leadA: reed, leadA2: square, leadB: guitar, leadHook: square, leadOut: square,
		tA: 'r:2 76:1 79:1 r:2 83:2 81:1 79:1 76:2 r:4 | r:2 76:1 79:1 r:2 86:3 83:1 81:2 79:2 76:2 | r:2 79:2 83:2 86:4 83:2 79:4 | 81:3 85:3 88:4~ 85:2 81:4 | r:2 88:1 86:1 r:2 83:2 86:1 83:1 81:2 79:4 | 76:2 79:2 83:6~ r:2 81:2 79:2 | 79:3 84:3 88:4 84:2 79:4 | 78:2 81:2 86:4 /90:4~ r:4',
		tB: '79:6~ 76:2 84:8~ | 81:6~ 78:2 86:8~ | 83:3 86:3 90:4 86:2 83:4 | 88:6~ 83:2 79:6 r:2 | 84:2 r:1 84:1 83:2 79:2 76:4 79:4 | 86:2 r:1 86:1 84:2 81:2 78:4 81:4 | 83:4 87:4 90:8~ | 87:1 83:1 78:1 83:1 87:1 83:1 78:1 75:1 71:4 r:4',
		hook: '76:1 r:2 76:1 r:2 79:2 81:2 83:2 r:4 | 76:1 r:2 76:1 r:2 79:2 86:2 83:2 r:4 | 83:3 79:3 74:2 79:4 83:4 | 78:2 83:2 87:2 83:2 90:4~ r:4' }),
	// free from the start: the fastest of the three, A minor, the last verse jumps to C minor
	nachbrenner: () => banger('nachbrenner', 168, { intro: 'Am G F E', A: 'Am G F G Am C Dm E', B: 'F C G Am F C E E', out: 'Am G F E', up: 3,
		drums: { start: 'K...H...K...H.KK', A: ['K.H.S.H.K.HKS.H.', 'K.HKS.H.K.H.S.O.'], B: ['K.H.S.HKK.H.S.O.', 'K.HKS.HKK.HKS.OG'], fill: ['K.H.S.HKK.S.SSSS', 'K.HKS.KKSSK.SStu'] },
		bassA: ['0.000.000.000.01', '0.010.010.010.51'], bassB: ['0010001000100015'], bassVol: 36,
		back: { intro: 'arp', A: 'riff', B: 'arp', A2: 'arp', out: 'arp' }, lines: { arp: ['xx^xx^xxxx^xx^x^', 'xx^xx^xx^^xx^^x^'], riff: ['X...xx.xX...xx^^', 'X...xx.xX.X.X.xx'] }, leadA: reed, leadA2: square, leadB: scream, leadHook: reed, leadOut: reed,
		tA: '81:4 76:2 81:2 84:4 83:2 81:2 | 83:4 79:2 83:2 86:6~ r:2 | 84:3 81:3 77:2 81:4 84:4 | 86:3 83:3 79:2 83:4 86:4 | 88:4 84:2 81:2 88:2 86:2 84:4 | 88:3 84:3 79:2 84:6~ r:2 | 86:2 81:2 86:2 89:2 86:4 81:4 | 83:2 80:2 83:2 86:2 /88:6~ r:2',
		tB: '77:2 81:2 84:2 81:2 84:6~ r:2 | 76:2 79:2 84:2 79:2 88:6~ r:2 | 79:2 83:2 86:2 83:2 86:4 83:4 | 84:4 81:4 76:6 r:2 | 89:3 88:1 84:4 81:4 84:4 | 88:3 86:1 84:4 79:4 84:4 | 83:4 80:4 88:8~ | 88:1 83:1 80:1 83:1 88:1 83:1 80:1 83:1 92:6~ r:2',
		hook: '81:2 r:2 84:2 r:2 88:6~ r:2 | 79:2 r:2 83:2 r:2 86:6~ r:2 | 77:2 81:2 84:2 81:2 89:4 84:4 | 76:2 80:2 83:2 80:2 88:4 83:4' }),
	// rain forest: breakbeat and toms, A minor
	monsun: () => banger('monsun', 150, { intro: 'Am Am F G', A: 'Am Am F G Am Am Dm E', B: 'F G Em Am F G E E', out: 'Am Am F G',
		drums: { start: 'K...t...K..uK.tu', A: ['K.HGS.HKGKH.S.OG', 'K.HKS.HG.KHKS.tu'], B: ['K.H.S.HKK.H.S.O.', 'KKH.S.HK.KH.S.OG'], fill: ['K.HGS.KGSGtttuuS', 'K.KGS.KKS.SSttuu'] },
		bassA: ['0.010.0100101.57', '0.010.01001.1.75'], bassB: ['0010001000100015'],
		back: { intro: 'riff', A: 'arp', B: 'riff2', A2: 'riff', out: 'riff' }, lines: { arp: ['x.xx^.xxx.xx^.x^'], riff: ['X..xxx.xX..xxx^.', 'X..xxx.xX.X.xx^^'], riff2: ['X.xxX.xxX.xxX.xx'] },
		tA: '69:2 72:2 76:3 74:1 72:2 74:2 76:4 | 81:3 79:1 76:4~ 74:2 72:2 74:4 | 72:2 r:1 72:1 77:2 76:2 72:4 69:4 | 74:2 r:1 74:1 79:2 77:2 74:6~ r:2 | 69:2 72:2 76:3 74:1 76:2 79:2 81:4 | 84:3 83:1 81:4~ 79:2 76:2 79:4 | 77:2 74:2 81:2 77:2 84:3 81:1 77:4 | 76:2 80:2 83:4 /88:6~ r:2',
		tB: '81:6~ 79:2 77:4 72:4 | 83:6~ 81:2 79:4 74:4 | 79:3 83:3 76:2 79:4 r:4 | 76:2 81:2 84:6~ 83:2 81:2 r:2 | 84:3 81:3 77:2 81:4 84:4 | 86:3 83:3 79:2 83:4 86:4 | 88:4~ 83:2 80:2 76:4 80:4 | 83:1 80:1 76:1 80:1 83:1 80:1 76:1 80:1 88:6~ r:2',
		hook: '69:1 r:1 69:1 r:1 72:2 74:2 76:4 r:4 | 69:1 r:1 69:1 r:1 72:2 74:2 79:4 76:4 | 77:3 76:3 72:2 69:4 72:4 | 74:3 71:3 74:2 79:4 83:4' }),
	// desert: galloping guitars, E phrygian dominant
	sandsturm: () => banger('sandsturm', 148, { intro: 'E F E Dm', A: 'E E F E E F Dm E', B: 'Am G F E Am Dm F E', out: 'E F E Dm',
		drums: { start: 'K.......K...K.KK', A: ['K.KKS.KKK.KKS.KO', 'K.KKS.KKK.KKS.OG'], B: ['K.H.S.H.K.HKS.H.', 'K.H.S.HKK.HKS.O.'], fill: ['K.KKS.KKS.SStutu', 'K.KKS.KKSSSSttuu'] },
		bassA: ['0.000.000.000.00', '0.000.000.001.57'], bassB: ['0.010.010.010.01'],
		back: { intro: 'riff', A: 'riff', B: 'arp', A2: 'riff2', out: 'riff' }, lines: { riff: ['X.xxx.xxx.xxX.X.', 'x.xxx.xxX...X.^^'], riff2: ['X.xxX.xxX.xxX.X.'], arp: ['x.xx^.xxx.xx^.xx'] },
		tA: '76:3 77:1 80:2 77:2 76:4 r:4 | 80:2 81:2 83:3 81:1 80:2 77:2 76:4 | 77:3 76:1 77:2 81:2 84:4 83:2 81:2 | 80:6~ r:2 76:2 77:2 80:4 | 83:3 84:1 83:2 81:2 80:4 r:4 | 84:2 83:1 81:1 84:2 83:1 81:1 80:2 77:2 81:4 | 86:3 84:1 81:2 77:2 74:4 77:4 | 76:1 77:1 80:1 81:1 83:2 80:2 /88:6~ r:2',
		tB: '81:4 84:4 88:6~ r:2 | 86:4 83:4 79:6 r:2 | 84:4 81:4 77:4 81:4 | 80:6~ 83:2 76:6 r:2 | 81:2 83:2 84:4 /88:6~ r:2 | 89:4 86:4 81:4 86:4 | 84:2 81:2 84:2 81:2 89:4 84:4 | 83:2 80:2 83:2 80:2 /92:6~ r:2',
		hook: '76:1 77:1 76:2 r:4 76:1 77:1 80:2 r:4 | 77:1 81:1 84:2 r:4 84:1 83:1 81:2 r:4 | 76:1 77:1 76:2 r:4 80:1 81:1 83:2 r:4 | 86:2 84:2 81:2 77:2 /81:6~ r:2' }),
	// snow: icy arpeggios over double kicks, B minor
	blitzeis: () => banger('blitzeis', 156, { intro: 'Bm Bm G F#', A: 'Bm Bm G A Bm D G F#', B: 'Em A D G Em F# Bm Bm', out: 'Bm Bm G F#',
		drums: { start: 'H.H.H.H.H.H.K.KK', A: ['K.H.S.HKK.H.S.O.', 'K.HKS.H.K.HKS.OG'], B: ['K.KHS.KHK.KHS.KO'], fill: ['K.HKS.H.KKS.SSSS', 'K.HKS.KKS.KSSStu'] },
		bassA: ['0.010.010.010.01', '0010001000100157'], bassB: ['0.000.100.000.15'],
		back: { intro: 'arp', A: 'arp', B: 'riff', A2: 'riff2', out: 'riff2' }, lines: { arp: ['xx^xx^xxxx^xx^x^'], riff: ['X...xxxxX...xx^^'], riff2: ['X..X..X.xxX..X..', 'X..X..X.xxxxX.X.'] }, leadA: synth, leadB: scream,
		tA: '83:1 78:1 83:1 78:1 86:2 85:2 83:4 r:4 | 83:1 78:1 83:1 78:1 88:2 86:2 85:4 83:4 | 86:3 83:3 79:2 83:4 86:4 | 85:3 81:3 76:2 81:4 85:4 | 83:1 78:1 83:1 78:1 90:2 88:2 86:4 r:4 | 86:2 81:2 86:2 88:2 90:6~ r:2 | 91:3 90:1 86:4 83:4 86:4 | 85:4 82:4 /90:6~ r:2',
		tB: '79:6~ 76:2 83:6 r:2 | 81:6~ 76:2 85:6 r:2 | 81:4 86:4 90:6~ r:2 | 83:4 86:4 91:6~ r:2 | 88:3 86:3 83:2 79:4 83:4 | 82:3 85:3 90:2 /94:6~ r:2 | 90:2 86:2 83:2 86:2 90:2 86:2 83:4 | 85:2 83:2 78:2 83:2 85:4 86:4',
		hook: '71:2 r:2 74:2 r:2 78:6~ r:2 | 71:2 r:2 74:2 r:2 79:4 78:4 | 74:3 71:3 67:2 71:4 74:4 | 73:3 70:3 73:2 78:4 82:4' }),
	// rallycross: thrash, D phrygian, the fastest riffs
	vollkontakt: () => banger('vollkontakt', 164, { intro: 'Dm Dm Eb Dm', A: 'Dm Dm Eb Dm Dm F Eb C', B: 'Bb C Dm Dm Bb C A A', out: 'Dm Eb Dm A',
		drums: { start: 'K.......K.K.S.SS', A: ['K.S.K.S.KKS.K.SK', 'K.S.KKS.K.S.KKSG'], B: ['K.H.S.H.KKH.S.O.', 'K.HKS.H.K.HKS.O.'], fill: ['KKS.KKS.SSSSttuu', 'K.SSK.SSK.SStutu'] },
		bassA: ['0000000000000000', '0000000000001057'], bassB: ['0.000.000.000.15'], bassVol: 34,
		back: { intro: 'riff', A: 'riff', B: 'riff2', A2: 'riff', out: 'riff' }, lines: { riff: ['xxxXxxxXxxxXxx^^', 'xxxXxxxXxxX.X.X.'], riff2: ['X.......X...xxxx', 'X.......X..X..X.'] }, leadB: scream,
		tA: '74:2 r:2 77:1 74:1 r:2 79:2 77:2 74:4 | 74:2 r:2 77:1 74:1 r:2 80:2 79:2 77:4 | 79:3 75:3 82:6~ 79:2 r:2 | 81:2 79:2 77:2 75:2 74:6 r:2 | 86:2 r:2 84:1 86:1 r:2 89:2 86:2 84:4 | 84:3 81:3 77:2 81:4 84:4 | 82:3 79:3 75:2 79:4 82:4 | 84:1 79:1 76:1 79:1 84:1 79:1 76:1 79:1 /88:6~ r:2',
		tB: '77:4 82:4 86:6~ r:2 | 79:4 84:4 88:6~ r:2 | 89:3 88:1 86:4 81:4 86:4 | 89:2 r:1 89:1 88:2 86:2 84:4 81:4 | 82:2 86:2 89:4~ 86:2 82:2 86:4 | 84:2 88:2 91:4~ 88:2 84:2 88:4 | 85:4 88:4 81:4 85:4 | 88:1 85:1 81:1 85:1 88:1 85:1 81:1 85:1 93:6~ r:2' }),
	// hill climb: C minor that climbs a whole tone for the last verse
	gipfelsturm: () => banger('gipfelsturm', 152, { intro: 'Cm Cm Ab Bb', A: 'Cm Ab Bb Cm Cm Eb Ab G', B: 'Fm Bb Eb Cm Fm Bb G G', out: 'Dm Bb A G', up: 2,
		drums: { start: 'K...K...K.K.KKKK', A: ['K.HKS.H.KKH.S.O.', 'K.HKS.HKK.H.S.OG'], B: ['K.H.S.H.K.H.S.H.', 'K.H.S.HKK.HKS.O.'], fill: ['K.HKS.HKSSK.SStu', 'K.K.S.S.SSSSttuu'] },
		bassA: ['0.010.010.010.51', '0.01001.0.010157'], bassB: ['0..0..1.0..0..51'],
		back: { intro: 'riff', A: 'stab', B: 'arp', A2: 'riff2', out: 'riff' }, lines: { riff: ['X..X..X.X..X..X.', 'X..X..X.xxxxxxxx'], riff2: ['X.xxX.xxX.xxX.X.', 'X.xxX.xxX..X..X.'], stab: ['X..x..X...x.X.x.'], arp: ['x.xx^.x.x.xx^.x^'] },
		tA: '72:3 75:3 79:2 84:6~ r:2 | 80:3 84:1 82:2 80:2 79:4 75:4 | 77:3 82:3 77:2 86:6~ r:2 | 84:2 82:2 79:2 75:2 72:4 r:4 | 79:3 84:3 79:2 87:6~ r:2 | 87:3 86:1 84:2 82:2 79:4 82:4 | 84:3 80:3 75:2 80:4 84:4 | 83:4 86:4 /91:6~ r:2',
		tB: '80:6~ 77:2 72:4 77:4 | 82:6~ 77:2 74:4 77:4 | 79:4 82:4 87:6~ r:2 | 84:4 79:4 75:4 r:4 | 80:2 84:2 89:4~ 84:2 80:2 84:4 | 82:2 86:2 89:4~ 86:2 82:2 86:4 | 83:3 86:3 91:6~ 86:2 83:2 | 79:1 83:1 86:1 83:1 79:1 83:1 86:1 83:1 91:6~ r:2' }),
	// desert tour: a caravan on the D hijaz scale
	karawane: () => banger('karawane', 142, { intro: 'D D Eb D', A: 'D D Eb D Gm Cm Eb D', B: 'Gm F Eb D Gm Cm D D', out: 'Gm Eb Cm D',
		drums: { start: 'K..K..K.K..KS.SS', A: ['K..KS.H.K.HKS.H.', 'K..KS.HKK.HKS.GG'], B: ['K.H.S.HKK.H.S.H.', 'K.HKS.H.K.HKS.O.'], fill: ['K..KS..KS.SSttuu', 'K.K.S.SSK.SSSttu'] },
		bassA: ['0..00.1.0..05.1.', '0..00.1.0.0.1.57'], bassB: ['0.010.010.010.51'],
		back: { intro: 'riff', A: 'stab', B: 'arp', A2: 'riff', out: 'riff' }, lines: { riff: ['X..xX.x.X..xX.^^', 'X..xX.x.X.xxX.^.'], stab: ['X..x....X..x..x.'], arp: ['x.xx^.x.x.xx^.x^'] }, leadA: synth, leadB: scream,
		tA: '74:3 75:1 78:4 79:2 78:2 75:4 | 78:3 79:1 81:4 82:2 81:2 79:4 | 82:3 81:1 79:4 78:2 79:2 75:4 | 78:2 75:2 74:6~ r:2 74:2 78:2 | 82:4 86:6~ 84:2 82:4 | 84:3 82:1 79:4 75:4 79:4 | 82:2 81:2 79:2 78:2 79:2 82:2 87:4 | 86:4 84:2 82:2 81:2 78:2 /86:2 r:2',
		tB: '86:6~ 82:2 79:4 82:4 | 84:6~ 81:2 77:4 81:4 | 82:6~ 79:2 75:4 79:4 | 81:2 78:2 74:2 78:2 81:6 r:2 | 91:4 86:2 82:2 86:4 82:4 | 87:3 84:3 79:2 84:4 87:4 | 90:3 87:3 86:2 84:2 82:2 81:4 | 78:1 79:1 81:1 82:1 84:1 82:1 81:1 79:1 /86:6~ r:2' }),
	// city championship: fado chords at ska speed, A minor
	alfama: () => banger('alfama', 158, { intro: 'Am Am F E', A: 'Am Am Dm E Am C F E', B: 'F G C Am Dm Am E E', out: 'Am G F E', up: 2,
		drums: { start: 'K.H.K.H.K.H.S.SS', A: ['K.H.S.H.K.HKS.H.', 'K.H.S.HKK.H.S.OG'], B: ['K.HKS.H.K.HKS.O.', 'K.H.S.HKK.H.S.H.'], fill: ['K.H.S.SSK.SSttuu', 'K.HKS.KKS.SSSttu'] },
		bassA: ['0...5...0...5.1.', '0...5...0.1.5.7.'], bassB: ['0.010.010.010.15'],
		back: { intro: 'arp', A: 'ska', B: 'riff', A2: 'ska', out: 'riff' }, lines: { ska: ['..X...X...X...X.'], arp: ['x.x^x.x^x.x^x.x^'], riff: ['X..X..X.X..X..X.', 'X..X..X.X.X.X.^^'] }, leadA: synth, leadB: guitar,
		tA: '81:2 84:2 88:4 86:2 84:2 83:4 | 84:3 83:1 81:4 76:2 81:2 84:4 | 86:3 89:1 93:4 91:2 89:2 86:4 | 88:4 83:2 80:2 88:6~ r:2 | 93:4 88:2 84:2 88:4 84:4 | 91:3 88:1 84:4 79:2 84:2 88:4 | 89:2 88:2 86:2 84:2 81:4 84:4 | 83:4 80:4 /88:6~ r:2',
		tB: '89:6~ 84:2 81:4 84:4 | 91:6~ 86:2 83:4 86:4 | 88:3 84:3 79:2 84:4 88:4 | 93:4 88:4 84:6 r:2 | 86:2 89:2 93:4~ 89:2 86:2 89:4 | 84:2 88:2 93:4~ 88:2 84:2 88:4 | 83:3 86:3 88:2 92:4 88:4 | 88:1 83:1 80:1 83:1 88:1 83:1 80:1 83:1 92:6~ r:2' }),
	// random mode: drum and bass, F sharp minor
	blindflug: () => banger('blindflug', 170, { intro: 'F#m F#m D E', A: 'F#m F#m D E F#m A D C#', B: 'Bm C# F#m D Bm E C# C#', out: 'F#m D E C#',
		drums: { start: 'K...H.H.K.H.S.SS', A: ['K.H.S.HG.GK.S.HG', 'K.HKS.HG.GKGS.HK'], B: ['K.H.S.H.KKH.S.O.'], fill: ['K.H.S.SGK.SSK.SS', 'K.HKS.KGSGSSttuu'] },
		bassA: ['0.....0.1..0..5.', '0..0..1...0.7.5.'], bassB: ['0.000.100.000.15'], bassVol: 44,
		back: { intro: 'arp', A: 'pad', B: 'riff', A2: 'arp', out: 'riff' }, lines: { arp: ['x.x^.xx^x.x^.x^^'], pad: [''], riff: ['X..xX..xX..xX.xx', 'X..xX..xX.X.X.^^'] }, leadA: synth, leadB: guitar,
		tA: '78:4 85:6~ 83:2 81:4 | 80:4 78:2 76:2 78:6~ r:2 | 81:4 86:6~ 85:2 81:4 | 83:4 80:4 88:6~ r:2 | 90:4 85:6~ 83:2 81:4 | 88:3 85:3 81:2 85:4 88:4 | 86:2 85:2 81:2 78:2 81:4 86:4 | 85:4 80:4 77:4 80:4',
		tB: '83:3 78:3 86:6~ 83:2 r:2 | 85:3 80:3 89:6~ 85:2 r:2 | 90:2 r:2 85:2 r:2 81:4 78:4 | 86:2 r:2 81:2 r:2 78:4 74:4 | 83:1 86:1 90:2 83:1 86:1 90:2 86:4 83:4 | 83:1 88:1 92:2 83:1 88:1 92:2 88:4 83:4 | 85:4 89:4 92:6~ r:2 | 89:1 85:1 80:1 85:1 89:1 85:1 80:1 85:1 /92:6~ r:2' }),
};
if (process.argv[2] === 'extra') { // node tools/make_music.mjs extra <folder> [name], then tools/pack_music.gd
	for (const [name, song] of Object.entries(EXTRA)) if (!process.argv[4] || process.argv[4] === name) song().render(process.argv[3]);
} else {
	const dir = process.argv[2] ?? 'assets/music';
	for (const song of [menu(), race(), rally()]) song.render(dir);
}
export { guitar, synth, pulse, slap, round, padMin };
