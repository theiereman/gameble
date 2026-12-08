// How often does the left-to-right order of the lanes decide a duel? Both sides play the mockup's bot, decks swapped every other duel.
// "Decided by the order": on the last turn both lives would reach 0 if the three lanes struck together, but the duel stopped at the first lane that brought one to 0.
import { readFileSync } from 'node:fs';
const html = readFileSync(process.argv[2] || new URL("./Main.dc.html", import.meta.url), 'utf8');
const src = html.split(/<script type="text\/x-dc"[^>]*>/)[1].split('</script>')[0];
const Base = new Function('DCLogic', src + '\nreturn Component;')(class { forceUpdate() {} });
const N = Number(process.argv[3] || 4000);
const mirrored = (c) => { const g = c.g; [g.mine, g.theirs] = [g.theirs, g.mine]; const plan = c.botPlan(); [g.mine, g.theirs] = [g.theirs, g.mine]; return plan; };
for (const mode of ['bal', 'wear']) {
  let kos = 0, byOrder = 0, flipped = 0, sameLane = 0, close = 0, closeByOrder = 0;
  for (let n = 0; n < N; n++) {
    const c = new Base(); c.props = { layout: 'desktop' }; c.mode = mode;
    if (n % 2) [c.deck, c.FOE] = [c.FOE.slice(), c.deck.slice()];
    c.newGame();
    const g = c.g;
    while (!g.over) {
      g.pend = mirrored(c);
      const round = c.commit(), b = c.board(false), r = round.r;
      let out = 0, taken = 0;
      for (let l = 0; l < 3; l++) { out += Math.max(0, b.mine[l].a - b.theirs[l].d); taken += Math.max(0, b.theirs[l].a - b.mine[l].d); }
      const mAll = g.mine.life - taken, tAll = g.theirs.life - out;
      c.record(round);
      if (g.over && r.ko != null) {
        kos++;
        const bothAtOnce = r.m <= 0 && r.t <= 0, near = mAll <= 0 && tAll <= 0;
        if (bothAtOnce) sameLane++;
        if (near) close++;
        if (near && !bothAtOnce) { byOrder++; closeByOrder++; const together = mAll > tAll ? true : mAll < tAll ? false : null; if (together !== g.over.win) flipped++; }
      }
      if (!g.over) c.deal();
    }
  }
  const p = (a, b) => (100 * a / b).toFixed(1) + ' %';
  console.log(`${mode}: ${N} duels, ${p(kos, N)} end by KO`);
  console.log(`  both lives would reach 0 on the last turn: ${p(close, N)} of duels`);
  console.log(`  of all duels, decided by which lane strikes first: ${p(byOrder, N)}; the winner would change if the lanes struck together: ${p(flipped, N)}`);
  console.log(`  double KO in the same lane: ${p(sameLane, N)}`);
}
