// The same deck on both sides, two planners: how often does the first shooter win? node mirror.mjs [key=value ...]
import { S, start, step, POLICIES } from './shoot.mjs';
import { rng } from './sim.mjs';
for (const arg of process.argv.slice(2)) { const [k, v] = arg.split('='); S[k] = v === 'true' ? true : v.includes(',') ? v.split(',').map(Number) : Number(v); }
const rand = rng(4), N = Number(process.env.N || 400);
const decks = { 'all attack 10/1 (today)': [[10, 1], [10, 1], [10, 1], [10, 1], [10, 1], [10, 1], [10, 2], [10, 2]],
  'all attack 10/2 (DEF at 2 points)': [[10, 2], [10, 3], [10, 5], [10, 2], [10, 2], [10, 2], [10, 2], [10, 2]],
  'mixed': [[10, 3], [8, 5], [10, 4], [5, 3], [8, 3], [10, 4], [9, 2], [10, 1]], 'walls': [[6, 5], [6, 5], [6, 5], [6, 5], [6, 5], [6, 5], [7, 5], [7, 5]] };
for (const [name, deck] of Object.entries(decks)) {
  let wins = 0;
  for (let n = 0; n < N; n++) { let st = start(deck, deck, 0); while (!st.over) st = step(st, POLICIES.planner(st, st.decider, rand), rand); wins += st.win === 0 ? 1 : st.win === 0.5 ? 0.5 : 0; }
  console.log(`life ${S.life} ${S.split ? 'split ' : ''}| ${name.padEnd(34)} first shooter wins ${(100 * wins / N).toFixed(0)} %`);
}
