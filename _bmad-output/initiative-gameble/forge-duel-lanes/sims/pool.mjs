// Decks limited to the cards that exist, or to the cards a player owns. A pool card is [atq, def, game]: a deck never holds a game twice.
// The catalogue comes from catalogue_pairs.json (bin/rails runner catalogue_export.rb); a collection is drawn from it pack by pack.
import fs from 'node:fs';
import { R, cost, faults, rng } from './sim.mjs';

// the regular pack of the game: 5 cards, each drawing its rarity then a card of that rarity; out of 10,000
const PACK = 5, ODDS = { 1: 7600, 2: 1900, 3: 430, 4: 65, 5: 5 };
// the tenth pack holds a rare or better when the first ten held none
const GUARANTEE = { 3: 8600, 4: 1300, 5: 100 }, GUARANTEED_PACK = 10, RARE = 3;
// the daily bonus pack and the pack of the day's first duel won: 3 cards each
const DAILY_PACK = 3, DAILY_ODDS = { 2: 7000, 3: 2400, 4: 500, 5: 100 };
export const STYLE_WIDTH = 2; // a style holds the decks whose DEF total is within 2 of its own: the seven styles share out every deck
export const SIZE = 8;

// reading: 'derived' (today's publishing code on the real Steam figures) or 'stored' (what the local rows hold)
// scale: each game counted that many times, to reach the size of a full import without changing how the pairs spread
// without: pairs left out, as '10/1,9/1', to see what a pair weighs
export function catalogue(file, reading = 'derived', scale = 1, without = '') {
  const out = without.split(',').filter(Boolean), rows = JSON.parse(fs.readFileSync(file, 'utf8'))[reading].filter(([atq, def]) => !out.includes(atq + '/' + def)), cards = [];
  for (let copy = 0; copy < scale; copy++) rows.forEach(([atq, def, tier], i) => cards.push({ card: [atq, def, copy * rows.length + i], tier }));
  const tiers = {};
  for (const c of cards) (tiers[c.tier] ||= []).push(c);
  return { cards, tiers, all: cards.map((c) => c.card) };
}
function tier(odds, rand) {
  let roll = Math.floor(rand() * 10000);
  for (const t of Object.keys(odds).map(Number).sort((a, b) => a - b)) { roll -= odds[t]; if (roll < 0) return t; }
  throw new Error('odds sum to less than 10000');
}
const drawn = (cat, odds, rand) => { const of = cat.tiers[tier(odds, rand)]; return of[Math.floor(rand() * of.length)]; };
// the distinct games of `size` cards drawn from regular packs, plus `days` days of the two daily packs
export function collection(cat, size, rand, days = 0) {
  const packs = Array.from({ length: Math.ceil(size / PACK) }, () => Array.from({ length: PACK }, () => drawn(cat, ODDS, rand)));
  if (packs.length >= GUARANTEED_PACK && !packs.slice(0, GUARANTEED_PACK).flat().some((c) => c.tier >= RARE)) packs[GUARANTEED_PACK - 1][Math.floor(rand() * PACK)] = drawn(cat, GUARANTEE, rand);
  const cards = packs.flat().slice(0, size);
  for (let n = 0; n < days * 2 * DAILY_PACK; n++) cards.push(drawn(cat, DAILY_ODDS, rand));
  return [...new Map(cards.map((c) => [c.card[2], c.card])).values()];
}
// every pair of the pool, as often as a deck could want it
export function anyCopies(pool) {
  const pairs = [...new Map(pool.map((c) => [c[0] * 100 + c[1], c])).values()];
  return pairs.flatMap((c, i) => Array.from({ length: SIZE }, (_, k) => [c[0], c[1], i * SIZE + k]));
}
// The card pools a run asked for, one a side: none (any pair, as the study measured), one (everybody builds from the same cards)
// or two (each side its own collection). CARDS=file [OWNED=n | OWNED=n,m] [COPIES=any] [SCALE=k] [READING=stored] [DAILY=days] [DRAW=seed]
// [WITHOUT=10/1,9/1]
export function poolsFromEnv(env = process.env) {
  if (!env.CARDS) return [];
  const cat = catalogue(env.CARDS, env.READING || 'derived', Number(env.SCALE || 1), env.WITHOUT);
  const rand = rng(Number(env.DRAW || env.SEED || 1) * 7919 + 13), copies = env.COPIES === 'any' ? anyCopies : (pool) => pool;
  if (!env.OWNED) return [copies(cat.all)];
  const sizes = env.OWNED.split(',').map(Number), days = (env.DAILY || '0').split(',').map(Number);
  return (sizes.length === 1 ? [sizes[0], sizes[0]] : sizes).map((size, side) => copies(size ? collection(cat, size, rand, days[side] ?? days[0]) : cat.all));
}
export const describe = (pool) => `${pool.length} cards, ${new Set(pool.map((c) => c[0] * 100 + c[1])).size} pairs, ${pool.filter((c) => c[0] === 10).length} of ATQ 10`;

const price = (card) => cost([card]);
const defence = (deck) => deck.reduce((s, c) => s + c[1], 0);
const apart = (a, b) => Math.abs(a[0] - b[0]) + Math.abs(a[1] - b[1]);
// how far a deck is from legal and from its style (def: the style's DEF total, null for any deck)
const miss = (deck, def) => faults(deck) + (def == null ? 0 : Math.max(0, Math.abs(defence(deck) - def) - STYLE_WIDTH));
// the pool by pair: two cards of the same pair are the same card to a deck
const INDEX = new WeakMap();
function pairsOf(pool) {
  if (!INDEX.has(pool)) { const by = new Map(); for (const c of pool) { const k = c[0] * 100 + c[1]; if (!by.has(k)) by.set(k, []); by.get(k).push(c); } INDEX.set(pool, [...by.values()]); }
  return INDEX.get(pool);
}
const spare = (cards, deck) => cards.find((c) => !deck.some((held) => held && held[2] === c[2]));
// every trade of one card of the deck for a pair of the pool it can still take, as [slot, card]
function trades(deck, pool) {
  const out = [];
  for (const cards of pairsOf(pool)) { const c = spare(cards, deck); if (c) for (let i = 0; i < SIZE; i++) if (apart(c, deck[i])) out.push([i, c]); }
  return out;
}
// the lowest by `rank` (an array compared in order, null to leave the item out), ties broken at random
const before = (a, b) => { for (let k = 0; k < a.length; k++) if (a[k] !== b[k]) return a[k] < b[k]; return false; };
function lowest(items, rank, rand) {
  let best = null, top = null;
  for (const item of items) {
    const r = rank(item);
    if (!r) continue;
    r.push(rand());
    if (!top || before(r, top)) { top = r; best = item; }
  }
  return best;
}
const traded = (deck, [slot, card]) => deck.map((c, i) => (i === slot ? card : c));
// the cheapest 8 cards whose DEF total is in the style, or null: says for sure whether a pool can field a style
function cheapest(pool, def) {
  const top = SIZE * R.defMax, best = Array.from({ length: SIZE + 1 }, () => new Array(top + 1).fill(null));
  best[0][0] = { spent: 0, cards: [] };
  for (const c of pairsOf(pool).flatMap((cards) => cards.slice(0, SIZE))) for (let n = SIZE - 1; n >= 0; n--) for (let d = top - c[1]; d >= 0; d--) {
    const from = best[n][d];
    if (!from) continue;
    const to = best[n + 1][d + c[1]], spent = from.spent + price(c);
    if (!to || spent < to.spent) best[n + 1][d + c[1]] = { spent, cards: from.cards.concat([c]) };
  }
  const full = best[SIZE].filter((s, d) => s && (def == null || Math.abs(d - def) <= STYLE_WIDTH)).sort((a, b) => a.spent - b.spent)[0];
  return full && !miss(full.cards, def) ? full.cards.slice() : null;
}
// The pool's nearest deck to a wanted one (8 pairs, as the study builds them), legal, in its style, and spending what the pool allows;
// null when the pool cannot field the style. With every pair in the pool it is the wanted deck itself.
export function dealt(pool, rand, wanted, def = null) {
  if (!wanted || pool.length < SIZE) return null;
  let deck = [];
  for (const want of wanted) {
    const cards = lowest(pairsOf(pool), (of) => (spare(of, deck) ? [apart(of[0], want)] : null), rand);
    if (!cards) return null;
    deck.push(spare(cards, deck));
  }
  for (let m = miss(deck, def), guard = 0; m > 0; guard++) {
    const step = guard < 200 && lowest(trades(deck, pool), (t) => { const g = miss(traded(deck, t), def); return g < m ? [g, apart(t[1], deck[t[0]])] : null; }, rand);
    if (!step) { deck = cheapest(pool, def); break; }
    deck = traded(deck, step); m = miss(deck, def);
  }
  return deck && topped(deck, pool, rand, def);
}
// the deck trading up, by the smallest steps, until no card of the pool fits any more: the study's decks always spend their budget
function topped(deck, pool, rand, def) {
  for (;;) {
    const step = lowest(trades(deck, pool), (t) => (price(t[1]) > price(deck[t[0]]) && !miss(traded(deck, t), def) ? [apart(t[1], deck[t[0]])] : null), rand);
    if (!step) return deck;
    deck = traded(deck, step);
  }
}
// The deck with points moved as the study moves them: one card traded for a close one, or two cards, one up and one down,
// then topped up again.
export function swapped(deck, pool, rand, def = null) {
  if (!R.shuffle && rand() < 0.25) { const d = deck.slice(), i = Math.floor(rand() * SIZE), j = Math.floor(rand() * SIZE); [d[i], d[j]] = [d[j], d[i]]; return d; }
  for (let tries = 0; tries < 40; tries++) {
    let d = deck;
    for (let moves = 1 + Math.floor(rand() * 2); moves > 0; moves--) {
      const far = rand(), reach = far < 0.65 ? 2 : far < 0.9 ? 4 : 99, close = (t) => apart(t[1], d[t[0]]) <= reach, pick = (list) => list[Math.floor(rand() * list.length)];
      const up = pick(trades(d, pool).filter((t) => close(t) && price(t[1]) >= price(d[t[0]])));
      if (up) d = traded(d, up);
      const down = pick(trades(d, pool).filter((t) => close(t) && (!up || t[0] !== up[0]) && price(t[1]) <= price(d[t[0]])));
      if (down && (!up || rand() < 0.8)) d = traded(d, down);
    }
    if (d !== deck && !miss(d, def)) return topped(d, pool, rand, def);
  }
  return deck.slice();
}
