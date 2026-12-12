// self-check: every deck the searches build or mutate obeys the limits
import assert from 'node:assert';
import { R, rng, randomDeck, mutate, faults, cost } from './sim.mjs';
const rand = rng(1);
for (const [maxSame, samePair, budget] of [[0, 0, 90], [2, 0, 90], [0, 1, 90], [2, 0, 64], [1, 0, 72]]) {
  Object.assign(R, { maxSame, samePair, budget });
  for (let n = 0; n < 300; n++) { let d = randomDeck(rand); for (let m = 0; m < 20; m++) { d = mutate(d, rand); assert.equal(faults(d), 0); assert.ok(cost(d) <= budget); if (maxSame) for (let a = 1; a <= 10; a++) assert.ok(d.filter((c) => c[0] === a).length <= maxSame); } }
}
console.log('ok: built and mutated decks stay legal');
