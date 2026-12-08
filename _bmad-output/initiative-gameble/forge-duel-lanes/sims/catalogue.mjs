// What the catalogue holds and what a collection drawn from packs holds. node catalogue.mjs [reading] [scale] [collections]
// reading: derived (today's publishing code on the real Steam figures, the default) or stored (what the local rows hold)
// scale: how many times each game counts (25 brings the 498 local games to the size of a full import); collections: how many are drawn
import fs from 'node:fs';
import { rng } from './sim.mjs';
import { catalogue, collection } from './pool.mjs';

const FILE = new URL('./catalogue_pairs.json', import.meta.url).pathname, raw = JSON.parse(fs.readFileSync(FILE, 'utf8'));
const READING = process.argv[2] || 'derived', SCALE = Number(process.argv[3] || 25), DRAWS = Number(process.argv[4] || 2000);
const RARITIES = ['common', 'uncommon', 'rare', 'epic', 'legendary'], cards = raw[READING], pad = (x, n = 5) => String(x).padStart(n);
const pct = (x, of) => (100 * x / of).toFixed(1).padStart(6);

console.log(`season ${raw.season}, ${raw.cards} cards, reading: ${READING}`);
console.log(`review counts: stored ${raw.review_count_range.stored.join(' to ')}, Steam ${raw.review_count_range.steam.join(' to ')}; ${raw.stored_review_count_equals_steam} stored counts are Steam's`);

console.log('\ncards by pair\nATQ \\ DEF' + [1, 2, 3, 4, 5].map((d) => pad(d)).join('') + '  total');
for (let a = 1; a <= 10; a++) { const row = [1, 2, 3, 4, 5].map((d) => cards.filter((c) => c[0] === a && c[1] === d).length); console.log(pad(a, 9) + row.map((x) => pad(x)).join('') + pad(row.reduce((s, x) => s + x, 0), 7)); }
console.log('    total' + [1, 2, 3, 4, 5].map((d) => pad(cards.filter((c) => c[1] === d).length)).join('') + pad(cards.length, 7));
const counts = new Map(); for (const c of cards) counts.set(c[0] + '/' + c[1], (counts.get(c[0] + '/' + c[1]) || 0) + 1);
const sorted = [...counts].sort((x, y) => x[1] - y[1]);
console.log(`pairs held: ${counts.size} of 50; fewer than 8 cards: ${sorted.filter((p) => p[1] < 8).map((p) => p[0] + ' (' + p[1] + ')').join(', ')}`);

console.log('\nby rarity     cards  share   ATQ       DEF 1    2    3    4    5   mean cost   chance a pack card');
const ODDS = [7600, 1900, 430, 65, 5];
RARITIES.forEach((name, i) => {
  const of = cards.filter((c) => c[2] === i + 1), atq = of.map((c) => c[0]);
  console.log(`${name.padEnd(12)} ${pad(of.length)} ${pct(of.length, cards.length)}   ${String(Math.min(...atq)).padStart(2)}-${String(Math.max(...atq)).padEnd(2)}       ${[1, 2, 3, 4, 5].map((d) => pad(of.filter((c) => c[1] === d).length, 4)).join(' ')}   ${(of.reduce((s, c) => s + c[0] + c[1], 0) / of.length).toFixed(1).padStart(6)}   ${pct(ODDS[i], 10000)} %`);
});
const drawOf = (test) => RARITIES.reduce((s, _, i) => { const of = cards.filter((c) => c[2] === i + 1); return s + ODDS[i] / 10000 * of.filter(test).length / of.length; }, 0);
console.log(`a card of a regular pack is ATQ 10 with ${(100 * drawOf((c) => c[0] === 10)).toFixed(2)} %, ATQ 9 or 10 with ${(100 * drawOf((c) => c[0] >= 9)).toFixed(2)} %, ATQ 7 or more with ${(100 * drawOf((c) => c[0] >= 7)).toFixed(1)} %`);

console.log('\ncost (ATQ + DEF)   cards  share   share of pack cards');
for (let cost = 2; cost <= 15; cost++) console.log(pad(cost, 16) + pad(cards.filter((c) => c[0] + c[1] === cost).length, 8) + pct(cards.filter((c) => c[0] + c[1] === cost).length, cards.length) + '  ' + pct(drawOf((c) => c[0] + c[1] === cost), 1));

if (raw.local_collections.length) {
  const held = raw.local_collections.filter((c) => c.cards >= 8);
  console.log(`\nlocal collections (stored reading, ${held.length} players with 8 cards or more): ${held.map((c) => c.cards + ' cards ' + c.pairs + ' pairs').join('; ')}`);
}

const cat = catalogue(FILE, READING, SCALE), rand = rng(77), median = (v) => v.slice().sort((a, b) => a - b)[Math.floor(v.length / 2)], mean = (v) => v.reduce((s, x) => s + x, 0) / v.length;
const tenth = (v) => v.slice().sort((a, b) => a - b)[Math.floor(v.length / 10)];
console.log(`\nmodelled collections: regular packs only, ${DRAWS} draws a size, catalogue of ${cat.cards.length} cards\ndrawn  distinct  pairs (median, lowest tenth)  ATQ 10 cards (mean, none)  ATQ 9-10  ATQ 7+  DEF 1-2 with ATQ 7+   dearest 8 cards (median, lowest tenth)`);
for (const size of [40, 80, 150, 300, 600, 1500]) {
  const lots = Array.from({ length: DRAWS }, () => collection(cat, size, rand));
  const pairs = lots.map((p) => new Set(p.map((c) => c[0] * 100 + c[1])).size), tens = lots.map((p) => p.filter((c) => c[0] === 10).length);
  const top = lots.map((p) => p.map((c) => c[0] + c[1]).sort((a, b) => b - a).slice(0, 8).reduce((s, x) => s + x, 0));
  console.log(`${pad(size)} ${mean(lots.map((p) => p.length)).toFixed(0).padStart(9)} ${pad(median(pairs), 8)} ${pad(tenth(pairs), 6)} ${mean(tens).toFixed(1).padStart(22)} ${pct(tens.filter((t) => t === 0).length, DRAWS)} % ${mean(lots.map((p) => p.filter((c) => c[0] >= 9).length)).toFixed(1).padStart(9)} ${mean(lots.map((p) => p.filter((c) => c[0] >= 7).length)).toFixed(1).padStart(7)} ${mean(lots.map((p) => p.filter((c) => c[0] >= 7 && c[1] <= 2).length)).toFixed(1).padStart(12)} ${pad(median(top), 22)} ${pad(tenth(top), 6)}`);
}
