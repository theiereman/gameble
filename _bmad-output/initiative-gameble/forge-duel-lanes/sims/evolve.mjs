// Search for the best decks under the lanes rules, then ask how many decks share the top.
// node evolve.mjs [generations] [key=value ...]   e.g. node evolve.mjs 30 life=60 defMax=5
import { R, rng, score, randomDeck, mutate, show, shape, nash, duel } from './sim.mjs';

const GENERATIONS = Number(process.argv[2] || 30);
for (const arg of process.argv.slice(3)) { const [k, v] = arg.split('='); R[k] = v === 'true' ? true : v === 'false' ? false : v.includes(',') ? v.split(',').map(Number) : Number(v); }
const rand = rng(Number(process.env.SEED || 11));
const POP = 32, KEEP = 14, PER_PAIR = 12, POLICY = process.env.POLICY || 'reader';

const filled = (cards) => { const d = cards.map((c) => c.slice()); return d; };
const ARCHETYPES = R.defMax === 5 && R.budget === 90 && R.atqMax === 10 && R.costPow === 1 ? {
  canons: filled([[10, 1], [10, 1], [10, 1], [10, 1], [10, 1], [10, 1], [10, 2], [10, 2]]),
  murs: filled([[6, 5], [6, 5], [6, 5], [6, 5], [6, 5], [6, 5], [7, 5], [7, 5]]),
  equilibre: filled([[8, 3], [8, 3], [8, 3], [8, 3], [8, 3], [8, 3], [9, 3], [9, 3]]),
  mixte: filled([[10, 1], [6, 5], [10, 1], [6, 5], [10, 2], [6, 5], [10, 2], [6, 5]]),
  elite: filled([[10, 5], [10, 5], [5, 2], [6, 2], [10, 5], [10, 5], [5, 2], [6, 2]]),
  eliteTard: filled([[5, 2], [6, 2], [5, 2], [6, 2], [10, 5], [10, 5], [10, 5], [10, 5]]),
} : {};

import { faults } from './sim.mjs';
for (const name of Object.keys(ARCHETYPES)) if (faults(ARCHETYPES[name])) delete ARCHETYPES[name];
let pop = Array.from({ length: POP }, () => randomDeck(rand)).concat(Object.values(ARCHETYPES).map(filled));
const fame = [];
const t0 = Date.now();
for (let gen = 1; gen <= GENERATIONS; gen++) {
  const pool = pop.concat(fame.slice(-8));
  const fit = pop.map((deck, i) => { let s = 0, n = 0; pool.forEach((other, j) => { if (i === j) return; s += score(deck, other, PER_PAIR, rand, POLICY); n++; }); return s / n; });
  const order = pop.map((_, i) => i).sort((a, b) => fit[b] - fit[a]);
  const best = order.slice(0, KEEP).map((i) => pop[i]);
  if (gen % 5 === 0 || gen === GENERATIONS) { fame.push(best[0]); console.log(`gen ${gen} (${((Date.now() - t0) / 1000).toFixed(0)} s) best ${fit[order[0]].toFixed(3)}  ${show(best[0])}  ${shape(best[0])}`); }
  if (gen === GENERATIONS) { pop = best; break; }
  pop = best.concat(Array.from({ length: POP - KEEP }, () => mutate(best[Math.floor(rand() * best.length)], rand)));
}

// The field: the search's best decks, its champions over time, and the hand-made archetypes.
const names = [], field = [];
const add = (name, deck) => { if (field.some((d) => show(d) === show(deck))) return; names.push(name); field.push(deck); };
pop.slice(0, 8).forEach((d, i) => add('top' + (i + 1), d));
fame.forEach((d, i) => add('gen' + (i + 1) * 5, d));
Object.entries(ARCHETYPES).forEach(([name, d]) => add(name, d));
const N = Number(process.env.FINAL || 300);
const W = field.map(() => field.map(() => 0.5));
const info = {}; let turns = 0, kos = 0, games = 0;
for (let i = 0; i < field.length; i++) for (let j = i + 1; j < field.length; j++) {
  let s = 0;
  for (let n = 0; n < N; n++) { s += duel(field[i], field[j], POLICY, POLICY, rand, info); turns += info.turn; kos += info.ko ? 1 : 0; games++; }
  W[i][j] = s / N; W[j][i] = 1 - s / N;
}
const mix = nash(W);
const versus = (i) => W[i].reduce((s, w, j) => s + w * mix[j], 0);
console.log(`\nrules budget ${R.budget} energy ${R.energy} life ${R.life} defMul ${R.defMul} maxSame ${R.maxSame} shuffle ${R.shuffle}\nfield of ${field.length} decks, ${N} duels a pair, players: ${POLICY}; KO ${(100 * kos / games).toFixed(0)} %, ${(turns / games).toFixed(2)} turns`);
console.log('deck        share  vs meta  mean   worst  cards (queue order)');
field.map((_, i) => i).sort((a, b) => mix[b] - mix[a] || versus(b) - versus(a)).forEach((i) => {
  const others = W[i].filter((_, j) => j !== i);
  console.log(`${names[i].padEnd(10)} ${(100 * mix[i]).toFixed(0).padStart(4)} %  ${(100 * versus(i)).toFixed(1).padStart(5)}  ${(100 * others.reduce((s, w) => s + w, 0) / others.length).toFixed(1).padStart(5)}  ${(100 * Math.min(...others)).toFixed(0).padStart(4)}   ${show(field[i])}   ${shape(field[i])}   costs ${field[i].map((c) => c[0] + c[1]).sort((x, y) => x - y).join(' ')}`);
});
// does building matter? the search's best deck against decks drawn at random within the same limits
const lot = Array.from({ length: 80 }, () => randomDeck(rand)), best = mix.indexOf(Math.max(...mix));
console.log(`\nbest deck against 80 random legal decks: ${(100 * lot.reduce((t, d) => t + score(field[best], d, 30, rand, POLICY), 0) / lot.length).toFixed(1)} %`);
const arch = Object.keys(ARCHETYPES).filter((n) => names.includes(n));
if (arch.length) {
  console.log('\narchetype against archetype (row wins, %)\n' + ''.padEnd(11) + arch.map((n) => n.slice(0, 9).padStart(10)).join(''));
  arch.forEach((a) => console.log(a.padEnd(11) + arch.map((b) => (a === b ? '—' : (100 * W[names.indexOf(a)][names.indexOf(b)]).toFixed(0)).padStart(10)).join('')));
}
