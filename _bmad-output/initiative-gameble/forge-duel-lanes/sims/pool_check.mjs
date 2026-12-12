// self-check: every deck built from a card pool or changed within it is legal: 8 different games of the pool, within the budget, in its style
import assert from 'node:assert';
import { R, rng, randomDeck, cost } from './sim.mjs';
import { catalogue, collection, anyCopies, dealt, swapped, STYLE_WIDTH } from './pool.mjs';
const FILE = new URL('./catalogue_pairs.json', import.meta.url).pathname, rand = rng(1), cat = catalogue(FILE, 'derived', 25);
Object.assign(R, { shuffle: true });
let built = 0, refused = 0;
for (const size of [40, 80, 150, 300]) for (let n = 0; n < 12; n++) {
  const own = collection(cat, size, rand), pool = n % 2 ? anyCopies(own) : own, games = new Set(pool.map((c) => c[2]));
  assert.equal(games.size, pool.length);
  for (const def of [null, 10, 15, 20, 25, 30, 35, 40]) {
    let deck = dealt(pool, rand, randomDeck(rand), def);
    if (!deck) { refused++; continue; }
    for (let step = 0; step < 15; step++) {
      assert.equal(deck.length, 8);
      assert.equal(new Set(deck.map((c) => c[2])).size, 8);
      assert.ok(deck.every((c) => games.has(c[2])));
      assert.ok(cost(deck) <= R.budget);
      if (def != null) assert.ok(Math.abs(deck.reduce((s, c) => s + c[1], 0) - def) <= STYLE_WIDTH);
      deck = swapped(deck, pool, rand, def); built++;
    }
  }
}
const every = anyCopies(cat.all), wanted = randomDeck(rand);
assert.deepEqual(dealt(every, rand, wanted).map((c) => c.slice(0, 2)), wanted); // with every pair on hand the wanted deck is dealt as it is
console.log(`ok: ${built} decks built from card pools stay legal (${refused} styles a small collection cannot field)`);
