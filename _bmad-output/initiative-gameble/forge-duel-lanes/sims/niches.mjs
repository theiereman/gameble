// Can different deck styles compete? A style is a share of the budget put in DEF. Each style evolves its best deck
// against all the others, then the champions meet. node niches.mjs [generations] [key=value ...]
// With CARDS=catalogue_pairs.json the decks hold only cards that exist (see pool.mjs): everybody builds from the catalogue, or with
// OWNED=n each of two sides builds from its own collection of n cards drawn from packs (OWNED=n,m: two sizes; COPIES=any: a pair held
// can be fielded any number of times). A style is then a DEF total within 2 of its own, spending what the cards allow.
import { R, rng, score, show, nash, nash2, duel, faults, repaired } from './sim.mjs';
import { poolsFromEnv, dealt, swapped, describe } from './pool.mjs';

const GENERATIONS = Number(process.argv[2] || 30);
const shoot = process.env.GAME === 'shoot' ? await import('./shoot.mjs') : null; // the shooting duel instead of the lanes; its variants are passed as s.key=value
for (const arg of process.argv.slice(3).filter((x) => x.startsWith('s.'))) { const [k, v] = arg.slice(2).split('='); shoot.S[k] = v === 'true' ? true : Number(v); }
for (const arg of process.argv.slice(3).filter((x) => !x.startsWith('s.'))) { const [k, v] = arg.split('='); R[k] = v === 'true' ? true : v === 'false' ? false : v.includes(',') ? v.split(',').map(Number) : Number(v); }
const rand = rng(Number(process.env.SEED || 5));
// a style is the share of the budget put in DEF; the same seven shares whatever the budget
const SHARES = [0.11, 0.17, 0.22, 0.28, 0.33, 0.39, 0.44];
const STYLES = process.env.STYLES ? process.env.STYLES.split(',').map(Number) : [...new Set(SHARES.map((f) => Math.min(8 * R.defMax, Math.max(8, Math.round(R.budget * f)))))].filter((d) => R.budget - R.defCost * d <= 8 * R.atqMax && R.budget - R.defCost * d >= 8);
const PER_STYLE = 6, KEEP = 3, PER_PAIR = 8, LINE = 0.05;
// the card pools, one a side: none (any pair exists), one (everybody builds from the same cards), two (each side its own collection)
const POOLS = shoot ? [] : poolsFromEnv(), SIDES = Math.max(1, POOLS.length), foe = (side) => (side + 1) % SIDES;

function spread(total, max) {
  const v = new Array(8).fill(1);
  for (let left = total - 8; left > 0;) { const i = Math.floor(rand() * 8); if (v[i] < max) { v[i]++; left--; } }
  return v;
}
function born(def, side) {
  const a = spread(R.budget - R.defCost * def, R.atqMax), d = spread(def, R.defMax), deck = repaired(a.map((x, i) => [x, d[i]]), rand);
  return POOLS.length ? dealt(POOLS[side], rand, deck, def) : deck;
}
function mutate(deck, def, side) {
  if (POOLS.length) return swapped(deck, POOLS[side], rand, def);
  const d = deck.map((c) => c.slice());
  if (rand() < 0.25) { const i = Math.floor(rand() * 8), j = Math.floor(rand() * 8); [d[i], d[j]] = [d[j], d[i]]; return d; }
  for (let m = 1 + Math.floor(rand() * 2); m > 0; m--) for (let guard = 0; guard < 60; guard++) {
    const i = Math.floor(rand() * 8), j = Math.floor(rand() * 8), k = rand() < 0.5 ? 0 : 1;
    if (i === j || d[i][k] + 1 > (k ? R.defMax : R.atqMax) || d[j][k] - 1 < 1) continue;
    d[i][k]++; d[j][k]--;
    if (faults(d)) { d[i][k]--; d[j][k]++; continue; }
    break;
  }
  return d;
}

const styles = Array.from({ length: SIDES }, (_, side) => STYLES.filter((def) => born(def, side))); // a style no legal deck can have is left out
if (styles.some((of) => !of.length)) { console.log('a side cannot field a deck'); process.exit(1); }
let pops = styles.map((of, side) => of.map((def) => Array.from({ length: PER_STYLE }, () => born(def, side))));
const t0 = Date.now();
for (let gen = 1; gen <= GENERATIONS; gen++) {
  const fields = pops.map((pop) => pop.flat());
  pops = pops.map((pop, side) => pop.map((decks, at) => {
    const fit = decks.map((deck) => { let s = 0, n = 0; for (const other of fields[foe(side)]) { if (other === deck) continue; s += (shoot ? shoot.score : score)(deck, other, PER_PAIR, rand); n++; } return s / n; });
    const best = decks.map((_, i) => i).sort((a, b) => fit[b] - fit[a]).slice(0, KEEP).map((i) => decks[i]);
    return gen === GENERATIONS ? best : best.concat(Array.from({ length: PER_STYLE - KEEP }, () => mutate(best[Math.floor(rand() * KEEP)], styles[side][at], side)));
  }));
}
const champs = pops.map((pop) => pop.map((decks) => decks[0])), ours = champs[0], theirs = champs[SIDES - 1];
const N = Number(process.env.FINAL || 500), info = {};
let turns = 0, kos = 0, games = 0, draws = 0;
const W = ours.map(() => theirs.map(() => 0.5));
for (let i = 0; i < ours.length; i++) for (let j = SIDES === 1 ? i + 1 : 0; j < theirs.length; j++) {
  let s = 0;
  for (let n = 0; n < N; n++) { const r = shoot ? shoot.duel(ours[i], theirs[j], 'planner', 'planner', rand, info) : duel(ours[i], theirs[j], 'reader', 'reader', rand, info); if (shoot) info.turn = info.shots; s += r; turns += info.turn; kos += info.ko ? 1 : 0; draws += r === 0.5 ? 1 : 0; games++; }
  W[i][j] = s / N; if (SIDES === 1) W[j][i] = 1 - s / N;
}
// each side as it sees the meeting: its mix, the mix it faces, its win rates, and the win rate its mix earns
const game = SIDES === 1 ? null : nash2(W), mix = SIDES === 1 ? nash(W) : null;
const views = SIDES === 1 ? [{ mix, faced: mix, wins: W, par: 0.5 }]
  : [{ mix: game.rowMix, faced: game.colMix, wins: W, par: game.value }, { mix: game.colMix, faced: game.rowMix, wins: theirs.map((_, j) => ours.map((_, i) => 1 - W[i][j])), par: 1 - game.value }];
for (const view of views) {
  view.versus = view.wins.map((row) => row.reduce((s, w, j) => s + w * view.faced[j], 0));
  view.near = view.versus.map((v) => v >= (SIDES === 1 ? 0.45 : view.par - LINE));
}
if (shoot) console.log(`SHOOTING DUEL ${JSON.stringify(shoot.S)}`);
console.log(`rules budget ${R.budget} energy ${R.energy} life ${R.life} defMul ${R.defMul} maxSame ${R.maxSame} samePair ${R.samePair} shuffle ${R.shuffle}`);
console.log(`${((Date.now() - t0) / 1000).toFixed(0)} s; KO ${(100 * kos / games).toFixed(0)} %, ${(turns / games).toFixed(2)} turns, draws ${(100 * draws / games).toFixed(0)} %`);
const spent = (deck) => `${deck.reduce((s, c) => s + c[0], 0)}+${deck.reduce((s, c) => s + c[1], 0)}`;
views.forEach((view, side) => {
  const mine = styles[side], faced = styles[foe(side)], label = (d) => String(R.budget - R.defCost * d).padStart(4);
  if (POOLS.length) console.log(`\n${SIDES === 1 ? 'everybody' : 'side ' + (side + 1)} builds from ${describe(POOLS[side])}${SIDES === 1 ? '' : `; its mix wins ${(100 * view.par).toFixed(1)} %`}`);
  console.log(`STYLES IN THE META (${SIDES === 1 ? '45 % or more against it' : 'within 5 points of what the mix wins'}): ${view.near.filter(Boolean).length} of ${mine.length}; shares ${view.mix.map((m) => Math.round(100 * m)).join(' / ')}`);
  console.log('style         share  vs meta   ' + faced.map(label).join('') + '   champion');
  mine.forEach((def, i) => console.log(`ATQ ${String(R.budget - R.defCost * def).padStart(2)} DEF ${String(def).padStart(2)} ${(100 * view.mix[i]).toFixed(0).padStart(4)} %   ${(100 * view.versus[i]).toFixed(1).padStart(5)}   ${view.wins[i].map((w, j) => (SIDES === 1 && i === j ? '  —' : (100 * w).toFixed(0).padStart(3)).padStart(4)).join('')}   ${show(champs[side][i])}${POOLS.length ? '   spends ' + spent(champs[side][i]) : ''}`));
});
if (process.env.JSON_RESULT) {
  // the most one-sided meeting of two champions, as the share the favourite wins: among all of them, then among the styles in the meta
  const sided = (keep) => { let top = 0.5; W.forEach((row, i) => row.forEach((w, j) => { if ((SIDES === 1 && i === j) || !keep(i, j)) return; top = Math.max(top, w, 1 - w); })); return top; };
  const last = views[SIDES - 1];
  console.log('RESULT ' + JSON.stringify({ ko: kos / games, turns: turns / games, draws: draws / games, games, onesided: sided(() => true), onesidedNear: sided((i, j) => views[0].near[i] && last.near[j]),
    sides: views.map((view, side) => ({ near: view.near.filter(Boolean).length, fielded: styles[side].length, styles: styles[side], par: view.par, mix: view.mix, versus: view.versus, pool: POOLS.length ? describe(POOLS[side]) : null, champions: champs[side].map((d) => show(d)) })) }));
}
