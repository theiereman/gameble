// What should a point of DEF cost? Four ways of building a deck play each other under the mockup's wear rules, both sides its bot,
// for a few prices of a card. A deck always spends its whole budget, as a player would: only its shape changes.
// The budgets of a setting are scaled so that the balanced deck (ATQ 63, DEF 27 over 8 cards) costs the deck budget.
import { readFileSync } from 'node:fs';
const html = readFileSync(process.argv[2] || new URL('./Main.dc.html', import.meta.url), 'utf8');
const src = html.split(/<script type="text\/x-dc"[^>]*>/)[1].split('</script>')[0];
const Base = new Function('DCLogic', src + '\nreturn Component;')(class { forceUpdate() {} });
const N = Number(process.argv[3] || 400);

const SETTINGS = [
  { name: 'today: cost ATQ + DEF, DEF x2 in play', cost: (a, d) => a + d, mul: 2 },
  { name: 'cost ATQ + DEF priced 1 3 4 5 6 (about 1.25 a point), DEF x2 in play', cost: (a, d) => a + Math.round(1.25 * d), mul: 2 },
  { name: 'cost ATQ + DEF priced 1 3 4 5 7 (about 1.33 a point), DEF x2 in play', cost: (a, d) => a + Math.round(4 * d / 3), mul: 2 },
  { name: 'cost ATQ + 1.5 DEF, DEF x2 in play', cost: (a, d) => Math.ceil(a + 1.5 * d), mul: 2 },
  { name: 'cost ATQ + 2 DEF, DEF x2 in play', cost: (a, d) => a + 2 * d, mul: 2 },
  { name: 'cost ATQ + DEF, DEF x1 in play', cost: (a, d) => a + d, mul: 1 },
  { name: 'cost ATQ + 2 DEF, DEF x3 in play', cost: (a, d) => a + 2 * d, mul: 3 },
];
const pick = (n) => Math.floor(Math.random() * n);
let SET = null;
class Sim extends Base {
  rules() { return SET ? { life: 60, energy: SET.energy, defMul: SET.mul, shuffle: true, wear: true, score: true } : super.rules(); }
  catalogue() { return SET ? SET.cat : super.catalogue(); }
}
const prepare = (set) => {
  set.cat = {};
  for (let a = 1; a <= 10; a++) for (let d = 1; d <= 5; d++) for (let k = 0; k < 6; k++) { const id = a + '/' + d + '#' + k; set.cat[id] = { id, title: id, atq: a, def: d * set.mul, base: d, cost: set.cost(a, d) }; }
  set.budget = Math.round(63 + 27 * (set.cost(0, 5) / 5));
  const turn = set.budget / 4;
  set.energy = [Math.floor(turn), Math.floor(turn), Math.ceil(turn), Math.ceil(turn)];
  return set;
};
// A deck of 8 at full budget whose DEF total sits in a band; `uneven` fills four cards to the top before the four others.
const deck = (set, from, to, uneven, most = 5000) => {
  for (let tries = 0; tries < most; tries++) {
    const d = Array.from({ length: 8 }, () => 1 + pick(5)), a = Array(8).fill(1);
    for (let guard = 0; guard < 200 && (d.reduce((s, x) => s + x, 0) < from || d.reduce((s, x) => s + x, 0) > to); guard++) { const i = pick(8), up = d.reduce((s, x) => s + x, 0) < from; if (up ? d[i] < 5 : d[i] > 1) d[i] += up ? 1 : -1; }
    if (uneven) d.sort((x, y) => y - x);
    const total = () => a.reduce((s, x, i) => s + set.cost(x, d[i]), 0);
    for (let guard = 0; guard < 400 && total() < set.budget; guard++) {
      const open = a.map((x, i) => i).filter((i) => a[i] < 10);
      if (!open.length) break;
      const i = uneven ? open[0] : open[pick(open.length)];
      a[i]++;
      if (total() > set.budget) { a[i]--; break; }
    }
    const ids = [], seen = {};
    a.forEach((x, i) => { const shape = x + '/' + d[i]; seen[shape] = (seen[shape] || 0) + 1; ids.push(shape + '#' + (seen[shape] - 1)); });
    if (total() >= set.budget - 2 && Object.values(seen).every((n) => n <= 3) && ids.some((x, i) => ids.some((y, j) => j > i && set.cat[x].cost + set.cat[y].cost <= set.energy[0]))) return ids;
  }
  if (most < 5000) return null;
  throw new Error('no deck for ' + set.name + ' ' + from + '-' + to);
};
const mirrored = (c) => { const g = c.g; [g.mine, g.theirs] = [g.theirs, g.mine]; const plan = c.botPlan(); [g.mine, g.theirs] = [g.theirs, g.mine]; return plan; };

for (const raw of SETTINGS) {
  const set = prepare(raw);
  for (set.low = 8; !deck(set, set.low, set.low + 3, false, 300); set.low++);
  const mid = Math.round((set.low + 40) / 2);
  const STYLES = { strikers: [set.low, set.low + 3], balanced: [mid - 1, mid + 1], walls: [37, 40], 'big and small': [mid - 1, mid + 1, true] };
  const names = Object.keys(STYLES), wins = {}, shape = {};
  let duels = 0, score = 0, placed = 0, out = 0, over = 0;
  names.forEach((x) => { wins[x] = {}; shape[x] = [0, 0, 0]; });
  for (let i = 0; i < names.length; i++) for (let j = i + 1; j < names.length; j++) {
    let won = 0;
    for (let n = 0; n < N; n++) {
      SET = null;
      const c = new Sim(); c.props = { layout: 'desktop' }; c.mode = 'wear';
      SET = set;
      const mine = deck(set, ...STYLES[names[i]]), theirs = deck(set, ...STYLES[names[j]]);
      [[names[i], mine], [names[j], theirs]].forEach(([name, ids]) => { shape[name][0] += ids.reduce((s, id) => s + set.cat[id].atq, 0); shape[name][1] += ids.reduce((s, id) => s + set.cat[id].def, 0); shape[name][2]++; });
      c.deck = mine; c.FOE = theirs.map((id) => id.replace(/#(\d)/, (_, k) => '#' + (Number(k) + 3))); c.newGame(); // the two sides never hold the same card: wear is counted by card
      while (!c.g.over) {
        c.g.pend = mirrored(c);
        const round = c.commit(), on = c.g.mine.lanes.flat().length + c.g.theirs.lanes.flat().length;
        placed += round.mine.length + round.theirs.length;
        c.record(round);
        out += on - c.g.mine.lanes.flat().length - c.g.theirs.lanes.flat().length;
        if (!c.g.over) c.deal();
      }
      won += c.g.over.win === null ? 0.5 : c.g.over.win ? 1 : 0;
      duels++; score += c.g.mine.life + c.g.theirs.life; if (c.g.mine.life > 60 || c.g.theirs.life > 60) over++;
    }
    wins[names[i]][names[j]] = won / N; wins[names[j]][names[i]] = 1 - won / N;
  }
  SET = null;
  console.log(`\n${set.name} · deck budget ${set.budget}, turns ${set.energy.join(' ')} · mean score ${(score / duels / 2).toFixed(0)}, a score over 60 in ${(100 * over / duels).toFixed(0)} % of duels, ${(100 * out / placed).toFixed(0)} % of placed cards go out`);
  names.forEach((x) => {
    const others = names.filter((y) => y !== x), mean = others.reduce((s, y) => s + wins[x][y], 0) / others.length;
    console.log('  ' + x.padEnd(14) + `ATQ ${(shape[x][0] / shape[x][2]).toFixed(0)} DEF ${(shape[x][1] / shape[x][2]).toFixed(0)}`.padEnd(16) + others.map((y) => `v ${y} ${(100 * wins[x][y]).toFixed(0)} %`).join(' · ').padEnd(64) + ` mean ${(100 * mean).toFixed(0)} %`);
  });
}
