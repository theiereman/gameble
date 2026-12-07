// The shooting duel (current rules), fast, with variants under test. A card is [atq, def]; a deck is 8 cards in queue order.
export const S = { life: [22, 21], hand: 4, front: 3, w: 0.5, rollouts: 24,
  // variants under test
  cover: false,  // a hit's damage is reduced by the best DEF of the foe's front row, not by the target's own
  graze: 0,      // share of the damage a miss still deals
  power: false,  // a shot may be forced: chance a / (a + 2D), damage doubled
  block: false,  // the shooter picks a card, the defender picks which front card takes the shot
  keep: false,   // a card that hits goes back to the end of its queue instead of being spent
  riposte: 1,    // multiplier of the riposte on a miss
  split: false,  // a shot either wounds the player through the target, which stays, or destroys the target
  killDmg: 0,    // share of the damage a destroying shot still deals (split only)
  wgraze: 0,     // share of its damage a missed wounding shot still deals (split only)
  sure: false,   // a wounding shot has no roll: its damage and the target's riposte both happen (split only)
  tokens: 0,     // aim tokens a player holds for the duel, one spendable a shot
  aim: 0.2,      // chance a token adds
  tokVal: 1.5 }; // what the one-step player thinks a kept token is worth

const other = (r) => 1 - r;
const hand = (st, r) => st.r[r].slice(0, S.hand);
const front = (st, r) => st.r[r].slice(0, S.front);

export function start(deckA, deckB, first) {
  const life = [0, 0]; life[first] = S.life[0]; life[other(first)] = S.life[1];
  return { r: [deckA.slice(), deckB.slice()], life, tok: [S.tokens, S.tokens], who: first, decider: first, pick: null, over: false, win: null };
}
// an action is [card, target, forced, wound, token]; in the block variant the shooter's is [card] and the defender's is [target]
export function actions(st) {
  const me = st.who, foe = other(me);
  if (st.pick) return front(st, foe).map((t) => [st.pick[0], t, st.pick[2]]);
  const modes = S.power ? [false, true] : [false];
  if (!st.r[foe].length) return hand(st, me).map((c) => [c, null, false]);
  if (S.block) return hand(st, me).flatMap((c) => modes.map((m) => [c, undefined, m]));
  const wounds = S.split ? [false, true] : [false], toks = st.tok[me] > 0 ? [false, true] : [false];
  return hand(st, me).flatMap((c) => front(st, foe).flatMap((t) => modes.flatMap((m) => wounds.flatMap((w) => toks.map((k) => [c, t, m, w, k])))));
}
function ended(st, win) { st.over = true; st.win = win; return st; }
function next(st, me) {
  const foe = other(me);
  if (st.life[foe] <= 0) return ended(st, me);
  if (st.life[me] <= 0) return ended(st, foe);
  const who = st.r[foe].length ? foe : st.r[me].length ? me : -1;
  if (who < 0) return ended(st, st.life[0] === st.life[1] ? 0.5 : st.life[0] > st.life[1] ? 0 : 1);
  st.who = who; st.decider = who; st.pick = null;
  return st;
}
export function chance(card, target, forced) { return card[0] / (card[0] + (forced ? 2 : 1) * target[1]); }
export function damage(st, foe, card, target, forced) {
  const def = S.cover ? Math.max(...front(st, foe).map((c) => c[1])) : target[1];
  return Math.max(0, card[0] - def) * (forced ? 2 : 1);
}
// every result of an action as [probability, state]
export function outcomes(st, act) {
  const me = st.who, foe = other(me), [card, target, forced, wound, token] = act;
  const copy = () => ({ r: [st.r[0], st.r[1]], life: st.life.slice(), tok: st.tok.slice(), who: me, decider: me, pick: null, over: false, win: null });
  if (target === undefined) { const s = copy(); s.pick = act; s.decider = foe; return [[1, s]]; }
  const spent = (s) => { s.r[me] = s.r[me].filter((c) => c !== card); };
  if (target === null) { const s = copy(); spent(s); s.life[foe] -= card[0]; return [[1, next(s, me)]]; }
  const dmg = damage(st, foe, card, target, forced), back = Math.round(S.riposte * Math.max(0, target[0] - card[1]));
  if (S.split && wound && S.sure) { const s = copy(); spent(s); s.life[foe] -= dmg; s.life[me] -= back; return [[1, next(s, me)]]; }
  const p = Math.min(1, chance(card, target, forced) + (token ? S.aim : 0));
  const hit = copy(); spent(hit);
  if (S.split && wound) hit.life[foe] -= dmg;
  else { hit.r[foe] = hit.r[foe].filter((c) => c !== target); hit.life[foe] -= S.split ? Math.floor(S.killDmg * dmg) : dmg; }
  if (token) hit.tok[me]--;
  if (S.keep) hit.r[me] = hit.r[me].concat([card]);
  const miss = copy(); spent(miss); if (token) miss.tok[me]--; miss.life[me] -= back; miss.life[foe] -= Math.floor((S.split ? (wound ? S.wgraze : 0) : S.graze) * dmg);
  return [[p, next(hit, me)], [1 - p, next(miss, me)]];
}
export function step(st, act, rand) { const outs = outcomes(st, act); let x = rand(); for (const [p, s] of outs) { x -= p; if (x < 0) return s; } return outs[outs.length - 1][1]; }

const threat = (st, r) => st.r[r].reduce((s, c) => s + c[0], 0);
function worth(st, me) {
  const foe = other(me);
  if (st.over) return (st.win === me ? 100 : st.win === foe ? -100 : 0) + st.life[me] - st.life[foe];
  return st.life[me] - st.life[foe] + S.w * (threat(st, me) - threat(st, foe)) + S.tokVal * (st.tok[me] - st.tok[foe]);
}
function greedy(st, me) {
  let best = null, top = -Infinity;
  for (const act of actions(st)) {
    let v = st.decider === st.who ? S.w * act[0][0] : 0; // the card that shoots is spent whatever the choice
    for (const [p, s] of outcomes(st, act)) v += p * (s.pick ? worth(s, me) : worth(s, me));
    if (v > top) { top = v; best = act; }
  }
  return best;
}
// "always the lowest DEF": the strongest card of the hand on the weakest shield, never forced; a defender hides behind its best shield
function lowdef(st, me) {
  const acts = actions(st).filter((a) => !a[2] && (a[1] == null || st.pick || (!!a[3] === S.split && !!a[4] === st.tok[me] > 0)));
  if (st.pick) return acts.reduce((b, a) => (a[1][1] > b[1][1] ? a : b));
  return acts.reduce((b, a) => { const ka = [a[1] ? -a[1][1] : 0, a[0][0]], kb = [b[1] ? -b[1][1] : 0, b[0][0]]; return ka[0] > kb[0] || (ka[0] === kb[0] && ka[1] > kb[1]) ? a : b; });
}
function randomly(st, me, rand) { const acts = actions(st); return acts[Math.floor(rand() * acts.length)]; }
function finish(st, rand) { while (!st.over) st = step(st, greedy(st, st.decider), rand); return st; }
// plays every option out, both sides then following the one-step player
function planner(st, me, rand) {
  const acts = actions(st), seeds = Array.from({ length: S.rollouts }, () => Math.floor(rand() * 2 ** 31));
  let best = null, top = -Infinity;
  for (const act of acts) {
    let v = 0;
    for (const seed of seeds) { const r = lcg(seed), end = finish(step(st, act, r), r); v += (end.win === me ? 1 : end.win === 0.5 ? 0.5 : 0) + (end.life[me] - end.life[other(me)]) / 20; }
    if (v > top) { top = v; best = act; }
  }
  return best;
}
function lcg(seed) { let a = seed >>> 0; return () => { a = (Math.imul(a, 1664525) + 1013904223) >>> 0; return a / 4294967296; }; }
export const POLICIES = { random: randomly, lowdef, greedy, planner };

// 1 the first deck wins, 0 it loses, 0.5 a draw. info: shots, ko, first (did the first shooter win), choices and offLowest (shots not aimed at the lowest DEF)
export function duel(deckA, deckB, polA, polB, rand, info) {
  const first = rand() < 0.5 ? 0 : 1, pols = [polA, polB];
  let st = start(deckA, deckB, first), shots = 0, choices = 0, off = 0, wounds = 0, aimed = 0;
  while (!st.over) {
    const me = st.decider, act = POLICIES[pols[me]](st, me, rand);
    if (act[1] && (st.pick || !S.block)) {
      const row = front(st, other(st.who)).map((c) => c[1]);
      if (row.length > 1 && Math.min(...row) !== Math.max(...row)) { choices++; if (act[1][1] !== Math.min(...row)) off++; }
    }
    if (act[1] !== undefined) shots++;
    if (act[1]) { aimed++; if (act[3]) wounds++; }
    st = step(st, act, rand);
  }
  if (info) Object.assign(info, { shots, ko: st.life[0] <= 0 || st.life[1] <= 0, first: st.win === first ? 1 : st.win === 0.5 ? 0.5 : 0, choices, off, wounds, aimed });
  return st.win === 0.5 ? 0.5 : st.win === 0 ? 1 : 0;
}
export function score(deckA, deckB, n, rand, pol = 'greedy') { let s = 0; for (let i = 0; i < n; i++) s += duel(deckA, deckB, pol, pol, rand); return s / n; }
