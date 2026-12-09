// One dear card or three cheap ones a turn: does allowing 3 cards a turn, with a budget that fits three cheap cards, make it a real choice?
//   node spread.mjs [generations, 40] [seeds a rule, 3] [sizes]     (about a minute and a half on 8 processes)
// With `sizes`, a deck holds 8 to 12 cards within the same budget of 95, and the bands are the deck's size: eight dear cards against
// twelve cheap ones, so that cheap cards no longer leave the deck's budget unspent.
// Rules compared, all under the beta's price (a card costs ATQ + 1, 2, 4, 5 or 6 for DEF 1 to 5), deck 95, wear and score:
//   2 a turn, 23      the beta: 23, 23, 24, 24 a turn, 1 or 2 cards;
//   3 a turn, 23      the same budgets, up to 3 cards;
//   3 a turn, 28/33   up to 3 cards, every turn's budget 5 or 10 higher, which is the same as cheaper cards.
// For each rule, decks are sorted by how many cheap cards (costing 8 or less) they hold: none, 1-2, 3-4, 5-6, 7-8. Ten decks a band
// evolve together, each playing decks of every band; the best of each band then plays the four others 400 times.
// Cards: every ATQ/DEF pair eight times, which is what a large collection holds. Both sides plan like the mockup's bot over every set of
// cards they may play (this turn's strike, plus what the cards will deal the turns left).
import { readFileSync } from 'node:fs';
import { fork } from 'node:child_process';

const SIZES = (process.env.SPREAD_SIZES || process.argv[4]) === 'sizes';
const HERE = new URL('.', import.meta.url).pathname, GENS = Number(process.env.SPREAD_GENS || process.argv[2] || 40), SEEDS = Number(process.argv[3] || 3);
const PRICE = [1, 2, 4, 5, 6], BUDGET = 95, CHEAP = 8;
const RULES = {
  '2 a turn, 23': { most: 2, energy: [23, 23, 24, 24] },
  '3 a turn, 23': { most: 3, energy: [23, 23, 24, 24] },
  '3 a turn, 28': { most: 3, energy: [28, 28, 29, 29] },
  '3 a turn, 33': { most: 3, energy: [33, 33, 34, 34] },
};
const BANDS = SIZES ? [[8, 8], [9, 9], [10, 10], [11, 11], [12, 12]] : [[0, 0], [1, 2], [3, 4], [5, 6], [7, 8]];
const NAMES = SIZES ? ['8', '9', '10', '11', '12'] : ['none', '1-2', '3-4', '5-6', '7-8'];
const pick = (n) => Math.floor(Math.random() * n), sum = (list, f) => list.reduce((s, x) => s + f(x), 0);

function work({ name }) {
  const rule = RULES[name];
  const src = readFileSync(HERE + 'Main.dc.html', 'utf8').split(/<script type="text\/x-dc"[^>]*>/)[1].split('</script>')[0];
  const Base = new Function('DCLogic', src + '\nreturn Component;')(class { forceUpdate() {} });
  const cat = {};
  for (const side of 'mt') for (let a = 1; a <= 10; a++) for (let d = 1; d <= 5; d++) for (let k = 0; k < 8; k++) { const id = side + a + '/' + d + '#' + k; cat[id] = { id, title: id, atq: a, def: 2 * d, cost: a + PRICE[d - 1] }; }
  let on = false;
  class Sim extends Base {
    rules() { return on ? { life: 60, energy: rule.energy, defMul: 2, shuffle: true, wear: true, score: true } : super.rules(); }
    catalogue() { return on ? cat : super.catalogue(); }
  }
  const sim = new Sim(); sim.props = { layout: 'desktop' }; sim.mode = 'wear'; on = true;
  const pool = []; for (let a = 1; a <= 10; a++) for (let d = 1; d <= 5; d++) for (let k = 0; k < 8; k++) pool.push([a, d]);
  const cost = (c) => c[0] + PRICE[c[1] - 1], cheap = (deck) => deck.filter((c) => cost(c) <= CHEAP).length;
  const cards = (idx) => idx.map((i) => pool[i]);
  const count = (deck) => (SIZES ? deck.length : cheap(deck));
  const inBand = (idx, [from, to]) => { const deck = cards(idx), n = count(deck); return sum(deck, cost) <= BUDGET && n >= from && n <= to; };
  // a deck of the band, as dear as the climb reaches under the budget
  const start = (band) => {
    const miss = (idx) => { const deck = cards(idx), n = count(deck), c = sum(deck, cost); return 10 * (Math.max(0, band[0] - n) + Math.max(0, n - band[1]) + Math.max(0, c - BUDGET)) + Math.max(0, BUDGET - 2 - c); };
    const idx = []; while (idx.length < (SIZES ? band[0] : 8)) { const i = pick(pool.length); if (!idx.includes(i)) idx.push(i); }
    let p = miss(idx);
    for (let step = 0; step < 1500 && p > 0; step++) { const at = pick(idx.length), to = pick(pool.length); if (idx.includes(to)) continue; const old = idx[at]; idx[at] = to; const q = miss(idx); if (q <= p) p = q; else idx[at] = old; }
    return inBand(idx, band) ? idx : null;
  };
  const child = (idx, band) => {
    for (let tries = 0; tries < 200; tries++) {
      const next = idx.slice(), moves = Math.random() < 0.4 ? 2 : 1;
      for (let m = 0; m < moves; m++) { const to = pick(pool.length); if (!next.includes(to)) next[pick(next.length)] = to; }
      if (inBand(next, band) && next.some((x, i) => x !== idx[i])) return next;
    }
    return idx.slice();
  };
  const ids = (deck, side) => { const seen = {}; return deck.map((c) => { const k = c[0] + '/' + c[1]; seen[k] = (seen[k] || 0) + 1; return side + k + '#' + (seen[k] - 1); }); };
  const other = (s) => (s === 'mine' ? 'theirs' : 'mine');

  const plan = (side) => {
    const g = sim.g, hand = g[side].hand, left = sim.TURNS - g.turn, most = Math.min(rule.most, hand.length), budget = rule.energy[g.turn - 1];
    const base = sim.board(false), sets = [];
    for (let k = 1; k <= most; k++) {
      const grow = (from, chosen) => { if (chosen.length === k) { if (sum(chosen, (id) => cat[id].cost) <= budget) sets.push(chosen); return; } for (let i = from; i < hand.length; i++) grow(i + 1, chosen.concat(hand[i])); };
      grow(0, []);
    }
    let best = { worth: -Infinity, plan: [] };
    for (const set of sets) for (let code = 0; code < 3 ** set.length; code++) {
      const where = set.map((_, n) => Math.floor(code / 3 ** n) % 3);
      if ([0, 1, 2].some((l) => g[side].lanes[l].length + where.filter((x) => x === l).length > 3)) continue;
      const mine = base[side].map((x) => ({ ...x })), theirs = base[other(side)];
      set.forEach((id, n) => { mine[where[n]].a += cat[id].atq; mine[where[n]].d += sim.defOf(id); });
      const dealt = [0, 1, 2].reduce((s, l) => s + Math.max(0, mine[l].a - theirs[l].d) - Math.max(0, theirs[l].a - mine[l].d), 0);
      const worth = dealt * (1 + 0.7 * left) + Math.random() * 1.5;
      if (worth > best.worth) best = { worth, plan: set.map((id, n) => ({ id, lane: where[n] })) };
    }
    return best.plan;
  };
  const seen = { turns: 0, three: 0, placed: 0, duels: 0 };
  const play = (mineDeck, theirsDeck) => {
    sim.deck = ids(mineDeck, 'm'); sim.FOE = ids(theirsDeck, 't'); sim.newGame();
    const g = sim.g;
    while (!g.over) {
      g.pend = plan('mine'); g.plan = plan('theirs');
      [g.pend, g.plan].forEach((p) => { seen.turns++; seen.placed += p.length; if (p.length === 3) seen.three++; });
      sim.record(sim.commit());
      if (!g.over) sim.deal();
    }
    seen.duels++;
    return g.over.win === null ? 0.5 : g.over.win ? 1 : 0;
  };

  const SUB = 10, EACH = 24;
  const groups = BANDS.map((band) => { const list = []; for (let tries = 0; list.length < SUB && tries < 4 * SUB; tries++) { const idx = start(band); if (idx) list.push(idx); } return list; });
  const ranked = (rounds) => {
    const all = groups.flatMap((list, g) => list.map((deck) => ({ g, deck, won: 0, played: 0 })));
    all.forEach((x, i) => { for (let r = 0; r < rounds; r++) { let j = pick(all.length - 1); if (j >= i) j++; const y = all[j], res = play(cards(x.deck), cards(y.deck)); x.won += res; x.played++; y.won += 1 - res; y.played++; } });
    return groups.map((_, g) => all.filter((x) => x.g === g).sort((x, y) => y.won / y.played - x.won / x.played));
  };
  for (let gen = 0; gen < GENS; gen++) ranked(EACH).forEach((list, g) => { if (list.length) { const best = list.slice(0, SUB / 2).map((x) => x.deck); groups[g] = best.concat(best.map((deck) => child(deck, BANDS[g]))); } });
  const before = { ...seen };
  const champions = ranked(3 * EACH).map((list) => (list.length ? cards(list[0].deck) : null)), wins = BANDS.map(() => BANDS.map(() => null));
  for (let i = 0; i < 5; i++) for (let j = i + 1; j < 5; j++) if (champions[i] && champions[j]) { let won = 0; for (let n = 0; n < 400; n++) won += play(champions[i], champions[j]); wins[i][j] = won / 400; wins[j][i] = 1 - won / 400; }
  const turns = seen.turns - before.turns;
  return { name, wins, champions, three: (seen.three - before.three) / turns, placed: (seen.placed - before.placed) / (seen.duels - before.duels) / 2 };
}

if (process.argv[2] === 'child') {
  process.on('message', (job) => { process.send(work(job)); process.exit(0); });
} else {
  const jobs = Object.keys(RULES).flatMap((name) => Array.from({ length: SEEDS }, (_, seed) => ({ name, seed })));
  const results = [], running = new Set();
  await new Promise((done) => {
    const next = () => {
      if (!jobs.length && !running.size) return done();
      while (jobs.length && running.size < 8) {
        const job = jobs.shift(), child = fork(new URL(import.meta.url).pathname, ['child'], { env: { ...process.env, SPREAD_GENS: String(GENS), SPREAD_SIZES: SIZES ? 'sizes' : '' } });
        running.add(child);
        child.on('message', (r) => { results.push(r); running.delete(child); next(); });
        child.send(job);
      }
    };
    next();
  });
  const pct = (x) => (x == null ? '   –' : String(Math.round(100 * x)).padStart(3) + ' %');
  const label = (deck) => deck ? deck.map((c) => c[0] + '/' + c[1]).join(' ') + ` · cost ${sum(deck, (c) => c[0] + PRICE[c[1] - 1])}` : '–';
  console.log(`${GENS} generations, ${SEEDS} seeds a rule; each band's best deck against the four others, 400 duels a pair\n`);
  console.log((SIZES ? 'rule              deck size:   ' : 'rule             cheap cards: ') + NAMES.map((n) => n.padStart(4)).join('   ') + '   | bands ≥ 40 % | 3 cards a turn | cards placed');
  for (const name of Object.keys(RULES)) {
    const mine = results.filter((r) => r.name === name);
    const mean = BANDS.map((_, i) => { const xs = mine.map((r) => r.wins[i].filter((x) => x != null)).filter((row) => row.length).map((row) => sum(row, (x) => x) / row.length); return xs.length ? sum(xs, (x) => x) / xs.length : null; });
    const ok = sum(mine, (r) => r.wins.filter((row) => row.some((x) => x != null) && sum(row.filter((x) => x != null), (x) => x) / row.filter((x) => x != null).length >= 0.4).length) / mine.length;
    console.log(name.padEnd(29) + mean.map(pct).join('  ') + `   |     ${ok.toFixed(1)}      |      ${pct(sum(mine, (r) => r.three) / mine.length)}     |    ${(sum(mine, (r) => r.placed) / mine.length).toFixed(1)}`);
  }
  console.log('\nBest deck of each band (first seed):');
  for (const name of Object.keys(RULES)) { const r = results.find((x) => x.name === name); console.log(name); r.champions.forEach((deck, i) => console.log('  ' + NAMES[i].padEnd(5) + label(deck))); }
}
