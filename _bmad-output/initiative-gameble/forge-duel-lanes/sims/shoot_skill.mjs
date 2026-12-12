// How much do choices weigh in the shooting duel and its variants? node shoot_skill.mjs [key=value ...]
import { S, duel } from './shoot.mjs';
import { R, rng, randomDeck } from './sim.mjs';
// r.key=value sets a deck-building rule, key=value a duel rule
for (const arg of process.argv.slice(2).filter((x) => x.startsWith('r.'))) { const [k, v] = arg.slice(2).split('='); R[k] = Number(v); }
for (const arg of process.argv.slice(2).filter((x) => !x.startsWith('r.'))) { const [k, v] = arg.split('='); S[k] = v === 'true' ? true : v === 'false' ? false : v.includes(',') ? v.split(',').map(Number) : Number(v); }
const rand = rng(7), N = Number(process.env.N || 1500);
// game-made order: shields first
const decks = Array.from({ length: 80 }, () => randomDeck(rand).sort((a, b) => b[1] - a[1] || a[0] - b[0]));
const pick = () => decks[Math.floor(rand() * decks.length)];
function rate(a, b, n) { let s = 0; for (let i = 0; i < n; i++) s += duel(pick(), pick(), a, b, rand); return (100 * s / n).toFixed(1); }
const info = {}; let shots = 0, ko = 0, first = 0, choices = 0, off = 0, wounds = 0, aimed = 0; const M = N / 3;
for (let i = 0; i < M; i++) { duel(pick(), pick(), 'planner', 'planner', rand, info); shots += info.shots; ko += info.ko ? 1 : 0; first += info.first; choices += info.choices; off += info.off; wounds += info.wounds; aimed += info.aimed; }
// same decks, same players, replayed: how often does the less likely side win?
let flips = 0; const PAIRS = 150, REPLAYS = 30;
for (let i = 0; i < PAIRS; i++) { const a = pick(), b = pick(); let w = 0; for (let k = 0; k < REPLAYS; k++) w += duel(a, b, 'greedy', 'greedy', rand); flips += Math.min(w, REPLAYS - w) / REPLAYS; }
const tag = Object.entries(S).filter(([k, v]) => !['hand', 'front', 'w', 'rollouts', 'aim', 'tokVal'].includes(k) && v !== false && v !== 0 && !(k === 'riposte' && v === 1)).map(([k, v]) => `${k}=${v}`).join(' ');
console.log(`${tag} | deck budget ${R.budget}, a DEF point costs ${R.defCost}
  one-step beats random ${rate('greedy', 'random', N)} | lowest-DEF beats random ${rate('lowdef', 'random', N)} | one-step beats lowest-DEF ${rate('greedy', 'lowdef', N)}
  planner beats lowest-DEF ${rate('planner', 'lowdef', M)} | planner beats one-step ${rate('planner', 'greedy', M)}
  planners: ${(100 * off / choices).toFixed(0)} % of aimed shots are NOT at the lowest DEF | KO ${(100 * ko / M).toFixed(0)} % | ${(shots / M).toFixed(1)} shots | first shooter ${(100 * first / M).toFixed(1)} %${S.split ? ` | wounding shots ${(100 * wounds / aimed).toFixed(0)} %` : ''}
  same decks replayed: the less likely side wins ${(100 * flips / PAIRS).toFixed(0)} %`);
