// Every variable at once: the price of a point of DEF, the deck budget, the turn budget, the cards a turn, the deck's size, DEF's weight in play.
//   node sweep.mjs grid [processes, 8]       a short deck search on every rule of the grid (../sims/out/sweep/grid.jsonl)
//   node sweep.mjs confirm [processes, 8]    a long one, on production's collections, for the best rules of the grid (confirm.jsonl)
//   node sweep.mjs settle [processes, 8]     the two best confirmed rules again, on six other collections (settle.jsonl)
//   node sweep.mjs vary [processes, 8]       the best rule with one other variable moved at a time, on the same nine collections (vary.jsonl)
//   node sweep.mjs report                    the tables
// A rule is balanced when many kinds of deck stay playable. For each rule, decks are sorted in five bands two ways: by their mean DEF a
// card (walls against strikers), and, when a deck holds 8 to 12 cards, by their size (dear cards against cheap ones). Decks of each band
// evolve against decks of every band, then the best of each band plays the four others. A rule scores by its worst band: the higher, the
// more kinds of deck hold their own. Both sides plan like the mockup's bot; the duels are the mockup's own code.
import { readFileSync, appendFileSync, mkdirSync, existsSync } from 'node:fs';
import { fork } from 'node:child_process';

const HERE = new URL('.', import.meta.url).pathname, OUT = HERE + '../sims/out/sweep/';
const pick = (n) => Math.floor(Math.random() * n), sum = (list, f) => list.reduce((s, x) => s + f(x), 0);
const PRICES = { '1 2 3 4 5': [1, 2, 3, 4, 5], '1 2 4 5 6': [1, 2, 4, 5, 6], '1 3 4 5 6': [1, 3, 4, 5, 6], '1 2 3 5 7': [1, 2, 3, 5, 7] };
const SHAPES = { '2 a turn, 8 cards': { most: 2, sizes: [8, 8] }, '3 a turn, 8 cards': { most: 3, sizes: [8, 8] }, '3 a turn, 8-12 cards': { most: 3, sizes: [8, 12] } };
// The other variables, at their usual value unless a variation sets them: the cost of a point of ATQ, ATQ's weight in play, the hand, the turns.
const USUAL = { atqCost: 1, atqMul: 1, hand: 4, turns: 4 };
const key = (r) => `${r.shape} · DEF ${r.price} · deck ${r.deck} · turn ${r.turn} · DEF x${r.mul}` + Object.keys(USUAL).filter((k) => r[k] != null && r[k] !== USUAL[k]).map((k) => ` · ${k} ${r[k]}`).join('');

function grid() {
  const rules = [];
  for (const shape of Object.keys(SHAPES)) for (const price of Object.keys(PRICES)) for (const deck of [85, 95, 105]) for (const turn of [20, 23, 26]) rules.push({ shape, price, deck, turn, mul: 2 });
  return rules.flatMap((r) => ['def'].concat(SHAPES[r.shape].sizes[0] !== SHAPES[r.shape].sizes[1] ? ['size'] : []).map((axis) => ({ ...r, axis, gens: 15, sub: 8, each: 16, pair: 150, pool: 'pairs8', seed: 0 })));
}

function work(job) {
  const { most, sizes } = SHAPES[job.shape], table = PRICES[job.price], v = { ...USUAL, ...job };
  const energy = Array.from({ length: v.turns }, (_, t) => job.turn + (t >= v.turns / 2 ? 1 : 0));
  const src = readFileSync(HERE + 'Main.dc.html', 'utf8').split(/<script type="text\/x-dc"[^>]*>/)[1].split('</script>')[0];
  const Base = new Function('DCLogic', src + '\nreturn Component;')(class { forceUpdate() {} });
  const cat = {};
  for (const side of 'mt') for (let a = 1; a <= 10; a++) for (let d = 1; d <= 5; d++) for (let k = 0; k < 8; k++) { const id = side + a + '/' + d + '#' + k; cat[id] = { id, title: id, atq: v.atqMul * a, def: job.mul * d, cost: v.atqCost * a + table[d - 1] }; }
  let on = false;
  class Sim extends Base {
    rules() { return on ? { life: 60, energy, defMul: job.mul, shuffle: true, wear: true, score: true, most } : super.rules(); }
    catalogue() { return on ? cat : super.catalogue(); }
  }
  const sim = new Sim(); sim.props = { layout: 'desktop' }; sim.mode = 'wear'; sim.TURNS = v.turns; on = true;
  // a hand larger than the mockup's 4 is topped up from the queue at the start and after each draw
  const topUp = () => ['mine', 'theirs'].forEach((s) => { const p = sim.g[s]; while (p.hand.length < v.hand && p.queue.length) p.hand.push(p.queue.shift()); });
  let pool = [];
  if (job.pool === 'prod') {
    const real = JSON.parse(readFileSync(HERE + '../sims/production_pairs.json', 'utf8')).local_collections.filter((c) => c.cards >= 40);
    real[job.seed % real.length].held.forEach((count, i) => { for (let k = 0; k < Math.min(8, count); k++) pool.push([Math.floor(i / 5) + 1, i % 5 + 1]); });
  } else for (let a = 1; a <= 10; a++) for (let d = 1; d <= 5; d++) for (let k = 0; k < 8; k++) pool.push([a, d]);
  const cost = (c) => v.atqCost * c[0] + table[c[1] - 1], cards = (idx) => idx.map((i) => pool[i]);
  const BANDS = job.axis === 'size' ? [[8, 8], [9, 9], [10, 10], [11, 11], [12, 12]] : [[1, 1.8], [1.8, 2.6], [2.6, 3.4], [3.4, 4.2], [4.2, 5]];
  const measure = (deck) => (job.axis === 'size' ? deck.length : sum(deck, (c) => c[1]) / deck.length);
  const inBand = (idx, [from, to]) => { const deck = cards(idx), m = measure(deck); return idx.length >= sizes[0] && idx.length <= sizes[1] && sum(deck, cost) <= job.deck && m >= from && m <= to; };
  const start = (band) => {
    const size = job.axis === 'size' ? band[0] : sizes[0] + pick(sizes[1] - sizes[0] + 1);
    const miss = (idx) => { const deck = cards(idx), m = measure(deck), c = sum(deck, cost); return 10 * (Math.max(0, band[0] - m) + Math.max(0, m - band[1]) + Math.max(0, c - job.deck)) + 0.5 * Math.max(0, job.deck - 2 - c); };
    const idx = []; while (idx.length < size) { const i = pick(pool.length); if (!idx.includes(i)) idx.push(i); }
    let p = miss(idx);
    for (let step = 0; step < 1500 && p > 0; step++) { const at = pick(idx.length), to = pick(pool.length); if (idx.includes(to)) continue; const old = idx[at]; idx[at] = to; const q = miss(idx); if (q <= p) p = q; else idx[at] = old; }
    return inBand(idx, band) ? idx : null;
  };
  const child = (idx, band) => {
    for (let tries = 0; tries < 200; tries++) {
      let next = idx.slice();
      const roll = Math.random();
      if (job.axis !== 'size' && roll < 0.15 && next.length < sizes[1]) { const to = pick(pool.length); if (!next.includes(to)) next.push(to); }
      else if (job.axis !== 'size' && roll < 0.3 && next.length > sizes[0]) next.splice(pick(next.length), 1);
      else for (let m = Math.random() < 0.4 ? 2 : 1; m > 0; m--) { const to = pick(pool.length); if (!next.includes(to)) next[pick(next.length)] = to; }
      if (inBand(next, band) && (next.length !== idx.length || next.some((x, i) => x !== idx[i]))) return next;
    }
    return idx.slice();
  };
  const ids = (deck, side) => { const seen = {}; return deck.map((c) => { const k = c[0] + '/' + c[1]; seen[k] = (seen[k] || 0) + 1; return side + k + '#' + (seen[k] - 1); }); };
  const other = (s) => (s === 'mine' ? 'theirs' : 'mine');
  const plan = (side) => {
    const g = sim.g, hand = g[side].hand, left = sim.TURNS - g.turn, top = Math.min(most, hand.length), budget = energy[g.turn - 1], base = sim.board(false), sets = [];
    const grow = (from, set, c) => { if (set.length) sets.push(set); if (set.length < top) for (let i = from; i < hand.length; i++) if (c + cat[hand[i]].cost <= budget) grow(i + 1, set.concat(hand[i]), c + cat[hand[i]].cost); };
    grow(0, [], 0);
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
  const seen = { duels: 0, draws: 0, score: 0, gap: 0 };
  const play = (a, b) => {
    sim.deck = ids(a, 'm'); sim.FOE = ids(b, 't'); sim.newGame(); topUp();
    const g = sim.g;
    while (!g.over) { g.pend = plan('mine'); g.plan = plan('theirs'); sim.record(sim.commit()); if (!g.over) { sim.deal(); topUp(); } }
    seen.duels++; seen.score += (g.mine.life + g.theirs.life) / 2; seen.gap += Math.abs(g.mine.life - g.theirs.life); if (g.over.win === null) seen.draws++;
    return g.over.win === null ? 0.5 : g.over.win ? 1 : 0;
  };
  const groups = BANDS.map((band) => { const list = []; for (let t = 0; list.length < job.sub && t < 4 * job.sub; t++) { const idx = start(band); if (idx) list.push(idx); } return list; });
  const ranked = (rounds) => {
    const all = groups.flatMap((list, g) => list.map((deck) => ({ g, deck, won: 0, played: 0 })));
    all.forEach((x, i) => { for (let r = 0; r < rounds; r++) { let j = pick(all.length - 1); if (j >= i) j++; const y = all[j], res = play(cards(x.deck), cards(y.deck)); x.won += res; x.played++; y.won += 1 - res; y.played++; } });
    return groups.map((_, g) => all.filter((x) => x.g === g).sort((x, y) => y.won / y.played - x.won / x.played));
  };
  for (let gen = 0; gen < job.gens; gen++) ranked(job.each).forEach((list, g) => { if (list.length) { const best = list.slice(0, job.sub / 2).map((x) => x.deck); groups[g] = best.concat(best.map((deck) => child(deck, BANDS[g]))); } });
  const champions = ranked(3 * job.each).map((list) => (list.length ? cards(list[0].deck) : null));
  Object.keys(seen).forEach((k) => { seen[k] = 0; });
  const wins = BANDS.map(() => BANDS.map(() => null));
  for (let i = 0; i < 5; i++) for (let j = i + 1; j < 5; j++) if (champions[i] && champions[j]) { let won = 0; for (let n = 0; n < job.pair; n++) won += play(champions[i], champions[j]); wins[i][j] = won / job.pair; wins[j][i] = 1 - wins[i][j]; }
  const bands = wins.map((row) => { const xs = row.filter((x) => x != null); return xs.length ? sum(xs, (x) => x) / xs.length : null; });
  return { ...job, bands, champions: champions.map((d) => d && d.map((c) => c.join('/'))), draws: seen.draws / seen.duels, score: seen.score / seen.duels, gap: seen.gap / seen.duels };
}

function rows(file) { return existsSync(file) ? readFileSync(file, 'utf8').trim().split('\n').filter(Boolean).map((l) => JSON.parse(l)) : []; }
// A rule's verdict: the worst band of either axis (a band whose decks cannot be built counts as lost), and how many bands hold 40 %.
function verdicts(list) {
  const by = {};
  list.forEach((r) => { (by[key(r)] = by[key(r)] || { rule: r, runs: [] }).runs.push(r); });
  return Object.values(by).map(({ rule, runs }) => {
    const axes = {};
    runs.forEach((r) => { (axes[r.axis] = axes[r.axis] || []).push(r.bands.map((b) => (b == null ? 0 : b))); });
    const mean = Object.fromEntries(Object.entries(axes).map(([axis, all]) => [axis, all[0].map((_, i) => sum(all, (b) => b[i]) / all.length)]));
    const flat = Object.values(mean).flat();
    return { rule, mean, worst: Math.min(...flat), holding: flat.filter((x) => x >= 0.4).length / flat.length, draws: sum(runs, (r) => r.draws) / runs.length, score: sum(runs, (r) => r.score) / runs.length, gap: sum(runs, (r) => r.gap) / runs.length, runs };
  }).sort((a, b) => b.worst - a.worst || b.holding - a.holding);
}

function report() {
  const pct = (x) => String(Math.round(100 * x)).padStart(3);
  for (const [name, file] of [['GRID (large collection, 15 generations)', 'grid.jsonl'], ['CONFIRMED (production collections, 40 generations)', 'confirm.jsonl'], ['SETTLED (six other production collections, 40 generations)', 'settle.jsonl'], ['ONE MORE VARIABLE AT A TIME (the nine collections, 40 generations)', 'vary.jsonl']]) {
    const list = verdicts(rows(OUT + file));
    if (!list.length) continue;
    console.log(`\n${name}: ${list.length} rules, best first. Bands: mean DEF a card 1-1.8 .. 4.2-5${name.startsWith('GRID') ? '' : ''}, then deck size 8 .. 12 when it varies`);
    console.log('rule'.padEnd(64) + 'worst  ≥40%   DEF bands            size bands           draws  score  gap');
    list.forEach((v) => console.log(key(v.rule).padEnd(64) + pct(v.worst) + ' %' + pct(v.holding) + ' %   ' + v.mean.def.map(pct).join('') + '      ' + (v.mean.size ? v.mean.size.map(pct).join('') : '   –'.padEnd(15)).padEnd(15) + '      ' + pct(v.draws) + ' %' + v.score.toFixed(0).padStart(6) + v.gap.toFixed(0).padStart(5)));
  }
}

async function run(jobs, file, procs) {
  mkdirSync(OUT, { recursive: true });
  const done = new Set(rows(file).map((r) => key(r) + r.axis + r.pool + r.seed));
  const queue = jobs.filter((j) => !done.has(key(j) + j.axis + j.pool + j.seed)), running = new Set();
  console.log(`${queue.length} jobs to run (${jobs.length - queue.length} already done)`);
  let finished = 0;
  await new Promise((resolve) => {
    const next = () => {
      if (!queue.length && !running.size) return resolve();
      while (queue.length && running.size < procs) {
        const job = queue.shift(), child = fork(new URL(import.meta.url).pathname, ['child']);
        running.add(child);
        child.on('message', (r) => { appendFileSync(file, JSON.stringify(r) + '\n'); running.delete(child); finished++; if (finished % 10 === 0) console.log(`${finished} done`); next(); });
        child.send(job);
      }
    };
    next();
  });
}

const [cmd, procsArg] = process.argv.slice(2), procs = Number(procsArg || 8);
if (cmd === 'child') process.on('message', (job) => { process.send(work(job)); process.exit(0); });
else if (cmd === 'grid') await run(grid(), OUT + 'grid.jsonl', procs);
else if (cmd === 'confirm') {
  const best = verdicts(rows(OUT + 'grid.jsonl')).slice(0, 6).map((v) => v.rule);
  const beta = { shape: '2 a turn, 8 cards', price: '1 2 4 5 6', deck: 95, turn: 23, mul: 2 }, mockup = { ...beta, shape: '3 a turn, 8-12 cards' };
  const rulesToConfirm = [beta, mockup, ...best].filter((r, i, all) => all.findIndex((x) => key(x) === key(r)) === i);
  const withDef3 = rulesToConfirm.slice(0, 4).map((r) => ({ ...r, mul: 3 }));
  const jobs = rulesToConfirm.concat(withDef3).flatMap((r) => ['def'].concat(SHAPES[r.shape].sizes[0] !== SHAPES[r.shape].sizes[1] ? ['size'] : []).flatMap((axis) => [0, 1, 2].map((seed) => ({ shape: r.shape, price: r.price, deck: r.deck, turn: r.turn, mul: r.mul, axis, gens: 40, sub: 10, each: 24, pair: 400, pool: 'prod', seed: seed * 7 }))));
  await run(jobs, OUT + 'confirm.jsonl', procs);
} else if (cmd === 'settle') {
  const best = verdicts(rows(OUT + 'confirm.jsonl')).slice(0, 2).map((v) => v.rule);
  const jobs = best.flatMap((r) => ['def'].concat(SHAPES[r.shape].sizes[0] !== SHAPES[r.shape].sizes[1] ? ['size'] : []).flatMap((axis) => [3, 10, 17, 24, 31, 35].map((seed) => ({ shape: r.shape, price: r.price, deck: r.deck, turn: r.turn, mul: r.mul, axis, gens: 40, sub: 10, each: 24, pair: 400, pool: 'prod', seed }))));
  await run(jobs, OUT + 'settle.jsonl', procs);
} else if (cmd === 'vary') {
  // The cost of ATQ changes every card's cost, so both budgets follow the mean cost of a card (5.5 ATQ and 3.6 for DEF at a cost of 1).
  const base = { shape: '3 a turn, 8-12 cards', price: '1 2 4 5 6', deck: 85, turn: 20, mul: 2 }, scaled = (w) => (5.5 * w + 3.6) / 9.1;
  const variations = [
    { ...base, atqCost: 0.8, deck: Math.round(85 * scaled(0.8)), turn: Math.round(20 * scaled(0.8)) },
    { ...base, atqCost: 1.2, deck: Math.round(85 * scaled(1.2)), turn: Math.round(20 * scaled(1.2)) },
    { ...base, atqMul: 2, mul: 3 },
    { ...base, atqMul: 2, mul: 5 },
    { ...base, hand: 5 },
    { ...base, turns: 5 },
  ];
  const jobs = variations.flatMap((r) => ['def', 'size'].flatMap((axis) => [0, 7, 14, 3, 10, 17, 24, 31, 35].map((seed) => ({ ...r, axis, gens: 40, sub: 10, each: 24, pair: 400, pool: 'prod', seed }))));
  await run(jobs, OUT + 'vary.jsonl', procs);
} else report();
