// Draws logo, icon and start picture of TURBO GRAVEL as SVG: assets/ui/logo.svg and icon.svg.
// Usage from the project folder: node tools/make_art.mjs [chrome.exe]  - with Chrome it also renders assets/ui/splash.png.
import fs from 'node:fs'; import { execFileSync } from 'node:child_process'; import path from 'node:path'; import os from 'node:os';
const BG = '#1b2230', INK = '#0e1117', CREAM = '#fff3d6', YELLOW = '#f2b632', ORANGE = '#e8742a', RED = '#d9422c', WINE = '#7a1f2b', TEAL = '#2e755c', GRAVEL = '#c9ab7f';
// Own letters, drawn as strokes in a 66 x 100 box
const ABC = { T: 'M0 11H66M33 11V100', U: 'M11 0V68Q11 89 33 89Q55 89 55 68V0', R: 'M11 100V11H38Q55 11 55 29V39Q55 57 38 57H11M33 57L55 100', B: 'M11 50H38Q55 50 55 66V73Q55 89 38 89H11V11H36Q52 11 52 26V34Q52 50 36 50',
	O: 'M33 11Q55 11 55 32V68Q55 89 33 89Q11 89 11 68V32Q11 11 33 11Z', G: 'M55 34V32Q55 11 33 11Q11 11 11 32V68Q11 89 33 89Q55 89 55 68V55H32', A: 'M11 100V34Q11 11 33 11Q55 11 55 34V100M11 64H55', V: 'M10 0L33 86L56 0', E: 'M60 11H11V89H60M11 50H52', L: 'M11 0V89H60' };
const word = (w, sx, sy) => [...w].map((c, i) => `<path transform="scale(${sx} ${sy}) translate(${i * 77} 0)" d="${ABC[c]}"/>`).join('');
const grad = (id, y0, y1, stops) => `<linearGradient id="${id}" gradientUnits="userSpaceOnUse" x1="0" y1="${y0}" x2="0" y2="${y1}">${stops.map(([o, c]) => `<stop offset="${o}" stop-color="${c}"/>`).join('')}</linearGradient>`;
// Chrome letters of the time: bright sky, hard horizon, glowing ground
const CHROME = [[0, CREAM], [0.3, YELLOW], [0.5, ORANGE], [0.52, WINE], [0.62, RED], [0.85, YELLOW], [1, CREAM]];
const DEFS = grad('chrome', 0, 100, CHROME) + grad('sun', -190, 190, [[0, YELLOW], [0.55, ORANGE], [1, RED]]);
const line = (w, x, y, sx, sy) => { const g = (dx, dy, col, sw) => `<g transform="translate(${x + dx} ${y + dy}) skewX(-12)" fill="none" stroke="${col}" stroke-width="${sw}" stroke-linejoin="miter" stroke-miterlimit="3">${word(w, sx, sy)}</g>`;
	return g(9, 11, INK, 32) + g(6, 7, WINE, 24) + g(3, 4, WINE, 24) + g(0, 0, INK, 30) + g(0, 0, 'url(#chrome)', 20); };
// 640 x 300, origin top left
const logo = () => line('TURBO', 108, 22, 1.27, 1.12) + line('GRAVEL', 80, 160, 1.14, 1.12);
// Sun with the slits of the eighties; the slits show `bg`
const sun = (r, bg) => `<g transform="scale(${r / 190})"><circle r="190" fill="url(#sun)"/>${[[10, 7], [44, 11], [80, 15], [118, 19], [156, 23]].map(([y, h]) => `<rect x="-200" y="${y}" width="400" height="${h}" fill="${bg}"/>`).join('')}</g>`;
const wheel = (x, y) => `<rect x="${x - 10}" y="${y - 18}" width="20" height="36" rx="6" fill="${INK}"/>`;
const car = `${wheel(-38, -42)}${wheel(38, -42)}${wheel(-38, 44)}${wheel(38, 44)}<rect x="-40" y="-82" width="80" height="164" rx="17" fill="${RED}"/><rect x="-10" y="-82" width="20" height="164" fill="${CREAM}"/><path d="M-32-32H32L25-8H-25Z" fill="${BG}"/><path d="M-26 46H26L31 62H-31Z" fill="${BG}"/><rect x="-44" y="74" width="88" height="13" rx="4" fill="${INK}"/><rect x="-33" y="-82" width="16" height="9" rx="3" fill="${YELLOW}"/><rect x="17" y="-82" width="16" height="9" rx="3" fill="${YELLOW}"/>`;
let seed = 5; const rnd = () => (seed = (seed * 48271) % 2147483647) / 2147483647;
// Gravel thrown up behind the car, away from (0, 0) along `deg`
const spray = (n, len, deg) => Array.from({ length: n }, () => { const d = 20 + len * rnd() ** 0.8, a = (deg + (rnd() - 0.5) * 62) * Math.PI / 180, r = (4 + 11 * rnd()) * (1.15 - d / len * 0.6), x = Math.cos(a) * d, y = Math.sin(a) * d; return `<path transform="translate(${x.toFixed(0)} ${y.toFixed(0)}) rotate(${(rnd() * 90).toFixed(0)})" d="M${-r.toFixed(1)} 0L${(-r * 0.3).toFixed(1)} ${-r.toFixed(1)}L${r.toFixed(1)} ${(-r * 0.4).toFixed(1)}L${(r * 0.6).toFixed(1)} ${(r * 0.9).toFixed(1)}Z" fill="${[GRAVEL, CREAM, '#8f7753'][rnd() * 3 | 0]}"/>`; }).join('');
const svg = (w, h, body) => `<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}" viewBox="0 0 ${w} ${h}"><defs>${DEFS}</defs>${body}</svg>\n`;
fs.writeFileSync('assets/ui/logo.svg', svg(640, 300, logo()));
fs.writeFileSync('icon.svg', svg(512, 512, `<rect width="512" height="512" fill="${BG}"/><g transform="translate(256 222)">${sun(184, BG)}</g><path d="M-10 372C120 330 380 330 522 300V522H-10Z" fill="${TEAL}"/><path d="M-10 522V452C140 440 330 420 522 372V522Z" fill="${GRAVEL}"/><path d="M-10 522V486C160 474 340 456 522 412V522Z" fill="#a98a5f"/><g transform="translate(206 384)">${spray(38, 210, 168)}</g><g transform="translate(286 318) rotate(58) scale(1.62)">${car}</g>`));
const bars = [[0, 5, WINE], [9, 7, RED], [20, 9, ORANGE], [33, 11, YELLOW], [48, 9, ORANGE], [61, 7, RED], [72, 5, WINE]].map(([y, h, c]) => `<rect x="0" y="${y}" width="1080" height="${h}" fill="${c}"/>`).join('');
const splash = path.join(os.tmpdir(), 'splash.svg');
fs.writeFileSync(splash, svg(1080, 1080, `<rect width="1080" height="1080" fill="${BG}"/><g transform="translate(540 420)">${sun(330, BG)}</g><g transform="translate(0 790)">${bars}</g><defs><linearGradient id="side"><stop offset="0" stop-color="${BG}"/><stop offset=".22" stop-color="${BG}" stop-opacity="0"/><stop offset=".78" stop-color="${BG}" stop-opacity="0"/><stop offset="1" stop-color="${BG}"/></linearGradient></defs><rect y="782" width="1080" height="96" fill="url(#side)"/><g transform="translate(470 858)">${spray(46, 300, 176)}</g><g transform="translate(590 832) rotate(66) scale(1.25)">${car}</g><g transform="translate(108 340) scale(1.35)">${logo()}</g>`));
if (process.argv[2]) {
	const shot = (src, out, w, h) => { const html = path.join(os.tmpdir(), 'art.html'); fs.writeFileSync(html, `<style>*{margin:0}svg{display:block}</style>` + fs.readFileSync(src, 'utf8')); execFileSync(process.argv[2], ['--headless=new', '--hide-scrollbars', '--force-device-scale-factor=1', `--window-size=${w},${h}`, `--screenshot=${path.resolve(out)}`, 'file:///' + html.replaceAll('\\', '/')], { stdio: 'ignore' }); };
	shot(splash, 'assets/ui/splash.png', 1080, 1080);
	if (process.argv[3]) { shot('icon.svg', process.argv[3] + '/icon.png', 512, 512); shot('assets/ui/logo.svg', process.argv[3] + '/logo.png', 640, 300); }
}
