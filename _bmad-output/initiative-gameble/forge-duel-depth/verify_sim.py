"""Checks of the damped riposte (12/10, budget 120) between two thinking players: is strongest first
still the best default order, do the three recipes stay balanced, and does a newcomer meet a veteran
on equal terms?

  python3 verify_sim.py catalog.csv holdings.csv
"""
import random
import sys
from multiprocessing import Pool

import riposte_ko_sim as rk
import variants_sim as vs
from budget_sim import RECIPES, load, newcomer
from order_sim import RULES

V = {"riposte": "overflow", "to_front": False, "life": 12}


def recipe_decks(task):
    collection, seed = task
    rng = random.Random(seed)
    return {r: vs.build(collection, r, rk.BUDGET, "linear", rng) for r in RECIPES}


def match(task):
    side_a, side_b, model, seed, n = task
    rk.install()
    rng = random.Random(seed)
    chooser = lambda turn, me, opp, shots: vs.rollout_move(me, opp, shots, V, rng, model)  # noqa: E731
    win = 0.0
    for g in range(n):
        pair = [rng.choice(side_a), rng.choice(side_b)]
        w, _, _ = rk.play(pair, V, rng, g % 2, chooser)
        win += 1 if w == 0 else (0.5 if w is None else 0)
    return win, n


def rate(workers, side_a, side_b, model, games):
    parts = workers.map(match, [(side_a, side_b, model, 30 + k, games // 12) for k in range(12)])
    return sum(p[0] for p in parts) / sum(p[1] for p in parts)


def ordered(decks, recipe, rule):
    return [sorted(d[recipe], key=RULES[rule]) for d in decks if d[recipe]]


if __name__ == "__main__":
    by_tier, veterans, _ = load(sys.argv[1], sys.argv[2])
    rng = random.Random(1)
    newcomers = [newcomer(rng, by_tier) for _ in range(300)]
    games = int(sys.argv[3]) if len(sys.argv) > 3 else 3600
    with Pool(12) as workers:
        old = workers.map(recipe_decks, [(c, 7) for c in veterans])
        new = workers.map(recipe_decks, [(c, 7) for c in newcomers])
        mixed = old + new
        model = [[d] for r in RECIPES for d in ordered(mixed, r, "strongest_first")]
        print("Strongest first against shields first, same recipe both sides:")
        for r in RECIPES:
            print(f"  {r:<10} {rate(workers, ordered(mixed, r, 'strongest_first'), ordered(mixed, r, 'shields_first'), model, games):.3f}", flush=True)
        print("Recipe against recipe, both strongest first (row wins):")
        for a in RECIPES:
            row = [f"{b} {rate(workers, ordered(mixed, a, 'strongest_first'), ordered(mixed, b, 'strongest_first'), model, games):.3f}"
                   for b in RECIPES if b > a]
            if row:
                print(f"  {a:<10} " + " ".join(row), flush=True)
        newcomer_decks = [d for r in RECIPES for d in ordered(new, r, "strongest_first")]
        veteran_decks = [d for r in RECIPES for d in ordered(old, r, "strongest_first")]
        print(f"Newcomer (150 pulls) against veteran: {rate(workers, newcomer_decks, veteran_decks, model, games):.3f}", flush=True)


def shields_check(catalog_path, holdings_path, games=3600):
    """Strongest first lost to shields first under the damped riposte: do other orders beat shields
    first, and are the recipes balanced when every deck is shields first?"""
    by_tier, veterans, _ = load(catalog_path, holdings_path)
    rng = random.Random(1)
    newcomers = [newcomer(rng, by_tier) for _ in range(300)]
    with Pool(12) as workers:
        mixed = workers.map(recipe_decks, [(c, 7) for c in veterans + newcomers])
        model = [[d] for r in RECIPES for d in ordered(mixed, r, "shields_first")]
        print("Against shields first, équilibre both sides:")
        for rule in ("random", "tanks_first", "hitters_last"):
            if rule == "random":
                side = [random.Random(5).sample(d, 8) for d in ordered(mixed, "equilibre", "shields_first")]
            else:
                side = ordered(mixed, "equilibre", rule)
            print(f"  {rule:<12} {rate(workers, side, ordered(mixed, 'equilibre', 'shields_first'), model, games):.3f}", flush=True)
        print("Recipe against recipe, both shields first (row wins):")
        for a in RECIPES:
            row = [f"{b} {rate(workers, ordered(mixed, a, 'shields_first'), ordered(mixed, b, 'shields_first'), model, games):.3f}"
                   for b in RECIPES if b > a]
            if row:
                print(f"  {a:<10} " + " ".join(row), flush=True)


def neutral_order(catalog_path, holdings_path, games=3600):
    """Strongest first against shields first when the thinkers guess the hidden queue from a pool
    holding both orders, so neither side gains from surprising the other's guess."""
    by_tier, veterans, _ = load(catalog_path, holdings_path)
    rng = random.Random(1)
    newcomers = [newcomer(rng, by_tier) for _ in range(300)]
    with Pool(12) as workers:
        mixed = workers.map(recipe_decks, [(c, 7) for c in veterans + newcomers])
        model = [[d] for r in RECIPES for rule in ("shields_first", "strongest_first") for d in ordered(mixed, r, rule)]
        print("Strongest first against shields first, guess from both orders:")
        for r in RECIPES:
            print(f"  {r:<10} {rate(workers, ordered(mixed, r, 'strongest_first'), ordered(mixed, r, 'shields_first'), model, games):.3f}", flush=True)
