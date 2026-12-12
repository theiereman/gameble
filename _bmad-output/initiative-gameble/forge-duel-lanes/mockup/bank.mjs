// Does a budget that carries over from turn to turn pay, against the turn budget of the beta? The mockup's own code plays the duels.
//   node bank.mjs [duels a cell, 3000]
// Rules compared, all under the beta's price (DEF 1 to 5 at 1, 2, 4, 5, 6), deck 95, wear and score:
//   turn    the beta: 23, 23, 24, 24 a turn, what is not spent is lost, 1 or 2 cards a turn;
//   bank 2  the same income, what is not spent carries over, 0, 1 or 2 cards a turn;
//   bank 3  the same, up to 3 cards a turn;   bank 4  the same, up to the whole hand.
// Decks: eight cards of 93 to 95 drawn from every ATQ/DEF pair eight times, which is what a large collection holds.
// Each side plans like the mockup's bot (this turn's strike, plus what its cards will deal the turns left), over every set of cards it
// may play; "thrifty" also counts each point it keeps as worth one point, so it keeps budget when that buys more later.
import { readFileSync } from 'node:fs';
import { fork } from 'node:child_process';

const HERE = new URL('.', import.meta.url).pathname, N = Number(process.env.BANK_N || process.argv[2] || 3000);
const PRICE = [1, 2, 4, 5, 6], INCOME = [23, 23, 24, 24], BUDGET = 95;
const RULES = { turn: { carry: false, most: 2 }, 'bank 2': { carry: true, most: 2 }, 'bank 3': { carry: true, most: 3 }, 'bank 4': { carry: true, most: 4 } };
const POLICIES = { greedy: { keep: 0, pass: 0 }, thrifty: { keep: 1, pass: 0 }, 'pass turn 1': { keep: 0, pass: 1 }, 'pass turns 1-2': { keep: 0, pass: 2 }, 'pass turns 1-3': { keep: 0, pass: 3 } };
const pick = (n) => Math.floor(Math.random() * n), sum = (list, f) => list.reduce((s, x) => s + f(x), 0);

function work(name) {
  const rule = RULES[name];
  const src = readFileSync(HERE + 'Main.dc.html', 'utf8').split(/<script type="text\/x-dc"[^>]*>/)[1].split('</script>')[0];
  const Base = new Function('DCLogic', src + '\nreturn Component;')(class { forceUpdate() {} });
  const cat = {};
  for (const side of 'mt') for (let a = 1; a <= 10; a++) for (let d = 1; d <= 5; d++) for (let k = 0; k < 8; k++) { const id = side + a + '/' + d + '#' + k; cat[id] = { id, title: id, atq: a, def: 2 * d, cost: a + PRICE[d - 1] }; }
  let on = false;
  class Sim extends Base {
    rules() { return on ? { life: 60, energy: INCOME, defMul: 2, shuffle: true, wear: true, score: true } : super.rules(); }
    catalogue() { return on ? cat : super.catalogue(); }
  }
  const sim = new Sim(); sim.props = { layout: 'desktop' }; sim.mode = 'wear'; on = true;
  const pool = []; for (let a = 1; a <= 10; a++) for (let d = 1; d <= 5; d++) for (let k = 0; k < 8; k++) pool.push([a, d]);
  const cost = (c) => c[0] + PRICE[c[1] - 1];
  // eight distinct cards of the pool costing 93 to 95 in all, that `ok` accepts (a band of DEF total, or a spread of costs)
  const deckOf = (miss) => {
    for (;;) {
      const idx = []; while (idx.length < 8) { const i = pick(pool.length); if (!idx.includes(i)) idx.push(i); }
      const pen = (ix) => { const deck = ix.map((i) => pool[i]), c = sum(deck, cost); return 4 * Math.max(0, c - BUDGET) + Math.max(0, BUDGET - 2 - c) + miss(deck); };
      let p = pen(idx);
      for (let step = 0; step < 800 && p > 0; step++) { const at = pick(8), to = pick(pool.length); if (idx.includes(to)) continue; const old = idx[at]; idx[at] = to; const q = pen(idx); if (q <= p) p = q; else idx[at] = old; }
      if (p === 0) return idx.map((i) => pool[i]);
    }
  };
  const ids = (deck, side) => { const seen = {}; return deck.map((c) => { const k = c[0] + '/' + c[1]; seen[k] = (seen[k] || 0) + 1; return side + k + '#' + (seen[k] - 1); }); };
  const SIDE = { mine: 'mine', theirs: 'theirs' }, other = (s) => (s === 'mine' ? 'theirs' : 'mine');

  const plan = (side, bank, policy) => {
    const g = sim.g, hand = g[side].hand, left = sim.TURNS - g.turn, most = Math.min(rule.most, hand.length);
    if (g.turn <= policy.pass) return [];
    const base = sim.board(false), sets = [[]];
    for (let k = 1; k <= most; k++) {
      const grow = (from, chosen) => { if (chosen.length === k) { if (sum(chosen, (id) => cat[id].cost) <= bank) sets.push(chosen); return; } for (let i = from; i < hand.length; i++) grow(i + 1, chosen.concat(hand[i])); };
      grow(0, []);
    }
    const mustPlay = !rule.carry && sets.length > 1;
    let best = { worth: -Infinity, plan: [] };
    for (const set of sets) {
      if (mustPlay && !set.length) continue;
      for (let code = 0; code < 3 ** set.length; code++) {
        const where = set.map((_, n) => Math.floor(code / 3 ** n) % 3);
        if ([0, 1, 2].some((l) => g[side].lanes[l].length + where.filter((x) => x === l).length > 3)) continue;
        const mine = base[side].map((x) => ({ ...x })), theirs = base[other(side)];
        set.forEach((id, n) => { mine[where[n]].a += cat[id].atq; mine[where[n]].d += sim.defOf(id); });
        const dealt = [0, 1, 2].reduce((s, l) => s + Math.max(0, mine[l].a - theirs[l].d) - Math.max(0, theirs[l].a - mine[l].d), 0);
        const kept = rule.carry && left > 0 ? bank - sum(set, (id) => cat[id].cost) : 0;
        const worth = dealt * (1 + 0.7 * left) + policy.keep * kept + Math.random() * 1.5;
        if (worth > best.worth) best = { worth, plan: set.map((id, n) => ({ id, lane: where[n] })) };
      }
    }
    return best.plan;
  };

  const seen = { duels: 0, passes: {}, placed: {}, score: 0 };
  const play = (mineDeck, theirsDeck, mp, tp) => {
    sim.deck = ids(mineDeck, 'm'); sim.FOE = ids(theirsDeck, 't'); sim.newGame();
    const g = sim.g, bank = { mine: 0, theirs: 0 };
    while (!g.over) {
      for (const side of [SIDE.mine, SIDE.theirs]) bank[side] = (rule.carry ? bank[side] : 0) + INCOME[g.turn - 1];
      g.pend = plan('mine', bank.mine, POLICIES[mp]); g.plan = plan('theirs', bank.theirs, POLICIES[tp]);
      [['mine', g.pend, mp], ['theirs', g.plan, tp]].forEach(([side, p, pol]) => {
        bank[side] -= sum(p, (x) => cat[x.id].cost);
        seen.passes[pol] = (seen.passes[pol] || 0) + (p.length ? 0 : 1);
        seen.placed[pol] = (seen.placed[pol] || 0) + p.length;
      });
      sim.record(sim.commit());
      if (!g.over) sim.deal();
    }
    seen.duels++; seen.score += (g.mine.life + g.theirs.life) / 2;
    return g.over.win === null ? 0.5 : g.over.win ? 1 : 0;
  };

  const out = { rule: name, policies: {}, shapes: null, spiky: null };
  // 1. Each way of playing against the greedy planner, both sides on random full decks.
  for (const p of Object.keys(POLICIES)) {
    let won = 0;
    const before = { passes: seen.passes[p] || 0, placed: seen.placed[p] || 0 };
    for (let n = 0; n < N; n++) won += play(deckOf(() => 0), deckOf(() => 0), p, 'greedy');
    out.policies[p] = { won: won / N, placed: ((seen.placed[p] || 0) - before.placed) / N / (p === 'greedy' ? 2 : 1) };
  }
  // 2. Five shapes of deck by DEF total (8 to 40 in steps), greedy both sides, round robin.
  const BANDS = [[10, 14], [17, 20], [23, 26], [29, 32], [35, 40]];
  const shaped = BANDS.map(([from, to]) => (deck) => Math.max(0, from - sum(deck, (c) => c[1])) + Math.max(0, sum(deck, (c) => c[1]) - to));
  const wins = BANDS.map(() => BANDS.map(() => null));
  for (let i = 0; i < 5; i++) for (let j = i + 1; j < 5; j++) { let won = 0; for (let n = 0; n < N / 2; n++) won += play(deckOf(shaped[i]), deckOf(shaped[j]), 'greedy', 'greedy'); wins[i][j] = won / (N / 2); wins[j][i] = 1 - wins[i][j]; }
  out.shapes = wins.map((row) => sum(row.filter((x) => x != null), (x) => x) / 4);
  // 3. Spiky decks (three cards costing 15 or more) against flat ones (every card costing 11 to 13).
  const spiky = (deck) => Math.max(0, 3 - deck.filter((c) => cost(c) >= 15).length);
  const flat = (deck) => sum(deck, (c) => Math.max(0, 11 - cost(c)) + Math.max(0, cost(c) - 13));
  let won = 0; for (let n = 0; n < N; n++) won += play(deckOf(spiky), deckOf(flat), 'greedy', 'greedy');
  out.spiky = won / N; out.score = seen.score / seen.duels;
  return out;
}

if (process.argv[2] === 'child') {
  process.on('message', (name) => { process.send(work(name)); process.exit(0); });
} else {
  const pct = (x) => String(Math.round(100 * x)).padStart(3) + ' %';
  const results = await Promise.all(Object.keys(RULES).map((name) => new Promise((done) => {
    const child = fork(new URL(import.meta.url).pathname, ['child'], { env: { ...process.env, BANK_N: String(N) } });
    child.on('message', done); child.send(name);
  })));
  console.log(`${N} duels a cell, every policy against the greedy planner (draws count half)\n`);
  console.log('rule    ' + Object.keys(POLICIES).map((p) => p.padStart(16)).join(''));
  results.forEach((r) => console.log(r.rule.padEnd(8) + Object.values(r.policies).map((x) => (pct(x.won) + ' (' + x.placed.toFixed(1) + ')').padStart(16)).join('')));
  console.log('\n(in brackets: cards placed in a duel)\n');
  console.log('rule    DEF-total bands 10-14 .. 35-40, mean win against the four others      spiky v flat   mean score');
  results.forEach((r) => console.log(r.rule.padEnd(8) + r.shapes.map(pct).join('  ').padEnd(64) + pct(r.spiky).padStart(10) + r.score.toFixed(0).padStart(13)));
}
