// Eigene Nudel-Icons, weil es als Emoji nur Spaghetti gibt. Gezeichnet auf 64 x 64. Bauen: node app/tool/icons/bauen.js
const T = '#F2C566', H = '#FBE0A0', D = '#C98F2E';
const weg = (d, f, r = '') => `<path d="${d}" fill="${f}" ${r}/>`;
const strich = (d, f, b) => `<path d="${d}" fill="none" stroke="${f}" stroke-width="${b}" stroke-linecap="round" stroke-linejoin="round"/>`;
const penne = (x, y, w, s = 1) => `<g transform="translate(${x} ${y}) rotate(${w}) scale(${s})">${weg('M-22-8L16-8L24 8L-14 8Z', T, `stroke="${T}" stroke-width="3" stroke-linejoin="round"`)}${strich('M-17-3.5L15-3.5M-14.500 1.5L18 1.5', D, 1.8)}<ellipse cx="19.500" cy="0" rx="3.600" ry="8.800" transform="rotate(-26 19.500 0)" fill="${D}"/></g>`;
const fusilli = (x, y, w, s = 1) => { let g = ''; for (let i = 0; i < 5; i++) { const a = -20 + i * 10; g += strich(`M${a - 4} 9C${a - 1} 2 ${a + 1}-2 ${a + 4}-9`, D, 10) + strich(`M${a - 4} 8C${a - 1} 2 ${a + 1}-2 ${a + 4}-8`, i % 2 ? T : H, 7); } return `<g transform="translate(${x} ${y}) rotate(${w}) scale(${s})">${g}</g>`; };
const farfalle = (x, y, w, s = 1) => { const f = 'M0-5C-8-9-17-15-25-17L-22-11L-27-6L-23 0L-27 6L-22 11L-25 17C-17 15-8 9 0 5Z'; const h = `${weg(f, T, `stroke="${D}" stroke-width="1.800" stroke-linejoin="round"`)}${strich('M-6-3L-17-8M-6 3L-17 8M-7 0L-18 0', D, 1.8)}`;
  return `<g transform="translate(${x} ${y}) rotate(${w}) scale(${s})">${h}<g transform="scale(-1 1)">${h}</g><rect x="-5.500" y="-7" width="11" height="14" rx="5" fill="${H}" stroke="${D}" stroke-width="1.800"/></g>`; };
module.exports = {
  nudeln: penne(29, 20, -24, 0.86) + farfalle(37, 43, 10, 0.86),
  penne: penne(31, 20, -28, 1) + penne(34, 44, -28, 1),
  fusilli: fusilli(32, 32, -38, 1.12),
  farfalle: farfalle(32, 32, -14, 1.08),
  lasagne: [44, 31, 18].map((y, i) => weg(`M6 ${y}q6.500-7 13 0t13 0t13 0t13 0V${y + 7}q-6.500 7-13 0t-13 0t-13 0t-13 0Z`, i % 2 ? H : T, `stroke="${D}" stroke-width="1.800" stroke-linejoin="round"`)).join(''),
  makkaroni: [['M12 34C12 12 42 12 42 32', 0], ['M22 54C22 34 52 32 53 52', 1]].map(([d]) => strich(d, D, 14) + strich(d, T, 10.500) + strich(d, H, 3)).join(''),
  spaetzle: ['M12 20q8-7 14 0t13-3', 'M28 33q9-6 13 1t13-2', 'M10 38q6-6 11 1t10 3', 'M24 52q8-6 13 0t14-3'].map((d) => strich(d, D, 9.500) + strich(d, T, 7)).join(''),
  bandnudeln: [13, 32, 51].map((x, i) => { const d = `M${x} 8C${x + 9} 20 ${x - 9} 30 ${x} 41C${x + 5} 47 ${x + 3} 52 ${x + 1} 56`; return strich(d, D, 14) + strich(d, i % 2 ? H : T, 10.500) + strich(d, i % 2 ? T : H, 2.500); }).join(''),
};
