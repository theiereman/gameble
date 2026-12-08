// Does getting ahead early decide the duel? Both sides play the mockup's own bot (never seeing the other's cards of the turn);
// the two decks swap sides every other duel so that the deck does not explain the result.
import { readFileSync } from 'node:fs';
const html = readFileSync(process.argv[2] || new URL("./Main.dc.html", import.meta.url), 'utf8');
const src = html.split(/<script type="text\/x-dc"[^>]*>/)[1].split('</script>')[0];
const Base = new Function('DCLogic', src + '\nreturn Component;')(class { forceUpdate() {} });
const N = Number(process.argv[3] || 3000);
const mirrored = (c) => { const g = c.g; [g.mine, g.theirs] = [g.theirs, g.mine]; const plan = c.botPlan(); [g.mine, g.theirs] = [g.theirs, g.mine]; return plan; };
for (const mode of ['bal', 'wear']) {
  const lead = { 1: [0, 0], 2: [0, 0], 3: [0, 0] }, cards = { 1: [0, 0], 2: [0, 0] };
  let draws = 0, kos = 0, turns = 0, comeback = 0, decided = 0;
  for (let n = 0; n < N; n++) {
    const c = new Base(); c.props = { layout: 'desktop' }; c.mode = mode;
    if (n % 2) [c.deck, c.FOE] = [c.FOE.slice(), c.deck.slice()];
    c.newGame();
    const g = c.g, ahead = {}, fewerOut = {}, out = { mine: 0, theirs: 0 };
    while (!g.over) {
      g.pend = mirrored(c);
      const round = c.commit(), on = { mine: g.mine.lanes.flat().length, theirs: g.theirs.lanes.flat().length }, turn = g.turn;
      c.record(round);
      out.mine += on.mine - g.mine.lanes.flat().length; out.theirs += on.theirs - g.theirs.lanes.flat().length;
      if (g.mine.life !== g.theirs.life) ahead[turn] = g.mine.life > g.theirs.life;
      if (out.mine !== out.theirs) fewerOut[turn] = out.mine < out.theirs;
      if (!g.over) c.deal();
    }
    turns += g.turn; if (g.over.how.includes('K.-O.')) kos++;
    if (g.over.win === null) { draws++; continue; }
    decided++;
    for (const t of [1, 2, 3]) if (t in ahead && t < g.turn + 1) { lead[t][1]++; if (ahead[t] === g.over.win) lead[t][0]++; }
    for (const t of [1, 2]) if (t in fewerOut) { cards[t][1]++; if (fewerOut[t] === g.over.win) cards[t][0]++; }
    if (1 in ahead && ahead[1] !== g.over.win) comeback++;
  }
  const pct = ([a, b]) => b ? (100 * a / b).toFixed(0) + ' % (' + (100 * b / decided).toFixed(0) + ' % of duels)' : 'never';
  console.log(`${mode}: ${N} duels, KO ${(100 * kos / N).toFixed(0)} %, ${(turns / N).toFixed(2)} turns, draws ${(100 * draws / N).toFixed(1)} %`);
  console.log(`  ahead in life after turn 1 wins ${pct(lead[1])}; after turn 2 ${pct(lead[2])}; after turn 3 ${pct(lead[3])}`);
  if (mode === 'wear') console.log(`  fewer cards out after turn 1 wins ${pct(cards[1])}; after turn 2 ${pct(cards[2])}`);
}
