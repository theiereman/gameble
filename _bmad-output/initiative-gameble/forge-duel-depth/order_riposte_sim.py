"""Under the lethal riposte (budget 120, first shooter 14 life, second 12): is shields first still
the best default order, and does any of the three game recipes dominate? Instinct mirror on decks
built at their best from production collections.

  python3 order_riposte_sim.py catalog.csv holdings.csv
"""
import random
import sys
from multiprocessing import Pool

import variants_sim as vs
from budget_sim import RECIPES, load, newcomer
from order_sim import RULES
from tune_sim import play

V = {"riposte": "full", "to_front": False, "second_less": 2}
LIFE, BUDGET = 14, 120


def order(deck, rule, rng):
    if rule == "random":
        return rng.sample(deck, len(deck))
    return sorted(deck, key=RULES[rule])


def recipe_decks(task):
    collection, seed = task
    rng = random.Random(seed)
    return {recipe: vs.build(collection, recipe, BUDGET, "linear", rng) for recipe in RECIPES}


def match(task):
    decks, rule_a, recipe_a, recipe_b, seed, n = task
    rng = random.Random(seed)
    chooser = lambda turn, me, opp, shots: vs.instinct(me, opp, V, rng)  # noqa: E731
    win = 0.0
    for g in range(n):
        a, b = rng.choice(decks), rng.choice(decks)
        if not a[recipe_a] or not b[recipe_b]:
            continue
        pair = [order(a[recipe_a], rule_a, rng), b[recipe_b]]
        w, _, _ = play(pair, V, rng, g % 2, LIFE, chooser)
        win += 1 if w == 0 else (0.5 if w is None else 0)
    return win, n


def rate(workers, decks, rule, recipe_a, recipe_b, games=12000):
    parts = workers.map(match, [(decks, rule, recipe_a, recipe_b, 50 + k, games // 12) for k in range(12)])
    return sum(p[0] for p in parts) / sum(p[1] for p in parts)


if __name__ == "__main__":
    by_tier, veterans, _ = load(sys.argv[1], sys.argv[2])
    rng = random.Random(1)
    collections = veterans + [newcomer(rng, by_tier) for _ in range(300)]
    with Pool(12) as workers:
        decks = workers.map(recipe_decks, [(c, 7) for c in collections])
        print("Order rule against shields first (both équilibre, instinct mirror):")
        for rule in RULES:
            print(f"  {rule:<16} {rate(workers, decks, rule, 'equilibre', 'equilibre'):.3f}", flush=True)
        print("Recipe against recipe (both shields first; row wins):")
        for a in RECIPES:
            print(f"  {a:<10} " + " ".join(f"{b} {rate(workers, decks, 'shields_first', a, b):.3f}" for b in RECIPES), flush=True)


def per_recipe(catalog_path, holdings_path):
    by_tier, veterans, _ = load(catalog_path, holdings_path)
    rng = random.Random(1)
    collections = veterans + [newcomer(rng, by_tier) for _ in range(300)]
    with Pool(12) as workers:
        decks = workers.map(recipe_decks, [(c, 7) for c in collections])
        print("Against shields first, per recipe (same recipe both sides, 24,000 duels):")
        for r in RECIPES:
            print(f"  {r:<10} strongest first {rate(workers, decks, 'strongest_first', r, r, 24000):.3f} "
                  f"tanks first {rate(workers, decks, 'tanks_first', r, r, 24000):.3f}", flush=True)


SPLITS = (0, 2, 4, 6, 8)


def split_decks(task):
    collection, seed = task
    rng = random.Random(seed)
    for s in SPLITS:
        RECIPES[f"s{s}"] = (s, 8 - s)
    return {s: vs.build(collection, f"s{s}", BUDGET, "linear", rng) for s in SPLITS}


def split_match(task):
    decks, s_a, s_b, seed, n = task
    rng = random.Random(seed)
    chooser = lambda turn, me, opp, shots: vs.instinct(me, opp, V, rng)  # noqa: E731
    win = 0.0
    for g in range(n):
        a, b = rng.choice(decks)[s_a], rng.choice(decks)[s_b]
        pair = [order(a, "strongest_first", rng), order(b, "strongest_first", rng)]
        w, _, _ = play(pair, V, rng, g % 2, LIFE, chooser)
        win += 1 if w == 0 else (0.5 if w is None else 0)
    return win, n


def shields_worth(catalog_path, holdings_path):
    """How many shields (highest-DEF picks) a deck of 8 should hold under the riposte."""
    by_tier, veterans, _ = load(catalog_path, holdings_path)
    rng = random.Random(1)
    collections = veterans + [newcomer(rng, by_tier) for _ in range(300)]
    with Pool(12) as workers:
        decks = [d for d in workers.map(split_decks, [(c, 7) for c in collections]) if all(d.values())]
        print("Shields in 8 against a 4-shield deck (both strongest first, instinct mirror, 24,000 duels):")
        for s in SPLITS:
            parts = workers.map(split_match, [(decks, s, 4, 60 + k, 2000) for k in range(12)])
            mean_a = sum(c[0] for d in decks for c in d[s]) / (8 * len(decks))
            mean_d = sum(c[1] for d in decks for c in d[s]) / (8 * len(decks))
            print(f"  {s} shields, {8 - s} hitters | mean ATQ {mean_a:.1f} DEF {mean_d:.1f} | wins "
                  f"{sum(p[0] for p in parts) / sum(p[1] for p in parts):.3f}", flush=True)
