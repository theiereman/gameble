// self-check of the shooting rules: probabilities sum to 1, duels end, and the base rules match the real engine's formulas
import assert from 'node:assert';
import { S, start, actions, outcomes, duel, chance, damage } from './shoot.mjs';
import { rng, randomDeck } from './sim.mjs';
const rand = rng(3);
assert.equal(chance([10, 1], [3, 5], false), 10 / 15);
for (const v of [{}, { split: true }, { tokens: 2 }, { split: true, tokens: 2, killDmg: 0.5 }, { cover: true }, { block: true }, { graze: 1 }, { split: true, wgraze: 1 }, { split: true, sure: true }]) {
  Object.assign(S, { split: false, tokens: 0, killDmg: 0, cover: false, block: false, graze: 0, wgraze: 0, sure: false }, v);
  for (let n = 0; n < 200; n++) {
    const a = randomDeck(rand), b = randomDeck(rand), st = start(a, b, 0);
    for (const act of actions(st)) { const outs = outcomes(st, act); assert.ok(Math.abs(outs.reduce((s, o) => s + o[0], 0) - 1) < 1e-9); }
    const info = {}; const r = duel(a, b, 'greedy', 'random', rand, info);
    assert.ok([0, 0.5, 1].includes(r)); assert.ok(info.shots <= 16 && info.shots >= 1);
  }
}
const st = start([[10, 1], [6, 5], [2, 2], [3, 3], [1, 1]], [[4, 5], [9, 2], [7, 3], [5, 5]], 0);
Object.assign(S, { split: false, tokens: 0, cover: false, block: false, graze: 0, wgraze: 0, sure: false });
const [hit, miss] = outcomes(st, [st.r[0][0], st.r[1][1], false]);
assert.equal(hit[1].life[1], 21 - 8); assert.equal(hit[1].r[1].length, 3); assert.equal(miss[1].life[0], 22 - 8); assert.equal(miss[1].r[0].length, 4);
console.log('ok: shooting rules hold');
