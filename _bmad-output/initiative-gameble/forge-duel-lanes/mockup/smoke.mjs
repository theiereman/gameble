// Runs every DOM path of the mockup against a stub DOM and a virtual clock, to catch a throw in the animation code. A stub element is not a list: reading one as a list throws, as in a browser.
import { readFileSync } from 'node:fs';
const html = readFileSync(new URL('./Main.dc.html', import.meta.url), 'utf8');
const src = html.split(/<script type="text\/x-dc"[^>]*>/)[1].split('</script>')[0];
let now = 0, timers = [], animated = 0;
const flush = () => { let guard = 0; while (timers.length && guard++ < 100000) { timers.sort((a, b) => a.t - b.t); const x = timers.shift(); now = x.t; x.fn(); } };
globalThis.setTimeout = (fn, ms) => { timers.push({ t: now + (ms || 0), fn }); return timers.length; };
globalThis.performance = { now: () => now };
globalThis.requestAnimationFrame = (fn) => { timers.push({ t: now + 16, fn: () => fn(now) }); return 1; };
globalThis.cancelAnimationFrame = () => {};
const el = (extra = {}) => new Proxy(function () {}, {
  get: (t, k) => k in extra ? extra[k] : k === 'forEach' || k === 'map' || k === 'filter' ? undefined : k === 'checked' ? false : k === 'value' ? '1' : k === 'clientWidth' ? 390 : k === 'clientHeight' ? 844 : k === 'width' || k === 'height' ? 300
    : k === 'style' ? { setProperty() {}, left: '0px', top: '0px' } : k === 'dataset' ? { card: 'portal2', art: 'portal2' } : k === 'textContent' ? '' : k === 'length' ? 0
    : k === 'animate' ? () => { animated++; return { cancel() {} }; } : k === 'getAnimations' ? () => [] : k === 'querySelectorAll' ? () => Array.from({ length: 20 }, () => el())
    : k === 'getBoundingClientRect' ? () => ({ left: 0, top: 0, width: 390, height: 844 }) : k === Symbol.toPrimitive ? () => 0 : el(),
  set: () => true, apply: () => el(),
});
globalThis.window = { addEventListener() {}, removeEventListener() {}, matchMedia: () => ({ matches: false }) };
globalThis.document = { querySelector: () => el() };
class DCLogic { constructor(props) { this.props = props || {}; } forceUpdate() { this.renderVals(); this.componentDidUpdate(); } }
const Base = new Function('DCLogic', src + '\nreturn Component;')(DCLogic);
for (const layout of ['desktop', 'phone']) for (const win of ['life', 'lanes']) {
  const c = new Base({ layout, win }); c.root = el(); c.componentDidMount(); flush();
  for (let game = 0; game < 30; game++) {
    let turns = 0;
    while (!c.g.over && turns++ < 6) {
      for (const id of c.g.mine.hand.slice()) { const l = [0, 1, 2].find((x) => c.mineCount(x) < 3); if (c.g.pend.length < c.need() && c.affordable(id)) c.place(id, l); }
      flush();
      const first = c.g.mine.hand.find((id) => !c.g.pend.some((p) => p.id === id));
      if (first) { c.down(first, { button: 0, preventDefault() {}, clientX: 60, clientY: 700 }); c.dragMove({ clientX: 60, clientY: 300 }); c.dragMove({ clientX: 200, clientY: 300 }); c.unbind(); c.dragEnd(); flush(); }
      c.validate(); flush();
    }
    if (!c.g.over) throw new Error('duel did not end');
    if (game % 3 === 0) { c.openDeck(); c.toggleDeck(c.deck[0]); c.toggleDeck('limbo'); c.toggleDeck('fez'); if (c.deck.length < 8) c.deck = c.COLLECTION.slice(0, 8); c.playDeck(); } else c.restart();
    flush();
  }
  console.log('ok', layout, win, 'DOM paths ran,', animated, 'animations started');
}
