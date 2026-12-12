// A half-hour sample to choose the price of a point of DEF for a beta, under the mockup's wear rules (its own code plays the duels).
//   node sample.mjs [minutes, 26] [processes, 8]     runs the jobs and writes ../sims/out/beta-sample/production.jsonl
//   node sample.mjs report                           prints the tables from that file
//   SAMPLE=local before either: the same on the local season instead of production's, written to local.jsonl
// Two kinds of job, for each price and each pool of cards:
//   shapes: five shapes of deck, from the most ATQ to the most DEF the pool allows at full budget, play each other;
//   niches: the best deck of each of five bands of DEF total is searched, and the five champions play each other.
// Production pools (../sims/production_pairs.json, written by ../sims/export_production.sh): the real collections of 40 cards or more,
// each the count of its cards by ATQ/DEF pair (prod), and every pair eight times, which is what a large collection holds (pairs8).
// Local pools: every pair three times (pairs), the 498 cards of the local season (whole), collections of 150, 300 and 1,500 pack cards
// drawn from that season counted 25 times (c150, c300, c1500).
import { readFileSync, appendFileSync, mkdirSync, existsSync, rmSync } from 'node:fs';
import { fork } from 'node:child_process';
import { catalogue as realCatalogue, collection } from '../sims/pool.mjs';
import { rng } from '../sims/sim.mjs';

const HERE = new URL('.', import.meta.url).pathname, OUT = HERE + '../sims/out/beta-sample/', LOCAL = process.env.SAMPLE === 'local', FILE = OUT + (LOCAL ? 'local' : 'production') + '.jsonl';
const PRICES = { '1 2 3 4 5': [1, 2, 3, 4, 5], '1 2 4 5 6': [1, 2, 4, 5, 6], '1 3 4 5 6': [1, 3, 4, 5, 6], '1 3 4 5 7': [1, 3, 4, 5, 7], '1 3 4 6 7': [1, 3, 4, 6, 7], '1 3 5 6 8': [1, 3, 5, 6, 8], '2 3 5 6 8': [2, 3, 5, 6, 8] };
const POOLS = LOCAL ? ['pairs', 'whole', 'c150', 'c300', 'c1500'] : ['prod', 'pairs8'], SHAPES = ['strikers', 'leaning strikers', 'balanced', 'leaning walls', 'walls'];
const pick = (n) => Math.floor(Math.random() * n), sum = (list, f) => list.reduce((s, x) => s + f(x), 0);

function work(job) {
  const src = readFileSync(HERE + 'Main.dc.html', 'utf8').split(/<script type="text\/x-dc"[^>]*>/)[1].split('</script>')[0];
  const Base = new Function('DCLogic', src + '\nreturn Component;')(class { forceUpdate() {} });
  const table = PRICES[job.price], budget = 63 + Math.round(27 * table[4] / 5), cat = {};
  const energy = [Math.floor(budget / 4), Math.floor(budget / 4), Math.ceil(budget / 4), Math.ceil(budget / 4)];
  for (const side of 'mt') for (let a = 1; a <= 10; a++) for (let d = 1; d <= 5; d++) for (let k = 0; k < 8; k++) { const id = side + a + '/' + d + '#' + k; cat[id] = { id, title: id, atq: a, def: 2 * d, cost: a + table[d - 1] }; }
  let on = false;
  class Sim extends Base {
    rules() { return on ? { life: 60, energy, defMul: 2, shuffle: true, wear: true, score: true } : super.rules(); }
    catalogue() { return on ? cat : super.catalogue(); }
  }
  const sim = new Sim(); sim.props = { layout: 'desktop' }; sim.mode = 'wear'; on = true;
  const cost = (deck) => sum(deck, (c) => c[0] + table[c[1] - 1]), defs = (deck) => sum(deck, (c) => c[1]), atqs = (deck) => sum(deck, (c) => c[0]);
  const ids = (deck, side) => { const seen = {}; return deck.map((c) => { const shape = c[0] + '/' + c[1]; seen[shape] = (seen[shape] || 0) + 1; return side + shape + '#' + (seen[shape] - 1); }); };
  const plans = (side) => {
    const g = sim.g, hand = g[side].hand, all = [[], []];
    hand.forEach((a, i) => { if (cat[a].cost <= sim.energy()) all[0].push([a]); hand.slice(i + 1).forEach((b) => { if (cat[a].cost + cat[b].cost <= sim.energy()) all[1].push([a, b]); }); });
    const sets = all[1].length ? all[1] : all[0], out = [];
    sets.forEach((set) => { for (let code = 0; code < 3 ** set.length; code++) { const where = set.map((_, n) => Math.floor(code / 3 ** n) % 3); if ([0, 1, 2].every((l) => g[side].lanes[l].length + where.filter((x) => x === l).length <= 3)) out.push(set.map((id, n) => ({ id, lane: where[n] }))); } });
    return out.length ? out[pick(out.length)] : [];
  };
  const mirrored = () => { const g = sim.g; [g.mine, g.theirs] = [g.theirs, g.mine]; const plan = sim.botPlan(); [g.mine, g.theirs] = [g.theirs, g.mine]; return plan; };
  const seen = { duels: 0, score: 0, over: 0, wide: 0, placed: 0, out: 0 };
  const play = (mine, theirs, policy) => {
    sim.deck = ids(mine, 'm'); sim.FOE = ids(theirs, 't'); sim.newGame();
    const g = sim.g;
    while (!g.over) {
      if (policy === 'random') { g.plan = plans('theirs'); g.pend = plans('mine'); } else g.pend = mirrored();
      const round = sim.commit(), held = g.mine.lanes.flat().length + g.theirs.lanes.flat().length;
      seen.placed += round.mine.length + round.theirs.length;
      sim.record(round);
      seen.out += held - g.mine.lanes.flat().length - g.theirs.lanes.flat().length;
      if (!g.over) sim.deal();
    }
    seen.duels++; seen.score += (g.mine.life + g.theirs.life) / 2;
    if (Math.max(g.mine.life, g.theirs.life) > 60) seen.over++;
    if (Math.abs(g.mine.life - g.theirs.life) > 30) seen.wide++;
    return g.over.win === null ? 0.5 : g.over.win ? 1 : 0;
  };
  // eight distinct cards of the pool at full budget whose DEF total sits between `from` and `to`
  const fit = (pool, from, to) => {
    const penalty = (idx) => { const deck = idx.map((i) => pool[i]), c = cost(deck), d = defs(deck); return 4 * Math.max(0, c - budget) + Math.max(0, budget - 2 - c) + Math.max(0, from - d) + Math.max(0, d - to); };
    for (let restart = 0; restart < 6; restart++) {
      const idx = [];
      while (idx.length < 8) { const i = pick(pool.length); if (!idx.includes(i)) idx.push(i); }
      let pen = penalty(idx);
      for (let step = 0; step < 600 && pen > 0; step++) { const at = pick(8), to2 = pick(pool.length); if (idx.includes(to2)) continue; const old = idx[at]; idx[at] = to2; const p = penalty(idx); if (p <= pen) pen = p; else idx[at] = old; }
      if (pen === 0) return idx;
    }
    return null;
  };
  const shaped = (pool, each) => {
    let low = 8, high = 40;
    while (low < 40 && !fit(pool, 8, low + 2)) low++;
    while (high > low + 4 && !fit(pool, high - 2, 40)) high--;
    const bands = SHAPES.map((_, i) => i === 0 ? [low, low + 2] : i === 4 ? [high - 2, high] : [Math.round(low + i * (high - low) / 4) - 1, Math.round(low + i * (high - low) / 4) + 1]);
    return { pool, low, high, decks: bands.map(([from, to]) => { const list = []; for (let tries = 0; list.length < each && tries < 4 * each; tries++) { const idx = fit(pool, from, to); if (idx) list.push(idx.map((i) => pool[i])); } return list; }) };
  };
  const real = LOCAL ? [] : JSON.parse(readFileSync(HERE + '../sims/production_pairs.json', 'utf8')).local_collections.filter((c) => c.cards >= 40).sort((x, y) => x.cards - y.cards);
  const sized = (seed) => job.pool === 'prod' ? real[seed % real.length].cards : null;
  const poolOf = (seed) => {
    if (job.pool === 'pairs8') { const all = []; for (let a = 1; a <= 10; a++) for (let d = 1; d <= 5; d++) for (let k = 0; k < 8; k++) all.push([a, d]); return all; }
    if (job.pool === 'prod') { const all = []; real[seed % real.length].held.forEach((count, i) => { for (let k = 0; k < Math.min(8, count); k++) all.push([Math.floor(i / 5) + 1, i % 5 + 1]); }); return all; }
    if (job.pool === 'pairs') { const all = []; for (let a = 1; a <= 10; a++) for (let d = 1; d <= 5; d++) for (let k = 0; k < 3; k++) all.push([a, d]); return all; }
    const file = HERE + '../sims/catalogue_pairs.json';
    if (job.pool === 'whole') return realCatalogue(file, 'derived', 1).all.map((c) => [c[0], c[1]]);
    return collection(realCatalogue(file, 'derived', 25), Number(job.pool.slice(1)), rng(seed)).map((c) => [c[0], c[1]]);
  };
  const single = job.pool === 'pairs' || job.pool === 'whole' || job.pool === 'pairs8';

  if (job.kind === 'shapes') {
    const pools = single ? [shaped(poolOf(0), 40)] : Array.from({ length: job.pool === 'prod' ? real.length : 30 }, (_, n) => shaped(poolOf(job.pool === 'prod' ? n : 1000 + n), 8));
    const of = (i) => { for (;;) { const p = pools[pick(pools.length)]; if (p.decks[i].length) return p.decks[i][pick(p.decks[i].length)]; } };
    const wins = SHAPES.map(() => SHAPES.map(() => null)), shape = SHAPES.map(() => [0, 0, 0]);
    for (let i = 0; i < 5; i++) for (let j = i + 1; j < 5; j++) {
      let won = 0;
      for (let n = 0; n < job.n; n++) { const a = of(i), b = of(j); [[i, a], [j, b]].forEach(([s, deck]) => { shape[s][0] += atqs(deck); shape[s][1] += defs(deck); shape[s][2]++; }); won += play(a, b, job.policy); }
      wins[i][j] = won / job.n; wins[j][i] = 1 - won / job.n;
    }
    return { ...job, budget, wins, shape: shape.map(([a, d, n]) => [a / n, d / n]), low: sum(pools, (p) => p.low) / pools.length, high: sum(pools, (p) => p.high) / pools.length, seen };
  }

  // niches: the range of DEF totals the pool allows is cut in five bands; ten decks a band evolve together, each playing decks of every band,
  // and only compete for their place within their own band. The five champions then play each other.
  const pool = poolOf(job.seed), SUB = 10, GENS = 50, EACH = 24;
  let low = 8, high = 40;
  while (low < 40 && !fit(pool, 8, low + 2)) low++;
  while (high > low + 4 && !fit(pool, high - 2, 40)) high--;
  const bands = SHAPES.map((_, i) => [Math.ceil(low + i * (high - low + 1) / 5), Math.ceil(low + (i + 1) * (high - low + 1) / 5) - 1]);
  const cards = (idx) => idx.map((i) => pool[i]), inBand = (idx, [from, to]) => { const deck = cards(idx), c = cost(deck), d = defs(deck); return c <= budget && c >= budget - 2 && d >= from && d <= to; };
  const child = (idx, band) => {
    for (let tries = 0; tries < 120; tries++) {
      const next = idx.slice(), moves = Math.random() < 0.4 ? 2 : 1;
      for (let m = 0; m < moves; m++) { const to = pick(pool.length); if (!next.includes(to)) next[pick(8)] = to; }
      if (inBand(next, band) && next.some((x, i) => x !== idx[i])) return next;
    }
    return idx.slice();
  };
  const groups = bands.map((band) => { const list = []; for (let tries = 0; list.length < SUB && tries < 3 * SUB; tries++) { const idx = fit(pool, band[0], band[1]); if (idx) list.push(idx); } while (list.length && list.length < SUB) list.push(child(list[pick(list.length)], band)); return list; });
  const ranked = (rounds) => {
    const all = groups.flatMap((list, g) => list.map((deck, n) => ({ g, n, deck, won: 0, played: 0 })));
    all.forEach((x, i) => { for (let r = 0; r < rounds; r++) { let j = pick(all.length - 1); if (j >= i) j++; const y = all[j], res = play(cards(x.deck), cards(y.deck), 'bot'); x.won += res; x.played++; y.won += 1 - res; y.played++; } });
    return groups.map((_, g) => all.filter((x) => x.g === g).sort((x, y) => y.won / y.played - x.won / x.played));
  };
  for (let gen = 0; gen < GENS; gen++) ranked(EACH).forEach((list, g) => { if (list.length) { const best = list.slice(0, SUB / 2).map((x) => x.deck); groups[g] = best.concat(best.map((deck) => child(deck, bands[g]))); } });
  const champions = ranked(3 * EACH).map((list) => list.length ? cards(list[0].deck) : null), wins = SHAPES.map(() => SHAPES.map(() => null));
  for (let i = 0; i < 5; i++) for (let j = i + 1; j < 5; j++) if (champions[i] && champions[j]) { let won = 0; for (let n = 0; n < 400; n++) won += play(champions[i], champions[j], 'bot'); wins[i][j] = won / 400; wins[j][i] = 1 - won / 400; }
  const means = wins.map((row, i) => champions[i] ? sum(row.filter((x) => x != null), (x) => x) / Math.max(1, row.filter((x) => x != null).length) : -1), best = means.indexOf(Math.max(...means));
  let loose = 0;
  for (let n = 0; n < 400; n++) loose += play(champions[best], cards(fit(pool, 8, 40)), 'bot');
  return { ...job, size: sized(job.seed), label: job.pool !== 'prod' ? job.pool : sized(job.seed) < 300 ? 'prod, collections of 40 to 299 cards' : sized(job.seed) < 3000 ? 'prod, collections of 300 to 2,999 cards' : 'prod, collections of 3,000 cards or more', budget, low, high, bands, wins, best, loose: loose / 400, champions: champions.map((deck) => deck && { atq: atqs(deck), def: defs(deck), cards: deck.map((c) => c[0] + '/' + c[1]).sort().join(' '), costs: [Math.min(...deck.map((c) => cost([c]))), Math.max(...deck.map((c) => cost([c])))] }), seen };
}

function report() {
  const rows = readFileSync(FILE, 'utf8').trim().split('\n').map((line) => JSON.parse(line)), pct = (x) => x == null ? '  –' : String(Math.round(100 * x)).padStart(3);
  for (const policy of ['bot', 'random']) for (const pool of POOLS) {
    const mine = rows.filter((r) => r.kind === 'shapes' && r.pool === pool && r.policy === policy);
    if (!mine.length) continue;
    console.log(`\nSHAPES · pool ${pool} · both sides ${policy === 'bot' ? "the mockup's bot" : 'at random, whole hand of two when it fits'} · ${mine[0].n} duels a pair`);
    console.log('  DEF 1-5 costs  deck  DEF low-high  strikers v walls  strikers v balanced  balanced v walls  widest pair  best shape (mean)        mean score  over 60  lead over 30  cards out');
    for (const r of mine) {
      const worst = Math.max(...r.wins.flat().filter((x) => x != null)), means = r.wins.map((row) => sum(row.filter((x) => x != null), (x) => x) / 4), top = means.indexOf(Math.max(...means));
      console.log('  ' + r.price.padEnd(15) + String(r.budget).padStart(4) + `  ${r.low.toFixed(0)}-${r.high.toFixed(0)}`.padEnd(14) + (pct(r.wins[0][4]) + ' %').padEnd(18) + (pct(r.wins[0][2]) + ' %').padEnd(21) + (pct(r.wins[2][4]) + ' %').padEnd(18) + (pct(worst) + ' %').padEnd(13) + (SHAPES[top] + ' ' + pct(means[top]) + ' %').padEnd(26) + (r.seen.score / r.seen.duels).toFixed(0).padStart(5) + (pct(r.seen.over / r.seen.duels) + ' %').padStart(13) + (pct(r.seen.wide / r.seen.duels) + ' %').padStart(10) + (pct(r.seen.out / r.seen.placed) + ' %').padStart(13));
    }
  }
  for (const pool of [...new Set(rows.filter((r) => r.kind === 'niches').map((r) => r.label || r.pool))].sort()) {
    const mine = rows.filter((r) => r.kind === 'niches' && (r.label || r.pool) === pool);
    console.log(`\nNICHES · pool ${pool}${mine[0].size ? ' (' + new Set(mine.map((r) => r.size)).size + ' collections)' : ''} · five bands of DEF total from the most ATQ (1) to the most DEF (5), ten decks a band evolved 50 generations, then the five champions play each other 400 duels a pair`);
    console.log('  DEF 1-5 costs  runs  bands at 45 % or more against the best  at 40 %  the best band is (share of runs: 1 2 3 4 5)  each band against the best: 1    2    3    4    5   best v a deck at random  its cards cost  one best deck');
    for (const price of Object.keys(PRICES)) {
      const runs = mine.filter((r) => r.price === price);
      if (!runs.length) continue;
      const mean = (f) => sum(runs, f) / runs.length, held = (r, bar) => r.wins.filter((row, i) => i === r.best || (row[r.best] != null && row[r.best] >= bar)).length;
      const v = SHAPES.map((_, i) => { const got = runs.filter((r) => i !== r.best && r.wins[i][r.best] != null); return got.length ? sum(got, (r) => r.wins[i][r.best]) / got.length : null; });
      const one = runs[0].champions[runs[0].best];
      console.log('  ' + price.padEnd(15) + String(runs.length).padStart(4) + '  ' + mean((r) => held(r, 0.45)).toFixed(1).padEnd(40) + mean((r) => held(r, 0.4)).toFixed(1).padEnd(9) + SHAPES.map((_, i) => pct(runs.filter((r) => r.best === i).length / runs.length)).join(' ').padEnd(46) + v.map((x) => pct(x) + ' %').join(' ').padEnd(32) + (pct(mean((r) => r.loose)) + ' %').padEnd(25) + (mean((r) => r.champions[r.best].costs[0]).toFixed(0) + ' to ' + mean((r) => r.champions[r.best].costs[1]).toFixed(0)).padEnd(16) + one.cards + ' (ATQ ' + one.atq + ', DEF ' + one.def + ')');
    }
  }
}

if (process.argv[2] === 'job') process.send(work(JSON.parse(process.argv[3])), () => process.exit(0));
else if (process.argv[2] === 'report') report();
else {
  const minutes = Number(process.argv[2] || 26), procs = Number(process.argv[3] || 8), until = Date.now() + minutes * 60000, jobs = [];
  for (const price of Object.keys(PRICES)) for (const pool of POOLS) jobs.push({ kind: 'shapes', price, pool, policy: 'bot', n: 2000 });
  for (const price of Object.keys(PRICES)) for (const pool of LOCAL ? ['pairs', 'c300'] : POOLS) jobs.push({ kind: 'shapes', price, pool, policy: 'random', n: 2000 });
  if (LOCAL) for (let seed = 1; seed <= 60; seed++) for (const pool of ['c1500', 'c300', 'pairs']) for (const price of Object.keys(PRICES)) jobs.push({ kind: 'niches', price, pool, seed });
  else {
    const held = JSON.parse(readFileSync(HERE + '../sims/production_pairs.json', 'utf8')).local_collections.filter((c) => c.cards >= 40).length;
    for (let pass = 0; pass < 4; pass++) {
      for (let n = 0; n < held; n++) for (const price of Object.keys(PRICES)) jobs.push({ kind: 'niches', price, pool: 'prod', seed: pass * held + n });
      for (let n = 0; n < 5; n++) for (const price of Object.keys(PRICES)) jobs.push({ kind: 'niches', price, pool: 'pairs8', seed: pass * 5 + n });
    }
  }
  mkdirSync(OUT, { recursive: true });
  if (existsSync(FILE)) rmSync(FILE);
  let next = 0, running = 0, done = 0;
  const launch = () => {
    while (running < procs && next < jobs.length && Date.now() < until) {
      const job = jobs[next++];
      running++;
      const kid = fork(new URL(import.meta.url).pathname, ['job', JSON.stringify(job)]);
      kid.on('message', (result) => { appendFileSync(FILE, JSON.stringify(result) + '\n'); done++; });
      kid.on('exit', () => { running--; launch(); if (!running) console.log(`${done} jobs done of ${jobs.length} planned, ${next} started`); });
    }
  };
  launch();
}
