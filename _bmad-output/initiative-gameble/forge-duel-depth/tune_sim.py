"""Tuning the riposte duel on production collections: riposte strength, life and budget.

Per (riposte, first shooter's life, budget), the second shooter starting one life lower:
  skill      rollout planner against instinct (variants_sim.py), mixed veteran and newcomer decks
  feel       instinct mirror: first shooter's win rate, KO, KO by riposte, draws, shots
  collection newcomer (150 pulls) against veteran (real collections), both at instinct

  python3 tune_sim.py catalog.csv holdings.csv
"""
import random
import sys
from multiprocessing import Pool

import variants_sim as vs
from budget_sim import load, newcomer

RIPOSTES = ("full", "half")
LIVES = (12, 14, 16)
BUDGETS = (104, 120)
_riposte = vs.riposte


def riposte(rule, target, shooter):
    if rule == "half":
        return (target[0] + 1) // 2
    return _riposte(rule, target, shooter)


vs.riposte = riposte


def play(decks, v, rng, first, life, chooser):
    sides = [vs.Side(decks[0], life), vs.Side(decks[1], life)]
    sides[1 - first].life -= v.get("second_less", 1)
    turn, shots = first, 0
    while True:
        me, opp = sides[turn], sides[1 - turn]
        if me.hand:
            result = vs.shoot(me, opp, chooser(turn, me, opp, shots), v, rng)
            shots += 1
            if result:
                return (turn if result > 0 else 1 - turn), shots, result
        if vs.over(sides, shots, v):
            return vs.on_life(sides), shots, 0
        turn = 1 - turn


def skill_chunk(task):
    pool, v, life, seed, n = task
    vs.riposte = riposte
    rng = random.Random(seed)

    def chooser(turn, me, opp, shots):
        if turn == 0:
            return vs.rollout_move(me, opp, shots, v, rng, pool)
        return vs.instinct(me, opp, v, rng)

    win = 0.0
    for g in range(n):
        decks = [rng.choice(rng.choice(pool)), rng.choice(rng.choice(pool))]
        w, _, _ = play(decks, v, rng, g % 2, life, chooser)
        win += 1 if w == 0 else (0.5 if w is None else 0)
    return win, n


def feel_chunk(task):
    pool_a, pool_b, v, life, seed, n = task
    vs.riposte = riposte
    rng = random.Random(seed)
    chooser = lambda turn, me, opp, shots: vs.instinct(me, opp, v, rng)  # noqa: E731
    acc = dict(win=0.0, first=0.0, ko=0, rip=0, draw=0, shots=0, n=n)
    for g in range(n):
        first = g % 2
        decks = [rng.choice(rng.choice(pool_a)), rng.choice(rng.choice(pool_b))]
        w, s, result = play(decks, v, rng, first, life, chooser)
        acc["win"] += 1 if w == 0 else (0.5 if w is None else 0)
        acc["first"] += 0.5 if w is None else float(w == first)
        acc["ko"] += result != 0
        acc["rip"] += result < 0
        acc["draw"] += w is None
        acc["shots"] += s
    return acc


def total(parts):
    out = {k: sum(p[k] for p in parts) for k in parts[0]}
    return {k: out[k] / out["n"] for k in out if k != "n"}


if __name__ == "__main__":
    by_tier, veterans, _ = load(sys.argv[1], sys.argv[2])
    rng = random.Random(1)
    newcomers = [newcomer(rng, by_tier) for _ in range(300)]
    skill_games = int(sys.argv[3]) if len(sys.argv) > 3 else 3600
    with Pool(12) as workers:
        for budget in BUDGETS:
            old = [d for d in workers.map(vs.build_pool, [(c, budget, "linear", 7) for c in veterans]) if d]
            new = [d for d in workers.map(vs.build_pool, [(c, budget, "linear", 7) for c in newcomers]) if d]
            mixed = old + new
            for rip in RIPOSTES:
                for life in LIVES:
                    v = {"riposte": rip, "to_front": False}
                    parts = workers.map(skill_chunk, [(mixed, v, life, 700 + k, skill_games // 12) for k in range(12)])
                    skill = sum(p[0] for p in parts) / sum(p[1] for p in parts)
                    f = total(workers.map(feel_chunk, [(mixed, mixed, v, life, 800 + k, 2000) for k in range(12)]))
                    c = total(workers.map(feel_chunk, [(new, old, v, life, 900 + k, 2000) for k in range(12)]))
                    print(f"  budget {budget} riposte {rip:<4} life {life}/{life - 1} | skill {skill:.3f} | first {f['first']:.3f} "
                          f"KO {f['ko']:.2f} (riposte {f['rip']:.2f}) draw {f['draw']:.3f} shots {f['shots']:.1f} "
                          f"| newcomer vs veteran {c['win']:.3f}", flush=True)


def seat_and_spare(catalog_path, holdings_path, budget=120, life=14, skill_games=3600):
    """First shooter's extra life (second starts 1, 2 or 3 lower) and a riposte that never
    finishes the shooter (it leaves 1 life at worst), full riposte, at one budget and life."""
    by_tier, veterans, _ = load(catalog_path, holdings_path)
    rng = random.Random(1)
    newcomers = [newcomer(rng, by_tier) for _ in range(300)]
    with Pool(12) as workers:
        old = [d for d in workers.map(vs.build_pool, [(c, budget, "linear", 7) for c in veterans]) if d]
        new = [d for d in workers.map(vs.build_pool, [(c, budget, "linear", 7) for c in newcomers]) if d]
        mixed = old + new
        for spares in (False, True):
            for second_less in (1, 2, 3):
                v = {"riposte": "full", "to_front": False, "riposte_spares": spares, "second_less": second_less}
                skill = ""
                if second_less == 2:
                    parts = workers.map(skill_chunk, [(mixed, v, life, 700 + k, skill_games // 12) for k in range(12)])
                    skill = f"skill {sum(p[0] for p in parts) / sum(p[1] for p in parts):.3f} | "
                f = total(workers.map(feel_chunk, [(mixed, mixed, v, life, 800 + k, 2000) for k in range(12)]))
                print(f"  riposte {'spares at 1 life' if spares else 'can finish'} | life {life}/{life - second_less} | {skill}"
                      f"first {f['first']:.3f} KO {f['ko']:.2f} (riposte {f['rip']:.2f}) draw {f['draw']:.3f} shots {f['shots']:.1f}",
                      flush=True)
