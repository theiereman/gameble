// How hard is the mockup's bot to beat? Simple ways of playing, each with the starting deck and with the bot's deck, against the bot.
import { readFileSync } from 'node:fs';
const html = readFileSync(process.argv[2] || new URL('./Main.dc.html', import.meta.url), 'utf8');
const src = html.split(/<script type="text\/x-dc"[^>]*>/)[1].split('</script>')[0];
const Base = new Function('DCLogic', src + '\nreturn Component;')(class { forceUpdate() {} });
const N = Number(process.argv[3] || 3000);

const plans = (c) => {
  const g = c.g, C = c.catalogue(), hand = g.mine.hand, budget = c.energy(), sets = [], out = [];
  hand.forEach((a, i) => {
    if (C[a].cost <= budget) sets.push([a]);
    hand.slice(i + 1).forEach((b) => { if (C[a].cost + C[b].cost <= budget) sets.push([a, b]); });
  });
  sets.forEach((ids) => {
    for (let code = 0; code < 3 ** ids.length; code++) {
      const where = ids.map((_, n) => Math.floor(code / 3 ** n) % 3);
      if ([0, 1, 2].every((l) => g.mine.lanes[l].length + where.filter((x) => x === l).length <= 3)) out.push(ids.map((id, n) => ({ id, lane: where[n] })));
    }
  });
  return out;
};
const best = (c, worth) => plans(c).reduce((top, plan) => { const w = worth(plan) + Math.random() * 0.01; return w > top.w ? { w, plan } : top; }, { w: -Infinity, plan: [] }).plan;
const sum = (c, plan, key) => plan.reduce((s, p) => s + c.catalogue()[p.id][key], 0);
const mirrored = (c) => { const g = c.g; [g.mine, g.theirs] = [g.theirs, g.mine]; const plan = c.botPlan(); [g.mine, g.theirs] = [g.theirs, g.mine]; return plan; };
const WAYS = {
  'the bot itself': mirrored,
  'at random': (c) => { const all = plans(c); return all[Math.floor(Math.random() * all.length)] || []; },
  'most ATQ, spread': (c) => best(c, (p) => sum(c, p, 'atq') + (new Set(p.map((x) => x.lane)).size > 1 ? 0.5 : 0)),
  'most DEF, spread': (c) => best(c, (p) => sum(c, p, 'def') + (new Set(p.map((x) => x.lane)).size > 1 ? 0.5 : 0)),
  'whole budget, one lane': (c) => best(c, (p) => sum(c, p, 'cost') + (p.every((x) => x.lane === 0) ? 100 : 0)),
  'whole budget, a lane each turn': (c) => best(c, (p) => sum(c, p, 'cost') + (p.every((x) => x.lane === (c.g.turn - 1) % 3) ? 100 : 0)),
  'whole budget, spread': (c) => best(c, (p) => sum(c, p, 'cost') + (new Set(p.map((x) => x.lane)).size > 1 ? 100 : 0)),
};
const first = new Base();
const told = (deck) => deck.map((id) => { const k = first.catalogue()[id]; return k.atq + '/' + k.def; }).join(' ');
first.mode = 'wear';
console.log('starting deck', told(first.deck), '| cost', first.deckCost(first.deck));
console.log('bot deck     ', told(first.FOE), '| cost', first.deckCost(first.FOE));
for (const [name, way] of Object.entries(WAYS)) {
  const row = [];
  for (const swap of [false, true]) {
    let won = 0, drawn = 0, gap = 0;
    for (let n = 0; n < N; n++) {
      const c = new Base(); c.props = { layout: 'desktop' };
      if (swap) [c.deck, c.FOE] = [c.FOE.slice(), c.deck.slice()];
      c.newGame();
      while (!c.g.over) { c.g.pend = way(c); c.record(c.commit()); if (!c.g.over) c.deal(); }
      if (c.g.over.win === null) drawn++; else if (c.g.over.win) won++;
      gap += c.g.mine.life - c.g.theirs.life;
    }
    row.push(`${swap ? "with the bot's deck" : 'with the starting deck'}: wins ${(100 * won / N).toFixed(0)} %, draws ${(100 * drawn / N).toFixed(0)} %, mean gap ${(gap / N).toFixed(1)}`);
  }
  console.log(name.padEnd(32), row.join(' | '));
}
