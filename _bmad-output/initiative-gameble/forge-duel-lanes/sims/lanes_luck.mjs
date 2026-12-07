// lanes: same decks, same players, replayed: how often does the less likely side win? node lanes_luck.mjs [key=value ...]
import { R, rng, randomDeck, duel } from './sim.mjs';
for (const arg of process.argv.slice(2)) { const [k, v] = arg.split('='); R[k] = v === 'true' ? true : v.includes(',') ? v.split(',').map(Number) : Number(v); }
const rand = rng(7), decks = Array.from({ length: 80 }, () => randomDeck(rand)), pick = () => decks[Math.floor(rand() * 80)];
for (const pol of ['greedy', 'reader']) {
  let flips = 0; const PAIRS = 150, REPLAYS = 30;
  for (let i = 0; i < PAIRS; i++) { const a = pick(), b = pick(); let w = 0; for (let k = 0; k < REPLAYS; k++) w += duel(a, b, pol, pol, rand); flips += Math.min(w, REPLAYS - w) / REPLAYS; }
  console.log(`lanes shuffle=${R.shuffle} energy=${R.energy} ${pol}: the less likely side wins ${(100 * flips / PAIRS).toFixed(0)} %`);
}
