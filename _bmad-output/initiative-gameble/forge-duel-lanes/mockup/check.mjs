// Self-check of the mockup's rules: the script parses, and full duels end within 4 turns with legal boards, under both rule sets.
import { readFileSync } from 'node:fs';
import assert from 'node:assert';
const html = readFileSync(new URL('./Main.dc.html', import.meta.url), 'utf8');
const src = html.split(/<script type="text\/x-dc"[^>]*>/)[1].split('</script>')[0];
const Base = new Function('DCLogic', src + '\nreturn Component;')(class { forceUpdate() {} });
for (const mode of ['base', 'bal']) {
  let wins = 0, kos = 0, turns = 0; const N = 2000;
  for (let n = 0; n < N; n++) {
    const c = new Base(); c.mode = mode; c.newGame(); const g = c.g, C = c.catalogue();
    while (!g.over) {
      assert.equal(g.phase, 'place');
      for (const id of g.mine.hand.slice().sort(() => Math.random() - 0.5)) {
        if (g.pend.length >= c.need() || !c.affordable(id)) continue;
        const l = [0, 1, 2].filter((x) => c.mineCount(x) < 3).sort(() => Math.random() - 0.5)[0]; g.pend.push({ id, lane: l });
      }
      assert.ok(c.ready(), 'a random legal turn can always be revealed');
      assert.ok(c.spent() <= c.energy());
      assert.ok(g.plan.reduce((s, p) => s + C[p.id].cost, 0) <= c.energy(), 'the bot stays within the budget');
      const round = c.commit();
      g.shown.forEach((id) => assert.ok(c.pos(id), 'every shown card has a place'));
      ['mine', 'theirs'].forEach((s) => g[s].lanes.forEach((lane) => assert.ok(lane.length <= 3)));
      c.record(round);
      if (!g.over) c.deal();
      assert.ok(g.turn <= 4);
    }
    assert.equal(new Set(g.shown).size, g.shown.length);
    if (g.over.win === false) wins++;
    if (g.over.how.includes('K.-O.')) kos++;
    turns += g.turn;
    c.renderVals();
  }
  console.log(`ok ${mode}: ${N} duels, Léa (bot) beats random play ${(100 * wins / N).toFixed(1)} %, KO ${(100 * kos / N).toFixed(0)} %, ${(turns / N).toFixed(1)} turns`);
}
