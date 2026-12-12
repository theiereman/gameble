// Does play still decide, deck against the same deck? node skill.mjs [key=value ...]
import { R, rng, randomDeck, duel } from './sim.mjs';
for (const arg of process.argv.slice(2)) { const [k, v] = arg.split('='); R[k] = v === 'true' ? true : v === 'false' ? false : v.includes(',') ? v.split(',').map(Number) : Number(v); }
const rand = rng(9), decks = Array.from({ length: 60 }, () => randomDeck(rand)), N = 3000, info = {};
const rate = (a, b) => { let s = 0, ko = 0, t = 0; for (let i = 0; i < N; i++) { const d = decks[i % 60]; s += duel(d, d, a, b, rand, info); ko += info.ko ? 1 : 0; t += info.turn; } return `${a} beats ${b} ${(100 * s / N).toFixed(1)} % (KO ${(100 * ko / N).toFixed(0)} %, ${(t / N).toFixed(2)} turns)`; };
console.log(JSON.stringify({ energy: R.energy, shuffle: R.shuffle, defMul: R.defMul, life: R.life }));
console.log(' ', rate('greedy', 'random')); console.log(' ', rate('reader', 'random')); console.log(' ', rate('reader', 'greedy'));
