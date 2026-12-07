// Can different deck styles compete? A style is a share of the budget put in DEF. Each style evolves its best deck
// against all the others, then the champions meet. node niches.mjs [generations] [key=value ...]
import { R, rng, score, show, nash, duel, faults, repaired } from './sim.mjs';

const GENERATIONS = Number(process.argv[2] || 30);
const shoot = process.env.GAME === 'shoot' ? await import('./shoot.mjs') : null; // the shooting duel instead of the lanes; its variants are passed as s.key=value
for (const arg of process.argv.slice(3).filter((x) => x.startsWith('s.'))) { const [k, v] = arg.slice(2).split('='); shoot.S[k] = v === 'true' ? true : Number(v); }
for (const arg of process.argv.slice(3).filter((x) => !x.startsWith('s.'))) { const [k, v] = arg.split('='); R[k] = v === 'true' ? true : v === 'false' ? false : v.includes(',') ? v.split(',').map(Number) : Number(v); }
const rand = rng(Number(process.env.SEED || 5));
// a style is the share of the budget put in DEF; the same seven shares whatever the budget
const SHARES = [0.11, 0.17, 0.22, 0.28, 0.33, 0.39, 0.44];
let STYLES = process.env.STYLES ? process.env.STYLES.split(',').map(Number) : [...new Set(SHARES.map((f) => Math.min(8 * R.defMax, Math.max(8, Math.round(R.budget * f)))))].filter((d) => R.budget - R.defCost * d <= 8 * R.atqMax && R.budget - R.defCost * d >= 8);
const PER_STYLE = 6, KEEP = 3, PER_PAIR = 8;

function spread(total, max) {
  const v = new Array(8).fill(1);
  for (let left = total - 8; left > 0;) { const i = Math.floor(rand() * 8); if (v[i] < max) { v[i]++; left--; } }
  return v;
}
function born(def) { const a = spread(R.budget - R.defCost * def, R.atqMax), d = spread(def, R.defMax); return repaired(a.map((x, i) => [x, d[i]]), rand); }
function mutate(deck) {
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

STYLES = STYLES.filter((def) => born(def)); // a style no legal deck can have is left out
let pop = STYLES.map((def) => Array.from({ length: PER_STYLE }, () => born(def)));
const t0 = Date.now();
for (let gen = 1; gen <= GENERATIONS; gen++) {
  const all = pop.flat();
  pop = pop.map((decks) => {
    const fit = decks.map((deck) => { let s = 0, n = 0; for (const other of all) { if (other === deck) continue; s += (shoot ? shoot.score : score)(deck, other, PER_PAIR, rand); n++; } return s / n; });
    const best = decks.map((_, i) => i).sort((a, b) => fit[b] - fit[a]).slice(0, KEEP).map((i) => decks[i]);
    return gen === GENERATIONS ? best : best.concat(Array.from({ length: PER_STYLE - KEEP }, () => mutate(best[Math.floor(rand() * KEEP)])));
  });
}
const champs = pop.map((decks) => decks[0]);
const N = Number(process.env.FINAL || 500), info = {};
let turns = 0, kos = 0, games = 0, draws = 0;
const W = champs.map(() => champs.map(() => 0.5));
for (let i = 0; i < champs.length; i++) for (let j = i + 1; j < champs.length; j++) {
  let s = 0;
  for (let n = 0; n < N; n++) { const r = shoot ? shoot.duel(champs[i], champs[j], 'planner', 'planner', rand, info) : duel(champs[i], champs[j], 'reader', 'reader', rand, info); if (shoot) info.turn = info.shots; s += r; turns += info.turn; kos += info.ko ? 1 : 0; draws += r === 0.5 ? 1 : 0; games++; }
  W[i][j] = s / N; W[j][i] = 1 - s / N;
}
const mix = nash(W), versus = (i) => W[i].reduce((s, w, j) => s + w * mix[j], 0);
const near = STYLES.filter((_, i) => versus(i) >= 0.45).length;
if (shoot) console.log(`SHOOTING DUEL ${JSON.stringify(shoot.S)}`);
console.log(`rules budget ${R.budget} energy ${R.energy} life ${R.life} defMul ${R.defMul} maxSame ${R.maxSame} samePair ${R.samePair} shuffle ${R.shuffle}`);
console.log(`${((Date.now() - t0) / 1000).toFixed(0)} s; KO ${(100 * kos / games).toFixed(0)} %, ${(turns / games).toFixed(2)} turns, draws ${(100 * draws / games).toFixed(0)} %`);
console.log(`STYLES IN THE META (45 % or more against it): ${near} of ${STYLES.length}; shares ${mix.map((m) => Math.round(100 * m)).join(' / ')}`);
console.log('style         share  vs meta   ' + STYLES.map((d) => String(R.budget - R.defCost * d).padStart(4)).join('') + '   champion');
STYLES.forEach((def, i) => console.log(`ATQ ${String(R.budget - R.defCost * def).padStart(2)} DEF ${String(def).padStart(2)} ${(100 * mix[i]).toFixed(0).padStart(4)} %   ${(100 * versus(i)).toFixed(1).padStart(5)}   ${W[i].map((w, j) => (i === j ? '  —' : (100 * w).toFixed(0).padStart(3)).padStart(4)).join('')}   ${show(champs[i])}`));
