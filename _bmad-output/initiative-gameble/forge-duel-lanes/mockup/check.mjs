// Self-check of the mockup's rules: the script parses, and full duels end within 4 turns with legal boards, under the three rule sets (the third wears the cards, no card left in a lane is at 0 DEF, and counts points up instead of life down) and both ways of winning (life, or two lanes of three), every card inside its lane and the screen on the desktop board and on phones of several sizes, which scroll only under 726 px of height.
import { readFileSync } from 'node:fs';
import assert from 'node:assert';
const html = readFileSync(new URL('./Main.dc.html', import.meta.url), 'utf8');
const src = html.split(/<script type="text\/x-dc"[^>]*>/)[1].split('</script>')[0];
const Base = new Function('DCLogic', src + '\nreturn Component;')(class { forceUpdate() {} });
for (const [layout, view] of [['desktop'], ['phone'], ['phone', { w: 320, h: 568 }], ['phone', { w: 360, h: 740 }], ['phone', { w: 430, h: 932 }]]) for (const mode of ['base', 'bal', 'wear8', 'wear']) for (const win of ['life', 'lanes']) {
  let wins = 0, kos = 0, turns = 0; const N = 2000;
  for (let n = 0; n < N; n++) {
    const c = new Base(); c.props = { layout, win }; c.view = view; c.mode = mode;
    c.deck = []; c.COLLECTION.slice().sort(() => Math.random() - 0.5).forEach((id) => c.toggleDeck(id));
    assert.ok(c.deck.length <= c.DECK_MAX && c.deckCost(c.deck) <= c.DECK_BUDGET, 'the editor never lets a deck pass its size or its budget');
    if (c.deck.length < c.DECK_MIN) c.deck = (c.rules().sizes ? c.DECK12 : c.DECK8).slice();
    [c.deck, c.FOE].forEach((d) => assert.ok(d.length >= c.DECK_MIN && d.length <= c.DECK_MAX && (mode === 'base' || c.deckCost(d) <= c.DECK_BUDGET), 'both decks are legal under the rules'));
    assert.ok(c.FOE.every((id) => !c.COLLECTION.includes(id)), 'the two sides never hold the same card');
    c.ui.screen = 'deck'; assert.equal(c.renderVals().collection.filter((x) => x.picked === 'yes').length, c.deck.length); c.playDeck(); assert.equal(c.ui.screen, 'duel');
    c.newGame(); const g = c.g, C = c.catalogue();
    while (!g.over) {
      assert.equal(g.phase, 'place');
      for (const id of g.mine.hand.slice().sort(() => Math.random() - 0.5)) {
        if (g.pend.length >= c.need() || !c.affordable(id)) continue;
        const l = [0, 1, 2].filter((x) => c.mineCount(x) < 3).sort(() => Math.random() - 0.5)[0]; if (l !== undefined) g.pend.push({ id, lane: l });
      }
      assert.ok(c.ready(), 'a random legal turn can always be revealed');
      assert.ok(c.spent() <= c.energy());
      assert.ok(g.plan.reduce((s, p) => s + C[p.id].cost, 0) <= c.energy(), 'the bot stays within the budget');
      const round = c.commit();
      g.shown.forEach((id) => {
        const p = c.pos(id), L = c.lay;
        assert.ok(p, 'every shown card has a place');
        const x0 = p.cx - 70 * p.s, x1 = p.cx + 70 * p.s, y0 = p.cy - 105 * p.s, y1 = p.cy + 105 * p.s;
        assert.ok(x0 >= 0 && x1 <= L.w && y0 >= 0 && y1 <= L.h, 'every shown card is on the screen');
        if (!p.hand) assert.ok(L.LX.some((x) => x0 >= x - 0.01 && x1 <= x + L.laneW + 0.01) && y0 >= L.laneY && y1 <= L.laneY + L.laneH, 'a placed card stays inside its lane');
      });
      ['mine', 'theirs'].forEach((s) => g[s].lanes.forEach((lane) => assert.ok(lane.length <= 3)));
      c.record(round);
      if (!mode.startsWith('wear')) assert.equal(Object.keys(g.worn).length, 0, 'cards wear only under the wear rules');
      ['mine', 'theirs'].forEach((s) => g[s].lanes.flat().forEach((id) => assert.ok(c.defOf(id) > 0 && c.defOf(id) <= C[id].def, 'a card left in a lane has DEF left')));
      assert.ok(Object.keys(g.worn).every((id) => g.worn[id] <= C[id].def), 'a card never loses more DEF than it has');
      if (!g.over) c.deal();
      assert.ok(g.turn <= 4);
    }
    assert.equal(new Set(g.shown).size, g.shown.length);
    if (view) { assert.ok(c.lay.h <= Math.max(view.h, 726), 'a phone of 726 px or more never scrolls'); assert.ok(c.lay.dy >= 26, 'a covered card keeps its two lines of figures showing'); }
    if (win === 'lanes') { assert.ok(!g.over.how.includes('K.-O.') && g.turn === 4, 'a duel for the lanes lasts its four turns'); assert.ok(g.mine.life + g.theirs.life <= 3 && g.mine.max === 3, 'a side holds at most the three lanes'); assert.equal(g.over.win, g.mine.life !== g.theirs.life ? g.mine.life > g.theirs.life : c.held(c.board(false)).gap > 0 ? true : c.held(c.board(false)).gap < 0 ? false : null, 'most lanes win, then the total gap'); }
    if (mode.startsWith('wear') && win === 'life') { assert.ok(g.turn === 4 && !g.over.how.includes('K.-O.'), 'a duel for points lasts its four turns'); assert.equal(g.over.win, g.mine.life === g.theirs.life ? null : g.mine.life > g.theirs.life, 'the higher score wins'); }
    if (g.over.win === false) wins++;
    if (g.over.how.includes('K.-O.')) kos++;
    turns += g.turn;
    c.renderVals();
  }
  console.log(`ok ${layout}${view ? ' ' + view.w + '×' + view.h : ''} ${mode}: ${win}: ${N} duels, Léa (bot) beats random play ${(100 * wins / N).toFixed(1)} %, KO ${(100 * kos / N).toFixed(0)} %, ${(turns / N).toFixed(1)} turns`);
}
