"""Deck budget: which cap on a deck's total ATQ+DEF lets a 150-card newcomer win about 40 %
against an established collection at equal skill?

Inputs (exported read-only from production, kept out of the repo):
  catalog.csv   id, season_id, rarity, review_count, rating
  holdings.csv  player_id, card_season_id   (editions held, quantity > 0)

ATQ and DEF are deciles (midrank) of the review count and the rating in the season catalog.
A newcomer pulls 150 cards: a tier at the drop odds, then a card uniformly within it.
A veteran is a real collection of at least the median size. Each side builds the game's three
decks (3, 4 or 5 shields, the rest hitters) at their best within the budget, shields first, and
plays one at random each duel.
Rules and players as order_sim.py; the second shooter has 11 life, the first 12.

  python3 budget_sim.py catalog.csv holdings.csv
"""
import csv
import random

import numpy as np
import sys
from bisect import bisect_left, bisect_right
from collections import defaultdict
from multiprocessing import Pool

from order_sim import INSTINCT, PLANNER, RULES, play, score

DROP_ODDS = {1: 0.76, 2: 0.19, 3: 0.043, 4: 0.0065, 5: 0.0005}
PULLS, LIFE, FIRST_EXTRA = 150, 12, -1
BUDGETS = (70, 80, 88, 96, 104, 112, 120, 130, 140, 160)


def deciles(values):
    ordered = sorted(values)
    n = len(ordered)

    def decile(v):
        below, upto = bisect_left(ordered, v), bisect_right(ordered, v)
        return min(10, int((below + (upto - below) / 2) / n * 10) + 1)

    return [decile(v) for v in values]


def load(catalog_path, holdings_path):
    rows = [r for r in csv.reader(open(catalog_path)) if len(r) == 5 and r[0].isdigit()]
    atq = deciles([int(r[3]) for r in rows])
    dfn = deciles([float(r[4]) for r in rows])
    cards = {int(r[0]): (atq[i], dfn[i], int(r[2])) for i, r in enumerate(rows)}
    by_tier = defaultdict(list)
    for a, d, tier in cards.values():
        by_tier[tier].append((a, d))
    held = defaultdict(list)
    for r in csv.reader(open(holdings_path)):
        if len(r) == 2 and r[0].isdigit() and int(r[1]) in cards:
            a, d, _ = cards[int(r[1])]
            held[r[0]].append((a, d))
    sizes = sorted(len(c) for c in held.values())
    median = sizes[len(sizes) // 2]
    veterans = [c for c in held.values() if len(c) >= median]
    return dict(by_tier), veterans, median


def newcomer(rng, by_tier):
    tiers, weights = zip(*DROP_ODDS.items())
    pulled = {}
    for _ in range(PULLS):
        tier = rng.choices(tiers, weights)[0]
        k = rng.randrange(len(by_tier[tier]))
        pulled[(tier, k)] = by_tier[tier][k]
    return list(pulled.values())


RECIPES = {"stars": (3, 5), "cultes": (5, 3), "equilibre": (4, 4)}  # shields, hitters


def build(collection, recipe, budget, rng):
    """Best deck within budget: maximise DEF over the shields and ATQ over the hitters
    (ties: the other stat), by dynamic programming over (shields, hitters, cost)."""
    shields, hitters = RECIPES[recipe]
    counts = defaultdict(int)
    for card in collection:
        counts[card] += 1
    items = [card for card, k in counts.items() if card[0] + card[1] <= budget for _ in range(min(k, max(shields, hitters)))]
    rng.shuffle(items)
    table = np.full((shields + 1, hitters + 1, budget + 1), -np.inf)
    table[0, 0, 0] = 0.0
    taken = []
    for a, d in items:
        cost = a + d
        mark = np.zeros(table.shape, dtype=np.int8)
        for s in range(shields, -1, -1):
            for h in range(hitters, -1, -1):
                for role, ds, dh, value in ((1, 1, 0, d * 100 + a), (2, 0, 1, a * 100 + d)):
                    if s < ds or h < dh:
                        continue
                    candidate = table[s - ds, h - dh, : budget + 1 - cost] + value
                    better = candidate > table[s, h, cost:]
                    table[s, h, cost:][better] = candidate[better]
                    mark[s, h, cost:][better] = role
        taken.append(mark)
    final = table[shields, hitters]
    c = int(np.argmax(final))
    if final[c] == -np.inf:
        return None
    s, h, deck = shields, hitters, []
    for (a, d), mark in zip(reversed(items), reversed(taken)):
        role = mark[s, h, c]
        if role:
            deck.append((a, d))
            s, h, c = s - (role == 1), h - (role == 2), c - (a + d)
    return sorted(deck, key=RULES["shields_first"]) if len(deck) == 8 else None


def build_pool(task):
    collection, budget, seed = task
    rng = random.Random(seed)
    return [deck for recipe in RECIPES if (deck := build(collection, recipe, budget, rng))]


def chunk(task):
    players, seed, n, new_pool, old_pool, *rest = task
    life = rest[0] if rest else LIFE
    rng = random.Random(seed)
    win = 0.0
    for g in range(n):
        new, old = rng.choice(rng.choice(new_pool)), rng.choice(rng.choice(old_pool))
        w, _, _ = play([new, old], players, life, FIRST_EXTRA, rng, g % 2)
        win += score(w)
    return win, n


if __name__ == "__main__":
    by_tier, veterans, median = load(sys.argv[1], sys.argv[2])
    rng = random.Random(1)
    newcomers = [newcomer(rng, by_tier) for _ in range(300)]
    print(f"veterans: {len(veterans)} collections of {median}+ editions; newcomers: 300 of {PULLS} pulls")
    n = 48000
    with Pool(12) as pool:
        for budget in BUDGETS:
            old_pool = [d for d in pool.map(build_pool, [(c, budget, 7) for c in veterans]) if d]
            new_pool = [d for d in pool.map(build_pool, [(c, budget, 7) for c in newcomers]) if d]
            line = f"  budget {budget:>3}"
            for label, players in (("planners", (PLANNER, PLANNER)), ("instinct", (INSTINCT, INSTINCT))):
                parts = pool.map(chunk, [(players, 900 + k, n // 12, new_pool, old_pool) for k in range(12)])
                win, total = (sum(p[i] for p in parts) for i in range(2))
                line += f" | newcomer vs veteran, both {label} {win / total:.3f}"
            example = old_pool[0][-1]
            print(line + f" | a veteran deck {example} cost {sum(a + d for a, d in example)}", flush=True)


def feel_chunk(task):
    seed, n, pool_a, pool_b, *rest = task
    life = rest[0] if rest else LIFE
    rng = random.Random(seed)
    first_win = ko = draws = shots = 0.0
    for g in range(n):
        a, b = rng.choice(rng.choice(pool_a)), rng.choice(rng.choice(pool_b))
        first = g % 2
        w, s, k = play([a, b], (PLANNER, PLANNER), life, FIRST_EXTRA, rng, first)
        first_win += 0.5 if w is None else float(w == first)
        ko += k
        draws += w is None
        shots += s
    return first_win, ko, draws, shots, n


def feel(catalog_path, holdings_path, budgets):
    """Game feel between real decks: KO, draws, shots and the first shooter, planners."""
    by_tier, veterans, _ = load(catalog_path, holdings_path)
    rng = random.Random(1)
    newcomers = [newcomer(rng, by_tier) for _ in range(300)]
    n = 24000
    with Pool(12) as pool:
        for budget in budgets:
            old_pool = [d for d in pool.map(build_pool, [(c, budget, 7) for c in veterans]) if d]
            new_pool = [d for d in pool.map(build_pool, [(c, budget, 7) for c in newcomers]) if d]
            line = f"  budget {budget:>3}"
            for label, pa, pb in (("veteran mirror", old_pool, old_pool), ("newcomer mirror", new_pool, new_pool)):
                parts = pool.map(feel_chunk, [(950 + k, n // 12, pa, pb) for k in range(12)])
                fw, ko, dr, sh, total = (sum(p[i] for p in parts) for i in range(5))
                line += f" | {label}: first {fw / total:.3f} KO {ko / total:.2f} draw {dr / total:.3f} shots {sh / total:.1f}"
            print(line, flush=True)


def life_sweep(catalog_path, holdings_path, lives, budget=160):
    """No cap (160 is 8 cards at 10/10): newcomer win rate and game feel by first shooter's life."""
    for life in lives:
        print(f"\n== first shooter {life} life, second {life - 1}, budget {budget}", flush=True)
        by_tier, veterans, _ = load(catalog_path, holdings_path)
        rng = random.Random(1)
        newcomers = [newcomer(rng, by_tier) for _ in range(300)]
        with Pool(12) as pool:
            old_pool = [d for d in pool.map(build_pool, [(c, budget, 7) for c in veterans]) if d]
            new_pool = [d for d in pool.map(build_pool, [(c, budget, 7) for c in newcomers]) if d]
            for label, players in (("planners", (PLANNER, PLANNER)), ("instinct", (INSTINCT, INSTINCT))):
                parts = pool.map(chunk, [(players, 900 + k, 2000, new_pool, old_pool, life) for k in range(12)])
                print(f"  newcomer vs veteran, both {label}: {sum(p[0] for p in parts) / sum(p[1] for p in parts):.3f}", flush=True)
            for label, pa, pb in (("veteran mirror", old_pool, old_pool), ("newcomer mirror", new_pool, new_pool)):
                parts = pool.map(feel_chunk, [(950 + k, 2000, pa, pb, life) for k in range(12)])
                fw, ko, dr, sh, total = (sum(p[i] for p in parts) for i in range(5))
                print(f"  {label}: first {fw / total:.3f} KO {ko / total:.2f} draw {dr / total:.3f} shots {sh / total:.1f}", flush=True)


def skill_chunk(task):
    seed, n, deck_pool, life = task
    rng = random.Random(seed)
    win = shots = 0.0
    for g in range(n):
        a, b = rng.choice(rng.choice(deck_pool)), rng.choice(rng.choice(deck_pool))
        w, s, _ = play([a, b], (PLANNER, INSTINCT), life, FIRST_EXTRA, rng, g % 2)
        win += score(w)
        shots += s
    return win, n


def skill(catalog_path, holdings_path, setups):
    """Planner against instinct on real decks, veterans and newcomers, per (budget, first shooter's life)."""
    by_tier, veterans, _ = load(catalog_path, holdings_path)
    rng = random.Random(1)
    newcomers = [newcomer(rng, by_tier) for _ in range(300)]
    with Pool(12) as pool:
        for budget, life in setups:
            line = f"  budget {budget:>3}, first shooter {life} life"
            for label, cols in (("veterans", veterans), ("newcomers", newcomers)):
                decks = [d for d in pool.map(build_pool, [(c, budget, 7) for c in cols]) if d]
                parts = pool.map(skill_chunk, [(970 + k, 2000, decks, life) for k in range(12)])
                line += f" | {label}: planner vs instinct {sum(p[0] for p in parts) / sum(p[1] for p in parts):.3f}"
            print(line, flush=True)


def tune_chunk(task):
    params, seed, n, deck_pool, life = task
    rng = random.Random(seed)
    win = 0.0
    for g in range(n):
        a, b = rng.choice(rng.choice(deck_pool)), rng.choice(rng.choice(deck_pool))
        w, _, _ = play([a, b], (("skilled", params), INSTINCT), life, FIRST_EXTRA, rng, g % 2)
        win += score(w)
    return win / n


def retune(catalog_path, holdings_path, setups):
    """Grid-search the planner's weights on real decks, then check the best on fresh duels."""
    from study import GRID
    by_tier, veterans, _ = load(catalog_path, holdings_path)
    rng = random.Random(1)
    newcomers = [newcomer(rng, by_tier) for _ in range(300)]
    with Pool(12) as pool:
        for budget, life in setups:
            old = [d for d in pool.map(build_pool, [(c, budget, 7) for c in veterans]) if d]
            new = [d for d in pool.map(build_pool, [(c, budget, 7) for c in newcomers]) if d]
            scores = pool.map(tune_chunk, [(p, 7, 3000, old + new, life) for p in GRID])
            best = max(zip(scores, GRID))[1]
            check = {label: sum(pool.map(tune_chunk, [(best, 980 + k, 2000, d, life) for k in range(12)])) / 12
                     for label, d in (("veterans", old), ("newcomers", new))}
            print(f"  budget {budget:>3}, first shooter {life} life: best weights {best} "
                  f"| planner vs instinct: veterans {check['veterans']:.3f}, newcomers {check['newcomers']:.3f}", flush=True)
