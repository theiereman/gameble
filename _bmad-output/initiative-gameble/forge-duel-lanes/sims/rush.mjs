// Does an all-attack deck that always shoots first and never thinks win every time? node rush.mjs [key=value ...]
// The rusher shoots first, its strongest card on the weakest shield (wounding the player when the rules let it choose); the other side plans.
import { S, start, step, POLICIES } from './shoot.mjs';
import { rng } from './sim.mjs';
for (const arg of process.argv.slice(2)) { const [k, v] = arg.split('='); S[k] = v === 'true' ? true : Number(v); }
const rand = rng(21), N = Number(process.env.N || 300);
const rush = [[10, 1], [10, 1], [10, 1], [10, 1], [10, 1], [10, 1], [10, 2], [10, 2]];
const foes = { 'same all-attack deck': rush, 'walls 6/5 and 7/5': [[6, 5], [6, 5], [6, 5], [6, 5], [6, 5], [6, 5], [7, 5], [7, 5]],
  'game-made "cults"': [[8, 5], [8, 5], [6, 5], [10, 5], [4, 5], [9, 5], [2, 5], [3, 5]], 'game-made "balanced"': [[8, 5], [8, 5], [6, 5], [10, 5], [7, 4], [10, 4], [3, 3], [5, 2]],
  'flat 8/3': [[8, 3], [8, 3], [8, 3], [8, 3], [8, 3], [8, 3], [9, 3], [9, 3]] };
const tag = ['split', 'wgraze', 'sure', 'graze'].filter((k) => S[k]).map((k) => `${k}=${S[k]}`).join(' ') || 'current rules';
for (const [name, deck] of Object.entries(foes)) {
  let wins = 0, shots = 0;
  for (let n = 0; n < N; n++) {
    let st = start(rush, deck, 0), k = 0;
    while (!st.over) { st = step(st, POLICIES[st.decider === 0 ? 'lowdef' : 'planner'](st, st.decider, rand), rand); k++; }
    wins += st.win === 0 ? 1 : st.win === 0.5 ? 0.5 : 0; shots += k;
  }
  console.log(`${tag.padEnd(22)} all-attack shooting first beats ${name.padEnd(22)} ${(100 * wins / N).toFixed(0).padStart(3)} %   (${(shots / N).toFixed(1)} shots)`);
}
