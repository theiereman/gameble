// Lanes duel, fast: rules, two players (greedy, reader), and a deck-vs-deck score. A card is [atq, def]; a deck is 8 cards in queue order.
export const R = { life: 60, turns: 4, cap: 3, lanes: 3, perTurn: 2, hand: 4, budget: 90, atqMax: 10, defMax: 5, weight: 0.7, fp: 100,
  // variants under test
  defMul: 1,
  energy: null,  // points a player may spend each turn, a card costing atq + def
  once: false,   // a card strikes only on the turn it lands; its DEF stays
  costPow: 1,
  shuffle: false, // the queue is shuffled before each duel
  // deck-building limits under test (0: no limit)
  defCost: 1,   // budget points a point of DEF costs
  maxSame: 0,   // cards allowed with the same ATQ
  samePair: 0 }; // cards allowed with the same ATQ and DEF

export function rng(seed) { let a = seed >>> 0; return () => { a |= 0; a = (a + 0x6D2B79F5) | 0; let t = Math.imul(a ^ (a >>> 15), 1 | a); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; }; }

const price = (c) => c[0] + c[1];
function side(deck) { return { e: Infinity, hand: deck.slice(0, R.hand), queue: deck.slice(R.hand), a: [0, 0, 0], d: [0, 0, 0], n: [0, 0, 0], life: R.life }; }

function actions(s) {
  const out = [], h = s.hand.length;
  if (!h) return [null];
  if (h === 1 || R.energy) for (let i = 0; i < h; i++) if (price(s.hand[i]) <= s.e) for (let l = 0; l < 3; l++) if (s.n[l] < R.cap) out.push([i, l, -1, -1]);
  if (h > 1) for (let i = 0; i < h; i++) for (let j = i + 1; j < h; j++) {
    if (price(s.hand[i]) + price(s.hand[j]) > s.e) continue;
    for (let li = 0; li < 3; li++) for (let lj = 0; lj < 3; lj++) {
      if (s.n[li] + 1 + (lj === li ? 1 : 0) > R.cap || s.n[lj] + 1 > R.cap) continue;
      out.push([i, li, j, lj]);
    }
  }
  return out.length ? out : [null];
}
// lane sums after an action, as [a0,a1,a2,d0,d1,d2]
function after(s, act) {
  const v = [s.a[0], s.a[1], s.a[2], s.d[0], s.d[1], s.d[2]];
  if (act) { const c = s.hand[act[0]]; v[act[1]] += c[0]; v[3 + act[1]] += c[1]; if (act[2] >= 0) { const e = s.hand[act[2]]; v[act[3]] += e[0]; v[3 + act[3]] += e[1]; } }
  return v;
}
// returns [myLife, foeLife, over]
function strike(m, t, A, B) {
  for (let l = 0; l < 3; l++) {
    t -= Math.max(0, A[l] - B[3 + l] * R.defMul);
    m -= Math.max(0, B[l] - A[3 + l] * R.defMul);
    if (m <= 0 || t <= 0) return [m, t, true];
  }
  return [m, t, false];
}
function perTurn(A, B) { let s = 0; for (let l = 0; l < 3; l++) s += Math.max(0, A[l] - B[3 + l] * R.defMul) - Math.max(0, B[l] - A[3 + l] * R.defMul); return s; }
// in the once variant only the ATQ landed this turn strikes
function fresh(s, V) { return R.once ? [V[0] - s.a[0], V[1] - s.a[1], V[2] - s.a[2], V[3], V[4], V[5]] : V; }
function worth(me, foe, A, B, left) {
  const [m, t, over] = strike(me.life, foe.life, fresh(me, A), fresh(foe, B));
  if (over) return (m > t ? 1000 : m < t ? -1000 : 0) + m - t;
  if (R.once) return m - t + R.weight * (A[3] + A[4] + A[5] - B[3] - B[4] - B[5]) * left / R.turns;
  return m - t + R.weight * left * perTurn(A, B);
}
function greedy(me, foe, left, rand) {
  const B = after(foe, null);
  let best = null, top = -Infinity;
  for (const act of actions(me)) { const w = worth(me, foe, after(me, act), B, left) + rand() * 1e-3; if (w > top) { top = w; best = act; } }
  return best;
}
function randomly(me, foe, left, rand) { const acts = actions(me); return acts[Math.floor(rand() * acts.length)]; }
// both readers: one matrix, the two mixed strategies of fictitious play
function readBoth(x, y, left, rand) {
  const rows = actions(x), cols = actions(y), RA = rows.map((a) => after(x, a)), CB = cols.map((b) => after(y, b));
  const M = RA.map((A) => CB.map((B) => worth(x, y, A, B, left)));
  const rc = new Array(rows.length).fill(0), cc = new Array(cols.length).fill(0), rg = new Array(rows.length).fill(0), cl = new Array(cols.length).fill(0);
  let r = 0, c = 0;
  for (let it = 0; it < R.fp; it++) {
    rc[r]++; cc[c]++;
    for (let i = 0; i < rows.length; i++) rg[i] += M[i][c];
    const row = M[r]; for (let j = 0; j < cols.length; j++) cl[j] += row[j];
    r = 0; for (let i = 1; i < rows.length; i++) if (rg[i] > rg[r]) r = i;
    c = 0; for (let j = 1; j < cols.length; j++) if (cl[j] < cl[c]) c = j;
  }
  const draw = (counts) => { let p = rand() * R.fp; for (let i = 0; i < counts.length; i++) { p -= counts[i]; if (p < 0) return i; } return counts.length - 1; };
  return [rows[draw(rc)], cols[draw(cc)]];
}
function reader(me, foe, left, rand) { return readBoth(me, foe, left, rand)[0]; }
export const POLICIES = { greedy, reader, random: randomly };

function put(s, act) {
  if (!act) return;
  const ids = act[2] >= 0 ? [[act[0], act[1]], [act[2], act[3]]] : [[act[0], act[1]]];
  for (const [i, l] of ids) { const c = s.hand[i]; s.a[l] += c[0]; s.d[l] += c[1]; s.n[l]++; }
  s.hand = s.hand.filter((_, i) => i !== act[0] && i !== act[2]);
  const draw = Math.min(R.hand - s.hand.length, s.queue.length, R.perTurn);
  for (let k = 0; k < draw; k++) s.hand.push(s.queue.shift());
}
// 1 the first deck wins, 0 it loses, 0.5 a draw; info.turn is the last turn played
export function duel(deckA, deckB, polA, polB, rand, info) {
  const mixed = (deck) => { const d = deck.slice(); for (let i = d.length - 1; i > 0; i--) { const j = Math.floor(rand() * (i + 1)); [d[i], d[j]] = [d[j], d[i]]; } return d; };
  const x = side(R.shuffle ? mixed(deckA) : deckA), y = side(R.shuffle ? mixed(deckB) : deckB);
  for (let turn = 0; turn < R.turns; turn++) {
    const left = R.turns - turn - 1;
    let ax, ay;
    if (R.energy) x.e = y.e = R.energy[turn];
    const bx = [...x.a, ...x.d], by = [...y.a, ...y.d];
    if (polA === 'reader' && polB === 'reader') [ax, ay] = readBoth(x, y, left, rand);
    else { ax = POLICIES[polA](x, y, left, rand); ay = POLICIES[polB](y, x, left, rand); }
    put(x, ax); put(y, ay);
    const nx = [...x.a, ...x.d], ny = [...y.a, ...y.d];
    if (R.once) for (let l = 0; l < 3; l++) { nx[l] -= bx[l]; ny[l] -= by[l]; }
    const [m, t, over] = strike(x.life, y.life, nx, ny);
    x.life = m; y.life = t;
    if (info) { info.turn = turn + 1; info.ko = over; }
    if (over) break;
  }
  return x.life > y.life ? 1 : x.life < y.life ? 0 : 0.5;
}
export function score(deckA, deckB, n, rand, pol = 'reader') { let s = 0; for (let i = 0; i < n; i++) s += duel(deckA, deckB, pol, pol, rand); return s / n; }

export const cost = (deck) => deck.reduce((s, c) => s + Math.round(Math.pow(c[0] + R.defCost * c[1], R.costPow)), 0);
// how far a deck is from legal: points over budget plus cards over each limit
export function faults(deck) {
  let f = Math.max(0, cost(deck) - R.budget);
  for (const [limit, key] of [[R.maxSame, (c) => c[0]], [R.samePair, (c) => c[0] * 100 + c[1]]]) {
    if (!limit) continue;
    const seen = {};
    for (const c of deck) { const k = key(c); seen[k] = (seen[k] || 0) + 1; if (seen[k] > limit) f++; }
  }
  return f;
}
// moves points between cards, never raising the faults, until the deck is legal; null when it cannot
export function repaired(deck, rand) {
  const d = deck.map((c) => c.slice());
  for (let guard = 0, f = faults(d); f > 0; guard++) {
    if (guard > 20000) return null;
    const i = Math.floor(rand() * 8), j = Math.floor(rand() * 8), k = rand() < 0.5 ? 0 : 1;
    if (i === j || d[i][k] + 1 > (k ? R.defMax : R.atqMax) || d[j][k] - 1 < 1) continue;
    d[i][k]++; d[j][k]--;
    const g = faults(d);
    if (g > f) { d[i][k]--; d[j][k]++; } else f = g;
  }
  return d;
}
export function randomDeck(rand) { for (;;) { const d = repaired(rawDeck(rand), rand); if (d) return d; } }
function rawDeck(rand) {
  const deck = Array.from({ length: 8 }, () => [1 + Math.floor(rand() * R.atqMax), 1 + Math.floor(rand() * R.defMax)]);
  for (let guard = 0; (cost(deck) > R.budget || cost(deck) < R.budget - (R.costPow === 1 ? 0 : 6)) && guard < 5000; guard++) {
    const c = deck[Math.floor(rand() * 8)], k = rand() < 0.5 ? 0 : 1, up = cost(deck) < R.budget ? 1 : -1, v = c[k] + up;
    if (v >= 1 && v <= (k ? R.defMax : R.atqMax)) c[k] = v;
  }
  return deck;
}
export function mutate(deck, rand) { for (let tries = 0; tries < 40; tries++) { const d = rawMutate(deck, rand); if (!faults(d)) return d; } return deck.map((c) => c.slice()); }
function rawMutate(deck, rand) {
  const d = deck.map((c) => c.slice()), kind = rand();
  if (kind < 0.25) { const i = Math.floor(rand() * 8), j = Math.floor(rand() * 8); [d[i], d[j]] = [d[j], d[i]]; return d; }
  const moves = 1 + Math.floor(rand() * 3);
  for (let m = 0; m < moves; m++) for (let guard = 0; guard < 50; guard++) {
    const i = Math.floor(rand() * 8), j = Math.floor(rand() * 8), ki = rand() < 0.5 ? 0 : 1, kj = rand() < 0.5 ? 0 : 1;
    if (i === j && ki === kj) continue;
    if (d[i][ki] + 1 > (ki ? R.defMax : R.atqMax) || d[j][kj] - 1 < 1) continue;
    d[i][ki]++; d[j][kj]--;
    if (cost(d) > R.budget) { d[i][ki]--; d[j][kj]++; continue; }
    break;
  }
  return d;
}
export const show = (deck) => deck.map((c) => c[0] + '/' + c[1]).join(' ');
export const shape = (deck) => { const a = deck.reduce((s, c) => s + c[0], 0), d = deck.reduce((s, c) => s + c[1], 0); return 'ATQ ' + a + ' DEF ' + d; };
// Mixed strategy of the symmetric game "pick a deck", by fictitious play on win rate - 0.5
export function nash(W) {
  const n = W.length, counts = new Array(n).fill(0), gain = new Array(n).fill(0);
  let pick = 0;
  for (let it = 0; it < 200000; it++) { counts[pick]++; for (let i = 0; i < n; i++) gain[i] += W[i][pick] - 0.5; pick = 0; for (let i = 1; i < n; i++) if (gain[i] > gain[pick]) pick = i; }
  return counts.map((c) => c / 200000);
}
// The same for two sides that do not hold the same decks: W[i][j] is the win rate of row i over column j.
// Returns the row mix, the column mix and the row side's win rate when both play their mix.
export function nash2(W) {
  const n = W.length, m = W[0].length, rows = new Array(n).fill(0), cols = new Array(m).fill(0), gain = new Array(n).fill(0), loss = new Array(m).fill(0), IT = 200000;
  let r = 0, c = 0;
  for (let it = 0; it < IT; it++) {
    rows[r]++; cols[c]++;
    for (let i = 0; i < n; i++) gain[i] += W[i][c];
    for (let j = 0; j < m; j++) loss[j] += W[r][j];
    r = 0; for (let i = 1; i < n; i++) if (gain[i] > gain[r]) r = i;
    c = 0; for (let j = 1; j < m; j++) if (loss[j] < loss[c]) c = j;
  }
  const rowMix = rows.map((x) => x / IT), colMix = cols.map((x) => x / IT);
  return { rowMix, colMix, value: rowMix.reduce((s, p, i) => s + p * colMix.reduce((t, q, j) => t + q * W[i][j], 0), 0) };
}
