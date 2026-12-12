// Search for the best decks under the lanes rules, then ask how many decks share the top.
// node evolve.mjs [generations] [key=value ...]   e.g. node evolve.mjs 30 life=60 defMax=5
// With CARDS=catalogue_pairs.json the decks hold only cards that exist (see pool.mjs): everybody searches the catalogue, or with
// OWNED=n,m two sides each search their own collection against the other's decks, which says what the bigger collection wins.
import { R, rng, score, randomDeck, mutate, show, shape, nash, nash2, duel } from './sim.mjs';
import { poolsFromEnv, dealt, swapped, describe } from './pool.mjs';

const GENERATIONS = Number(process.argv[2] || 30);
for (const arg of process.argv.slice(3)) { const [k, v] = arg.split('='); R[k] = v === 'true' ? true : v === 'false' ? false : v.includes(',') ? v.split(',').map(Number) : Number(v); }
const rand = rng(Number(process.env.SEED || 11));
const POP = 32, KEEP = 14, PER_PAIR = 12, POLICY = process.env.POLICY || 'reader';
// the card pools, one a side: none (any pair exists), one (everybody builds from the same cards), two (each side its own collection)
const POOLS = poolsFromEnv(), SIDES = Math.max(1, POOLS.length), foe = (side) => (side + 1) % SIDES;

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
const fresh = (side) => (POOLS.length ? dealt(POOLS[side], rand, randomDeck(rand)) : randomDeck(rand));
const changed = (deck, side) => (POOLS.length ? swapped(deck, POOLS[side], rand) : mutate(deck, rand));
let pops = Array.from({ length: SIDES }, (_, side) => Array.from({ length: POP }, () => fresh(side)));
// the hand-made archetypes start in the search; with a card pool, the nearest deck the pool can field to each of them
const made = pops.map((_, side) => (POOLS.length ? Object.entries(ARCHETYPES).map(([name, deck]) => [name, dealt(POOLS[side], rand, deck)]).filter(([, deck]) => deck) : Object.entries(ARCHETYPES)));
pops = pops.map((pop, side) => pop.concat(made[side].map(([, deck]) => filled(deck))));
const fames = pops.map(() => []);
const t0 = Date.now();
for (let gen = 1; gen <= GENERATIONS; gen++) {
  const fields = pops.map((pop, side) => pop.concat(fames[side].slice(-8)));
  pops = pops.map((pop, side) => {
    const pool = fields[foe(side)];
    const fit = pop.map((deck, i) => { let s = 0, n = 0; pool.forEach((other, j) => { if (SIDES === 1 && i === j) return; s += score(deck, other, PER_PAIR, rand, POLICY); n++; }); return s / n; });
    const order = pop.map((_, i) => i).sort((a, b) => fit[b] - fit[a]);
    const best = order.slice(0, KEEP).map((i) => pop[i]);
    if (gen % 5 === 0 || gen === GENERATIONS) { fames[side].push(best[0]); console.log(`${SIDES === 1 ? '' : 'side ' + (side + 1) + ' '}gen ${gen} (${((Date.now() - t0) / 1000).toFixed(0)} s) best ${fit[order[0]].toFixed(3)}  ${show(best[0])}  ${shape(best[0])}`); }
    if (gen === GENERATIONS) return best;
    return best.concat(Array.from({ length: POP - KEEP }, () => changed(best[Math.floor(rand() * best.length)], side)));
  });
}

// The field: the search's best decks, its champions over time, and the hand-made archetypes.
const sides = pops.map((pop, side) => {
  const names = [], field = [];
  const add = (name, deck) => { if (field.some((d) => show(d) === show(deck))) return; names.push(name); field.push(deck); };
  pop.slice(0, 8).forEach((d, i) => add('top' + (i + 1), d));
  fames[side].forEach((d, i) => add('gen' + (i + 1) * 5, d));
  made[side].forEach(([name, d]) => add(name, d));
  return { names, field };
});
const { names, field } = sides[0], facing = sides[SIDES - 1].field;
const N = Number(process.env.FINAL || 300);
const W = field.map(() => facing.map(() => 0.5));
const info = {}; let turns = 0, kos = 0, games = 0;
for (let i = 0; i < field.length; i++) for (let j = SIDES === 1 ? i + 1 : 0; j < facing.length; j++) {
  let s = 0;
  for (let n = 0; n < N; n++) { s += duel(field[i], facing[j], POLICY, POLICY, rand, info); turns += info.turn; kos += info.ko ? 1 : 0; games++; }
  W[i][j] = s / N; if (SIDES === 1) W[j][i] = 1 - s / N;
}
const game = SIDES === 1 ? null : nash2(W), mix = SIDES === 1 ? nash(W) : game.rowMix;
const views = SIDES === 1 ? [{ mix, faced: mix, wins: W }]
  : [{ mix: game.rowMix, faced: game.colMix, wins: W }, { mix: game.colMix, faced: game.rowMix, wins: facing.map((_, j) => field.map((_, i) => 1 - W[i][j])) }];
console.log(`\nrules budget ${R.budget} energy ${R.energy} life ${R.life} defMul ${R.defMul} maxSame ${R.maxSame} shuffle ${R.shuffle}\nfield of ${field.length} decks, ${N} duels a pair, players: ${POLICY}; KO ${(100 * kos / games).toFixed(0)} %, ${(turns / games).toFixed(2)} turns`);
const tops = views.map((view, side) => {
  const decks = sides[side].field, called = sides[side].names;
  const versus = (i) => view.wins[i].reduce((s, w, j) => s + w * view.faced[j], 0);
  if (POOLS.length) console.log(`\n${SIDES === 1 ? 'everybody' : 'side ' + (side + 1)} builds from ${describe(POOLS[side])}${SIDES === 1 ? '' : `; its mix wins ${(100 * (side ? 1 - game.value : game.value)).toFixed(1)} %`}`);
  console.log('deck        share  vs meta  mean   worst  cards (queue order)');
  const order = decks.map((_, i) => i).sort((a, b) => view.mix[b] - view.mix[a] || versus(b) - versus(a));
  order.forEach((i) => {
    const others = view.wins[i].filter((_, j) => SIDES > 1 || j !== i);
    console.log(`${called[i].padEnd(10)} ${(100 * view.mix[i]).toFixed(0).padStart(4)} %  ${(100 * versus(i)).toFixed(1).padStart(5)}  ${(100 * others.reduce((s, w) => s + w, 0) / others.length).toFixed(1).padStart(5)}  ${(100 * Math.min(...others)).toFixed(0).padStart(4)}   ${show(decks[i])}   ${shape(decks[i])}   costs ${decks[i].map((c) => c[0] + c[1]).sort((x, y) => x - y).join(' ')}`);
  });
  return { top: order.filter((i) => view.mix[i] >= 0.05).map((i) => ({ share: view.mix[i], deck: show(decks[i]), shape: shape(decks[i]) })),
    made: made[side].map(([name, deck]) => { const i = decks.findIndex((d) => show(d) === show(deck)); return { name, deck: show(deck), shape: shape(deck), share: view.mix[i], versus: versus(i) }; }) };
});
if (SIDES === 1) {
  // does building matter? the search's best deck against decks drawn at random within the same limits
  const lot = Array.from({ length: 80 }, () => fresh(0)), best = mix.indexOf(Math.max(...mix));
  console.log(`\nbest deck against 80 random legal decks: ${(100 * lot.reduce((t, d) => t + score(field[best], d, 30, rand, POLICY), 0) / lot.length).toFixed(1)} %`);
}
const arch = SIDES === 1 ? Object.keys(ARCHETYPES).filter((n) => names.includes(n)) : [];
if (arch.length) {
  console.log('\narchetype against archetype (row wins, %)\n' + ''.padEnd(11) + arch.map((n) => n.slice(0, 9).padStart(10)).join(''));
  arch.forEach((a) => console.log(a.padEnd(11) + arch.map((b) => (a === b ? '—' : (100 * W[names.indexOf(a)][names.indexOf(b)]).toFixed(0)).padStart(10)).join('')));
}
if (process.env.JSON_RESULT) console.log('RESULT ' + JSON.stringify({ ko: kos / games, turns: turns / games, games, value: game ? game.value : 0.5, pools: POOLS.map(describe), tops }));
