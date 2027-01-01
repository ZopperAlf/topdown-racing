// Renders the three seamless music loops of the game (no samples, everything synthesised).
// Usage from the project folder: node tools/make_music.mjs
import fs from 'node:fs';

const SR = 32000;
const TAU = Math.PI * 2;
const hz = (midi) => 440 * Math.pow(2, (midi - 69) / 12);
let seed = 1;
const rnd = () => ((seed = (seed * 48271) % 2147483647) / 2147483647) * 2 - 1;

class Song {
  constructor(bpm, bars) {
    this.step = (SR * 60) / bpm / 4; // one sixteenth
    this.n = Math.round(this.step * 16 * bars);
    this.bus = {};
    this.kicks = [];
  }
  get(bus) { return (this.bus[bus] ??= new Float32Array(this.n)); }
  // Every voice writes modulo the loop length, so tails run over the seam and the loop never clicks.
  voice(bus, at, len, fn) {
    const b = this.get(bus), s = Math.round(at * this.step), m = Math.round(len * SR);
    for (let i = 0; i < m; i++) b[(s + i) % this.n] += fn(i / SR, i / m);
  }
  // Band-limited tone: sum of harmonics whose brightness fades over the note.
  tone(bus, at, midi, sixteenths, amp, { shape = 'saw', bright = 8, decay = 0, attack = 0.004, release = 0.05, detune = 0, vib = 0 } = {}) {
    const f = hz(midi) * (1 + detune), hold = (sixteenths * this.step) / SR, len = hold + release;
    const count = Math.min(24, Math.floor((SR * 0.45) / f));
    this.voice(bus, at, len, (t) => {
      const env = Math.min(t / attack, 1) * (t > hold ? 1 - (t - hold) / release : 1) * Math.exp(-decay * t);
      const cut = bright * (0.35 + 0.65 * Math.exp(-decay * 1.3 * t));
      const ph = TAU * f * t + (vib ? vib * Math.sin(TAU * 5.2 * t) * Math.min(t * 3, 1) : 0);
      let v = 0;
      for (let h = 1; h <= count; h += shape === 'saw' ? 1 : 2) {
        const g = 1 / (1 + Math.pow(h / cut, 3));
        if (g < 0.01) break;
        v += (Math.sin(ph * h) / h) * g;
      }
      return v * env * amp;
    });
  }
  kick(at, amp = 0.95) {
    this.kicks.push(Math.round(at * this.step));
    this.voice('drums', at, 0.26, (t, u) => Math.sin(TAU * (47 * t + 3.1 * (1 - Math.exp(-t * 34)))) * Math.pow(1 - u, 1.6) * amp);
  }
  snare(at, amp = 0.42) {
    let lp = 0;
    this.voice('drums', at, 0.19, (t, u) => {
      const w = rnd(); lp += (w - lp) * 0.35;
      return ((w - lp) * 0.75 + Math.sin(TAU * 186 * t) * Math.exp(-t * 30) * 0.9) * Math.pow(1 - u, 2.4) * amp;
    });
  }
  hat(at, amp = 0.13, len = 0.045) {
    let a = 0, b = 0;
    this.voice('drums', at, len, (t, u) => { const w = rnd(); const h = w - a; a = w; const o = h - b * 0.4; b = h; return o * Math.pow(1 - u, 2.2) * amp; });
  }
  echo(bus, sixteenths, feedback, mix) {
    const b = this.get(bus), d = Math.round(sixteenths * this.step), wet = new Float32Array(b);
    for (let rep = 1, g = mix; g > 0.02; rep++, g *= feedback)
      for (let i = 0; i < this.n; i++) b[(i + d * rep) % this.n] += wet[i] * g;
  }
  render(file, gains, duck) {
    const out = new Float32Array(this.n), pump = new Float32Array(this.n).fill(1), m = Math.round(0.2 * SR);
    for (const k of this.kicks) for (let i = 0; i < m; i++) { const j = (k + i) % this.n; pump[j] = Math.min(pump[j], 1 - duck * (1 - i / m)); }
    for (const [name, g] of Object.entries(gains)) { const b = this.get(name); for (let i = 0; i < this.n; i++) out[i] += b[i] * g * (name === 'drums' ? 1 : pump[i]); }
    let sum = 0; for (const v of out) sum += v * v;
    const k = 0.17 / Math.sqrt(sum / this.n);
    const pcm = Buffer.alloc(44 + this.n * 2);
    let peak = 0;
    for (let i = 0; i < this.n; i++) { const v = Math.tanh(out[i] * k * 1.1) * 0.92; peak = Math.max(peak, Math.abs(v)); pcm.writeInt16LE(Math.round(v * 32767), 44 + i * 2); }
    pcm.write('RIFF', 0); pcm.writeUInt32LE(36 + this.n * 2, 4); pcm.write('WAVEfmt ', 8); pcm.writeUInt32LE(16, 16); pcm.writeUInt16LE(1, 20); pcm.writeUInt16LE(1, 22);
    pcm.writeUInt32LE(SR, 24); pcm.writeUInt32LE(SR * 2, 28); pcm.writeUInt16LE(2, 32); pcm.writeUInt16LE(16, 34); pcm.write('data', 36); pcm.writeUInt32LE(this.n * 2, 40);
    fs.writeFileSync(file, pcm);
    console.log(file, (this.n / SR).toFixed(1) + ' s', 'peak', peak.toFixed(2), 'seam', Math.abs(pcm.readInt16LE(44) - pcm.readInt16LE(42 + this.n * 2)));
  }
}
const MIN = [0, 3, 7], MAJ = [0, 4, 7];
const chordNotes = ([root, q]) => q.map((i) => root + i);

function menu() { // relaxed synth-pop, Am F C G
  const s = new Song(100, 16), prog = [[57, [0, 3, 7, 10]], [53, [0, 4, 7, 11]], [48, [0, 4, 7, 11]], [55, [0, 4, 7, 9]]];
  const tune = [[0, 76, 3], [3, 74, 3], [6, 72, 4], [12, 69, 4], [16, 72, 3], [19, 74, 3], [22, 76, 8], [32, 79, 3], [35, 76, 3], [38, 74, 4], [44, 72, 4], [48, 74, 6], [54, 71, 8]];
  for (let bar = 0; bar < 16; bar++) {
    const c = prog[bar % 4], at = bar * 16, notes = chordNotes(c);
    notes.forEach((m, i) => { s.tone('pad', at, m, 15.5, 0.16, { bright: 3.5, attack: 0.25, release: 0.5, detune: i % 2 ? 0.0025 : -0.0025 }); s.tone('pad', at, m + 12, 15.5, 0.05, { bright: 2, attack: 0.4, release: 0.5 }); });
    for (const [o, l] of [[0, 3], [3, 2], [6, 2], [10, 3], [14, 2]]) s.tone('bass', at + o, c[0] - (c[0] > 52 ? 24 : 12), l, 0.5, { bright: 3, decay: 3 });
    for (let i = 0; i < 8; i++) s.tone('arp', at + i * 2, notes[[0, 2, 1, 3, 2, 1, 3, 2][i]] + 12, 1.5, 0.22, { shape: 'square', bright: 4, decay: 9 });
    if (bar >= 4) { s.kick(at); s.kick(at + 7, 0.6); s.kick(at + 8, 0.8); s.snare(at + 4, 0.28); s.snare(at + 12, 0.28); }
    for (let i = 0; i < 8; i++) s.hat(at + i * 2, i % 2 ? 0.11 : 0.05);
  }
  for (const rep of [8, 12]) for (const [o, m, l] of tune) s.tone('lead', rep * 16 + o, m, l, 0.24, { shape: 'square', bright: 5, decay: 1.2, attack: 0.012, release: 0.12, vib: 0.12 });
  s.echo('arp', 3, 0.45, 0.4); s.echo('lead', 6, 0.4, 0.35);
  s.render('assets/music/menu.wav', { pad: 1, bass: 0.8, arp: 0.8, lead: 0.85, drums: 0.75 }, 0.3);
}

function race() { // driving 80s racing theme in E minor
  const s = new Song(132, 16), prog = [[52, MIN], [48, MAJ], [55, MAJ], [50, MAJ], [52, MIN], [48, MAJ], [57, MIN], [47, MAJ]];
  const tune = [[0, 76, 3], [3, 79, 3], [6, 83, 6], [12, 81, 2], [14, 79, 2], [16, 79, 6], [22, 76, 6], [28, 74, 4], [32, 74, 3], [35, 79, 3], [38, 83, 6], [44, 81, 4], [48, 78, 10], [60, 74, 4],
    [64, 76, 3], [67, 79, 3], [70, 83, 6], [76, 84, 4], [80, 83, 6], [86, 79, 6], [92, 76, 4], [96, 81, 6], [102, 84, 6], [108, 81, 4], [112, 83, 8], [120, 78, 4], [124, 75, 4]];
  for (let bar = 0; bar < 16; bar++) {
    const c = prog[bar % 8], at = bar * 16, low = c[0] - (c[0] > 52 ? 24 : 12), notes = chordNotes(c);
    for (let i = 0; i < 8; i++) s.tone('bass', at + i * 2, low + (i % 4 === 3 ? 12 : 0), 1.6, 0.55, { bright: 6, decay: 6 });
    notes.forEach((m, i) => { s.tone('pad', at, m + 12, 15.5, 0.1, { bright: 5, attack: 0.06, release: 0.2, detune: 0.003 }); s.tone('pad', at, m + 12, 15.5, 0.1, { bright: 5, attack: 0.06, release: 0.2, detune: -0.003 }); });
    for (let i = 0; i < 16; i++) s.tone('arp', at + i, notes[[0, 1, 2, 1, 2, 0, 1, 2][i % 8]] + (i % 8 > 3 ? 24 : 12), 0.8, i % 4 ? 0.15 : 0.22, { shape: 'square', bright: 6, decay: 14 });
    for (let i = 0; i < 4; i++) { s.kick(at + i * 4); s.hat(at + i * 4 + 2, 0.17, 0.08); }
    for (let i = 0; i < 16; i += 1) s.hat(at + i, 0.045);
    s.snare(at + 4); s.snare(at + 12);
    if (bar % 8 === 7) for (let i = 8; i < 16; i++) s.snare(at + i, 0.16 + (i - 8) * 0.03);
  }
  for (const [o, m, l] of tune) for (const d of [-0.002, 0.002]) s.tone('lead', 128 + o, m, l, 0.15, { bright: 7, decay: 0.8, attack: 0.01, release: 0.1, detune: d, vib: 0.15 });
  s.echo('arp', 3, 0.4, 0.3); s.echo('lead', 3, 0.45, 0.35);
  s.render('assets/music/race.wav', { bass: 0.85, pad: 0.75, arp: 0.7, lead: 1, drums: 0.9 }, 0.45);
}

function rally() { // darker night-stage groove in D minor with a broken beat
  const s = new Song(120, 16), prog = [[50, MIN], [50, MIN], [46, MAJ], [48, MAJ], [50, MIN], [53, MAJ], [55, MIN], [45, MAJ]];
  const tune = [[4, 74, 2], [6, 77, 2], [8, 81, 6], [20, 79, 2], [22, 77, 2], [24, 76, 6], [36, 74, 2], [38, 77, 2], [40, 82, 6], [52, 81, 2], [54, 79, 2], [56, 76, 6], [68, 74, 2], [70, 77, 2], [72, 81, 8], [84, 84, 2], [86, 81, 2], [88, 79, 6], [100, 82, 4], [104, 79, 6], [112, 76, 6], [118, 73, 8]];
  for (let bar = 0; bar < 16; bar++) {
    const c = prog[bar % 8], at = bar * 16, low = c[0] - 12, notes = chordNotes(c);
    for (const [o, i, l] of [[0, 0, 2], [3, 0, 1], [4, 0, 1], [6, 12, 1], [8, 0, 2], [11, 7, 1], [12, 0, 1], [14, 10, 1]]) s.tone('bass', at + o, low + (i === 10 && c[1] === MAJ ? 12 : i), l, 0.55, { bright: 5, decay: 5 });
    notes.forEach((m) => { for (const d of [-0.004, 0.004]) s.tone('pad', at, m, 15.8, 0.11, { bright: 3, attack: 0.3, release: 0.35, detune: d }); });
    for (let i = 0; i < 16; i++) if (i % 3 !== 2) s.tone('arp', at + i, notes[(i * 2) % 3] + 24, 0.7, 0.16, { bright: 4, decay: 16 });
    s.kick(at); s.kick(at + 6, 0.7); s.kick(at + 10, 0.85); s.snare(at + 4); s.snare(at + 12); s.snare(at + 15, 0.12);
    for (let i = 0; i < 16; i += 2) s.hat(at + i, i % 4 ? 0.13 : 0.07);
  }
  for (const [o, m, l] of tune) s.tone('lead', 128 + o, m, l, 0.24, { shape: 'square', bright: 4, decay: 0.7, attack: 0.015, release: 0.16, vib: 0.18 });
  s.echo('arp', 3, 0.5, 0.45); s.echo('lead', 6, 0.45, 0.4);
  s.render('assets/music/rally.wav', { bass: 0.85, pad: 0.95, arp: 0.65, lead: 0.8, drums: 0.85 }, 0.35);
}
menu(); race(); rally();
